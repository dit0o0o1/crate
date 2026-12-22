import Foundation
import Observation
import UIKit

// MARK: - Shared types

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
    let artistID: String?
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
        artistID: String? = nil,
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
        self.artistID = artistID ?? (kind == .artist ? id : nil)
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
    var artistImageURL: String?
    var artworkSeed: String
    var spotifyID: String?
    var spotifyAlbumID: String?
    var spotifyArtistID: String?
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
            artistImageURL: item.kind == .artist ? item.artworkURL : nil,
            artworkSeed: item.artworkSeed,
            spotifyID: item.id,
            spotifyAlbumID: item.albumID,
            spotifyArtistID: item.artistID,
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
            artistImageURL: nil,
            artworkSeed: UUID().uuidString,
            spotifyID: nil,
            spotifyAlbumID: nil,
            spotifyArtistID: nil,
            spotifyURI: nil,
            tracks: []
        )
    }
}

// MARK: - Observable SpotifyController (clean live Spotify, zero fake filler data)

@MainActor
@Observable
final class SpotifyController {
    private let auth = SpotifyAuthManager()
    private let api = SpotifyWebAPI()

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

    private var bannerTask: Task<Void, Never>?

    init() {
        self.clientIDInput = auth.clientID
        self.isLiveConnected = auth.isSignedIn
        self.connectedUserName = auth.cachedDisplayName

        if isLiveConnected {
            Task { await refreshNowPlaying() }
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
        nowPlaying = nil
        nowPlayingIsLiveActive = true
        showBanner("Disconnected from Spotify")
    }

    // MARK: - Now Playing / Recently Played

    func refreshNowPlaying() async {
        guard isLiveConnected else {
            nowPlaying = nil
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
            if case SpotifyAuthError.tokenExchangeFailed = error {
                authError = "Spotify session expired. Please reconnect in Profile."
            }
        }
    }

    // MARK: - Search & Full Metadata Hydration

    func search(query: String) async -> [SpotifyCatalogItem] {
        guard isLiveConnected else { return [] }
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
                    artistID: item.artistID ?? fullAlbum.artistID,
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

    /// Resolves an artist's real Spotify portrait URL when saving a track/album as an Artist.
    func fetchArtistPortraitURL(artistID: String) async -> String? {
        guard isLiveConnected else { return nil }
        guard let token = try? await auth.validAccessToken(),
              let artist = try? await api.fetchArtist(id: artistID, accessToken: token) else {
            return nil
        }
        return artist.artworkURL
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
            showBanner("Connect Spotify in Profile to play “\(title)”")
            return
        }

        guard let uri = spotifyURI, !uri.isEmpty else {
            // Fallback: open Spotify search if an album was added manually without a Spotify URI
            let query = "\(title) \(artist)".addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? title
            if let url = URL(string: "https://open.spotify.com/search/\(query)") {
                showBanner("Searching “\(title)” in Spotify…")
                UIApplication.shared.open(url)
            }
            return
        }

        Task {
            do {
                let token = try await auth.validAccessToken()
                let outcome = try await api.startPlayback(spotifyURI: uri, accessToken: token)
                switch outcome {
                case .started:
                    showBanner("Playing “\(title)” on Spotify")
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
            let encoded = label.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? label
            if let url = URL(string: "https://open.spotify.com/search/\(encoded)") {
                showBanner("Opening \(label) in Spotify…")
                UIApplication.shared.open(url)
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
