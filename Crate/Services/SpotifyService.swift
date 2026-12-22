import Foundation
import Observation
import UIKit

// MARK: - Shared types (used by both Live Spotify and Demo Mode)

enum CrateItemKind: String, CaseIterable, Identifiable {
    case album = "Album"
    case artist = "Artist"
    case song = "Song"

    var id: String { rawValue }
}

struct SpotifyTrackStub: Identifiable, Hashable {
    let id: String
    let number: Int
    let title: String
    let durationSeconds: Int
}

struct SpotifyCatalogItem: Identifiable, Hashable {
    let id: String
    let kind: CrateItemKind
    let title: String
    let artistName: String
    let albumTitle: String
    let albumID: String?
    let releaseYear: Int
    let durationSeconds: Int
    let artworkURL: String?
    let artworkSeed: String
    let spotifyURI: String
    let tracks: [SpotifyTrackStub]

    init(
        id: String,
        kind: CrateItemKind,
        title: String,
        artistName: String,
        albumTitle: String = "",
        albumID: String? = nil,
        releaseYear: Int = 0,
        durationSeconds: Int = 0,
        artworkURL: String? = nil,
        artworkSeed: String? = nil,
        spotifyURI: String? = nil,
        tracks: [SpotifyTrackStub] = []
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.artistName = artistName
        self.albumTitle = albumTitle
        self.albumID = albumID ?? (kind == .album ? id : nil)
        self.releaseYear = releaseYear
        self.durationSeconds = durationSeconds
        self.artworkURL = artworkURL
        self.artworkSeed = artworkSeed ?? "\(title)-\(artistName)"
        self.spotifyURI = spotifyURI ?? "spotify:\(kind == .song ? "track" : kind.rawValue.lowercased()):\(id)"
        self.tracks = tracks
    }
}

/// Pre-filled draft passed into the Add to Crate sheet from Now Playing,
/// Search on Spotify, pasted/shared Spotify link, or manual entry.
struct AddItemDraft: Identifiable {
    let id = UUID()
    var sourceLabel: String
    var initialKind: CrateItemKind
    var albumTitle: String
    var artistName: String
    var songTitle: String
    var releaseYear: Int
    var durationSeconds: Int
    var artworkURL: String?
    var artworkSeed: String
    var spotifyID: String?
    var spotifyAlbumID: String?
    var spotifyURI: String?
    var tracks: [SpotifyTrackStub]

    static func fromSpotify(_ item: SpotifyCatalogItem, source: String) -> AddItemDraft {
        AddItemDraft(
            sourceLabel: source,
            initialKind: item.kind,
            albumTitle: item.kind == .album ? item.title : item.albumTitle,
            artistName: item.artistName,
            songTitle: item.kind == .song ? item.title : "",
            releaseYear: item.releaseYear,
            durationSeconds: item.durationSeconds,
            artworkURL: item.artworkURL,
            artworkSeed: item.artworkSeed,
            spotifyID: item.id,
            spotifyAlbumID: item.albumID,
            spotifyURI: item.spotifyURI,
            tracks: item.tracks
        )
    }

    static func blank(kind: CrateItemKind = .album) -> AddItemDraft {
        AddItemDraft(
            sourceLabel: "Manual entry",
            initialKind: kind,
            albumTitle: "",
            artistName: "",
            songTitle: "",
            releaseYear: Calendar.current.component(.year, from: .now),
            durationSeconds: 0,
            artworkURL: nil,
            artworkSeed: UUID().uuidString,
            spotifyID: nil,
            spotifyAlbumID: nil,
            spotifyURI: nil,
            tracks: []
        )
    }
}

// MARK: - Observable SpotifyController (Live Spotify when signed in, Demo Mode otherwise)

@MainActor
@Observable
final class SpotifyController {
    private let auth = SpotifyAuthManager()
    private let api = SpotifyWebAPI()
    private let demo = MockSpotifyService()

    var isLiveConnected: Bool = false
    var connectedUserName: String? = nil
    var clientIDInput: String = ""
    var isAuthenticating: Bool = false
    var isLoadingNowPlaying: Bool = false
    var isImportingLink: Bool = false
    var authError: String? = nil

    var nowPlaying: SpotifyCatalogItem?
    var nowPlayingIsLiveActive: Bool = true
    var playbackBanner: String?

    private var demoIndex: Int = 0
    private var bannerTask: Task<Void, Never>?

    init() {
        self.clientIDInput = auth.clientID
        self.isLiveConnected = auth.isSignedIn
        self.connectedUserName = auth.cachedDisplayName

        if isLiveConnected {
            Task { await refreshNowPlaying() }
        } else {
            self.nowPlaying = demo.nowPlayingOptions.first
            self.nowPlayingIsLiveActive = true
        }
    }

    // MARK: - Auth

    func connect(clientID: String) async {
        authError = nil
        isAuthenticating = true
        defer { isAuthenticating = false }

        do {
            _ = try await auth.signIn(clientID: clientID)
            clientIDInput = auth.clientID
            isLiveConnected = true

            if let token = try? await auth.validAccessToken(),
               let name = try? await api.fetchCurrentUserDisplayName(accessToken: token) {
                auth.cachedDisplayName = name
                connectedUserName = name
            }

            await refreshNowPlaying()
            CrateHaptics.success()
            showBanner(connectedUserName.map { "Connected to Spotify as \($0)" } ?? "Connected to Spotify")
        } catch {
            authError = error.localizedDescription
        }
    }

    func disconnect() {
        auth.signOut()
        isLiveConnected = false
        connectedUserName = nil
        authError = nil
        nowPlaying = demo.nowPlayingOptions.first
        nowPlayingIsLiveActive = true
        showBanner("Disconnected Spotify · switched to Demo Mode")
    }

    // MARK: - Now Playing / Recently Played

    func refreshNowPlaying() async {
        guard isLiveConnected else {
            nowPlaying = demo.nowPlayingOptions[demoIndex % demo.nowPlayingOptions.count]
            nowPlayingIsLiveActive = true
            return
        }

        isLoadingNowPlaying = true
        defer { isLoadingNowPlaying = false }

        do {
            let token = try await auth.validAccessToken()
            if let result = try await api.fetchNowPlayingOrRecent(accessToken: token) {
                nowPlaying = result.item
                nowPlayingIsLiveActive = result.isCurrentlyPlaying
            } else {
                nowPlaying = nil
            }
        } catch {
            // Keep last known item on transient network failure; prompt if auth expired.
            if case SpotifyAuthError.tokenExchangeFailed = error {
                authError = "Spotify session expired. Please reconnect in Profile."
            }
        }
    }

    func cycleDemoNowPlaying() {
        guard !isLiveConnected else {
            Task { await refreshNowPlaying() }
            return
        }
        let options = demo.nowPlayingOptions
        guard !options.isEmpty else { return }
        demoIndex = (demoIndex + 1) % options.count
        nowPlaying = options[demoIndex]
        CrateHaptics.selection()
    }

    // MARK: - Search & Full Metadata Hydration

    func search(query: String) async -> [SpotifyCatalogItem] {
        guard isLiveConnected else {
            return await demo.search(query: query)
        }
        do {
            let token = try await auth.validAccessToken()
            return try await api.search(query: query, accessToken: token)
        } catch {
            return []
        }
    }

    /// Hydrates an item with full album tracklist before presenting AddToCrateSheet.
    func prepareDraft(for item: SpotifyCatalogItem, source: String) async -> AddItemDraft {
        guard isLiveConnected else {
            return .fromSpotify(item, source: source)
        }

        do {
            let token = try await auth.validAccessToken()
            if item.kind == .album, item.tracks.isEmpty {
                let full = try await api.fetchAlbum(id: item.id, accessToken: token)
                return .fromSpotify(full, source: source)
            }
            if item.kind == .song, item.tracks.isEmpty, let albumID = item.albumID {
                let fullAlbum = try await api.fetchAlbum(id: albumID, accessToken: token)
                let hydrated = SpotifyCatalogItem(
                    id: item.id,
                    kind: .song,
                    title: item.title,
                    artistName: item.artistName,
                    albumTitle: fullAlbum.title,
                    albumID: fullAlbum.id,
                    releaseYear: fullAlbum.releaseYear,
                    durationSeconds: item.durationSeconds,
                    artworkURL: fullAlbum.artworkURL ?? item.artworkURL,
                    artworkSeed: item.artworkSeed,
                    spotifyURI: item.spotifyURI,
                    tracks: fullAlbum.tracks
                )
                return .fromSpotify(hydrated, source: source)
            }
        } catch {
            // Fall back to the item we already have.
        }
        return .fromSpotify(item, source: source)
    }

    /// Resolves any pasted or shared Spotify link (open.spotify.com, spotify:, or spotify.link)
    /// into a ready-to-save AddItemDraft.
    func importFromSpotifyLink(_ raw: String, source: String = "Shared from Spotify") async -> AddItemDraft? {
        guard isLiveConnected else {
            showBanner("Connect Spotify in Profile to import Spotify links")
            return nil
        }

        isImportingLink = true
        defer { isImportingLink = false }

        do {
            let token = try await auth.validAccessToken()
            let item = try await api.fetchByLink(raw, accessToken: token)
            CrateHaptics.light()
            return .fromSpotify(item, source: source)
        } catch {
            showBanner(error.localizedDescription)
            return nil
        }
    }

    // MARK: - Playback & Open in Spotify

    func play(title: String, artist: String, spotifyURI: String?) {
        CrateHaptics.medium()

        guard isLiveConnected else {
            showBanner("Demo mode: connect Spotify in Profile to play “\(title)”")
            return
        }

        guard let uri = spotifyURI, !uri.isEmpty else {
            showBanner("This sample record isn't linked to Spotify yet")
            return
        }

        Task {
            do {
                let token = try await auth.validAccessToken()
                let outcome = try await api.startPlayback(spotifyURI: uri, accessToken: token)
                switch outcome {
                case .started:
                    showBanner("Playing “\(title)” on Spotify")
                    // Refresh Now Playing shortly after starting playback
                    try? await Task.sleep(for: .seconds(1.2))
                    await refreshNowPlaying()
                case .noActiveDevice:
                    openSpotifyExternally(uri: uri, fallbackMessage: "Opening “\(title)” in Spotify…")
                case .premiumRequired:
                    openSpotifyExternally(uri: uri, fallbackMessage: "Opening in Spotify (Premium required for remote control)")
                }
            } catch {
                openSpotifyExternally(uri: uri, fallbackMessage: "Opening “\(title)” in Spotify…")
            }
        }
    }

    func openInSpotify(label: String, spotifyURI: String?) {
        CrateHaptics.light()
        guard let uri = spotifyURI, !uri.isEmpty else {
            if isLiveConnected {
                // Search in Spotify app if no URI stored
                let encoded = label.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? label
                if let url = URL(string: "https://open.spotify.com/search/\(encoded)") {
                    UIApplication.shared.open(url)
                }
            } else {
                showBanner("Demo mode: connect Spotify in Profile to open \(label)")
            }
            return
        }
        openSpotifyExternally(uri: uri, fallbackMessage: "Opening \(label) in Spotify…")
    }

    private func openSpotifyExternally(uri: String, fallbackMessage: String) {
        if let appURL = URL(string: uri), UIApplication.shared.canOpenURL(appURL) {
            showBanner(fallbackMessage)
            UIApplication.shared.open(appURL)
        } else if let webURL = SpotifyLinkParser.webURL(for: uri) {
            showBanner(fallbackMessage)
            UIApplication.shared.open(webURL)
        } else {
            showBanner("Could not open Spotify")
        }
    }

    func showBanner(_ message: String) {
        bannerTask?.cancel()
        playbackBanner = message
        bannerTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3.2))
            if !Task.isCancelled {
                playbackBanner = nil
            }
        }
    }
}

// MARK: - Demo Catalog (used when Spotify isn't connected)

struct MockSpotifyService {
    let nowPlayingOptions: [SpotifyCatalogItem] = [
        SpotifyCatalogItem(
            id: "sp-sentimental-mood",
            kind: .song,
            title: "In a Sentimental Mood",
            artistName: "Duke Ellington & John Coltrane",
            albumTitle: "Duke Ellington & John Coltrane",
            releaseYear: 1963,
            durationSeconds: 256,
            artworkSeed: "duke-coltrane-1963",
            tracks: [
                SpotifyTrackStub(id: "t1", number: 1, title: "In a Sentimental Mood", durationSeconds: 256),
                SpotifyTrackStub(id: "t2", number: 2, title: "Take the Coltrane", durationSeconds: 284),
                SpotifyTrackStub(id: "t3", number: 3, title: "Big Nick", durationSeconds: 268),
                SpotifyTrackStub(id: "t4", number: 4, title: "Stevie", durationSeconds: 262),
                SpotifyTrackStub(id: "t5", number: 5, title: "My Little Brown Book", durationSeconds: 320),
                SpotifyTrackStub(id: "t6", number: 6, title: "Angelica", durationSeconds: 358),
                SpotifyTrackStub(id: "t7", number: 7, title: "The Feeling of Jazz", durationSeconds: 332),
            ]
        ),
        SpotifyCatalogItem(
            id: "sp-blue-horizon",
            kind: .album,
            title: "Blue Horizon",
            artistName: "Velvet Noon",
            albumTitle: "Blue Horizon",
            releaseYear: 2024,
            durationSeconds: 2140,
            artworkSeed: "velvet-noon-blue-horizon",
            tracks: [
                SpotifyTrackStub(id: "bh1", number: 1, title: "Salt Air", durationSeconds: 245),
                SpotifyTrackStub(id: "bh2", number: 2, title: "Blue Horizon", durationSeconds: 298),
                SpotifyTrackStub(id: "bh3", number: 3, title: "Slow Ferry", durationSeconds: 221),
                SpotifyTrackStub(id: "bh4", number: 4, title: "Low Tide Echo", durationSeconds: 312),
                SpotifyTrackStub(id: "bh5", number: 5, title: "Harbor Lamps", durationSeconds: 264),
            ]
        ),
        SpotifyCatalogItem(
            id: "sp-blue-in-green",
            kind: .song,
            title: "Blue in Green",
            artistName: "Miles Davis",
            albumTitle: "Kind of Blue",
            releaseYear: 1959,
            durationSeconds: 337,
            artworkSeed: "miles-kind-of-blue",
            tracks: [
                SpotifyTrackStub(id: "kb1", number: 1, title: "So What", durationSeconds: 562),
                SpotifyTrackStub(id: "kb2", number: 2, title: "Freddie Freeloader", durationSeconds: 586),
                SpotifyTrackStub(id: "kb3", number: 3, title: "Blue in Green", durationSeconds: 337),
                SpotifyTrackStub(id: "kb4", number: 4, title: "All Blues", durationSeconds: 693),
                SpotifyTrackStub(id: "kb5", number: 5, title: "Flamenco Sketches", durationSeconds: 566),
            ]
        ),
    ]

    private let catalog: [SpotifyCatalogItem] = [
        SpotifyCatalogItem(
            id: "sp-kind-of-blue",
            kind: .album,
            title: "Kind of Blue",
            artistName: "Miles Davis",
            albumTitle: "Kind of Blue",
            releaseYear: 1959,
            artworkSeed: "miles-kind-of-blue",
            tracks: [
                SpotifyTrackStub(id: "kb1", number: 1, title: "So What", durationSeconds: 562),
                SpotifyTrackStub(id: "kb2", number: 2, title: "Freddie Freeloader", durationSeconds: 586),
                SpotifyTrackStub(id: "kb3", number: 3, title: "Blue in Green", durationSeconds: 337),
                SpotifyTrackStub(id: "kb4", number: 4, title: "All Blues", durationSeconds: 693),
                SpotifyTrackStub(id: "kb5", number: 5, title: "Flamenco Sketches", durationSeconds: 566),
            ]
        ),
        SpotifyCatalogItem(
            id: "sp-in-rainbows",
            kind: .album,
            title: "In Rainbows",
            artistName: "Radiohead",
            albumTitle: "In Rainbows",
            releaseYear: 2007,
            artworkSeed: "radiohead-in-rainbows",
            tracks: [
                SpotifyTrackStub(id: "ir1", number: 1, title: "15 Step", durationSeconds: 237),
                SpotifyTrackStub(id: "ir2", number: 2, title: "Bodysnatchers", durationSeconds: 242),
                SpotifyTrackStub(id: "ir3", number: 3, title: "Nude", durationSeconds: 255),
                SpotifyTrackStub(id: "ir4", number: 4, title: "Weird Fishes / Arpeggi", durationSeconds: 318),
                SpotifyTrackStub(id: "ir5", number: 5, title: "All I Need", durationSeconds: 228),
                SpotifyTrackStub(id: "ir6", number: 6, title: "Reckoner", durationSeconds: 290),
                SpotifyTrackStub(id: "ir7", number: 7, title: "Jigsaw Falling Into Place", durationSeconds: 248),
            ]
        ),
        SpotifyCatalogItem(
            id: "sp-blonde",
            kind: .album,
            title: "Blonde",
            artistName: "Frank Ocean",
            albumTitle: "Blonde",
            releaseYear: 2016,
            artworkSeed: "frank-ocean-blonde",
            tracks: [
                SpotifyTrackStub(id: "bl1", number: 1, title: "Nikes", durationSeconds: 314),
                SpotifyTrackStub(id: "bl2", number: 2, title: "Ivy", durationSeconds: 249),
                SpotifyTrackStub(id: "bl3", number: 3, title: "Pink + White", durationSeconds: 184),
                SpotifyTrackStub(id: "bl4", number: 4, title: "Self Control", durationSeconds: 249),
                SpotifyTrackStub(id: "bl5", number: 5, title: "Nights", durationSeconds: 307),
                SpotifyTrackStub(id: "bl6", number: 6, title: "White Ferrari", durationSeconds: 248),
            ]
        ),
        SpotifyCatalogItem(
            id: "sp-saw-85-92",
            kind: .album,
            title: "Selected Ambient Works 85–92",
            artistName: "Aphex Twin",
            albumTitle: "Selected Ambient Works 85–92",
            releaseYear: 1992,
            artworkSeed: "aphex-saw-8592",
            tracks: [
                SpotifyTrackStub(id: "aw1", number: 1, title: "Xtal", durationSeconds: 294),
                SpotifyTrackStub(id: "aw2", number: 2, title: "Tha", durationSeconds: 546),
                SpotifyTrackStub(id: "aw3", number: 3, title: "Pulsewidth", durationSeconds: 227),
                SpotifyTrackStub(id: "aw4", number: 4, title: "Ageispolis", durationSeconds: 323),
                SpotifyTrackStub(id: "aw5", number: 5, title: "Heliosphan", durationSeconds: 291),
            ]
        ),
        SpotifyCatalogItem(
            id: "sp-love-supreme",
            kind: .album,
            title: "A Love Supreme",
            artistName: "John Coltrane",
            albumTitle: "A Love Supreme",
            releaseYear: 1965,
            artworkSeed: "coltrane-love-supreme",
            tracks: [
                SpotifyTrackStub(id: "ls1", number: 1, title: "Part I: Acknowledgement", durationSeconds: 463),
                SpotifyTrackStub(id: "ls2", number: 2, title: "Part II: Resolution", durationSeconds: 439),
                SpotifyTrackStub(id: "ls3", number: 3, title: "Part III: Pursuance", durationSeconds: 641),
                SpotifyTrackStub(id: "ls4", number: 4, title: "Part IV: Psalm", durationSeconds: 425),
            ]
        ),
        SpotifyCatalogItem(
            id: "sp-artist-coltrane",
            kind: .artist,
            title: "John Coltrane",
            artistName: "John Coltrane",
            artworkSeed: "john-coltrane-artist"
        ),
        SpotifyCatalogItem(
            id: "sp-song-weird-fishes",
            kind: .song,
            title: "Weird Fishes / Arpeggi",
            artistName: "Radiohead",
            albumTitle: "In Rainbows",
            releaseYear: 2007,
            durationSeconds: 318,
            artworkSeed: "radiohead-in-rainbows"
        ),
    ]

    func search(query: String) async -> [SpotifyCatalogItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if trimmed.isEmpty { return catalog }
        return catalog.filter {
            $0.title.lowercased().contains(trimmed)
                || $0.artistName.lowercased().contains(trimmed)
                || $0.albumTitle.lowercased().contains(trimmed)
        }
    }
}
