import Foundation
import Observation

// MARK: - Shared types (used by both Mock and future Live Spotify services)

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
        self.releaseYear = releaseYear
        self.durationSeconds = durationSeconds
        self.artworkURL = artworkURL
        self.artworkSeed = artworkSeed ?? "\(title)-\(artistName)"
        self.spotifyURI = spotifyURI ?? "spotify:\(kind == .song ? "track" : kind.rawValue.lowercased()):\(id)"
        self.tracks = tracks
    }
}

/// Pre-filled draft passed into the Add to Crate sheet from Now Playing,
/// Search on Spotify, a manual entry, or (in Milestone 2) the iOS Share Sheet.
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
            spotifyURI: nil,
            tracks: []
        )
    }
}

// MARK: - Protocol for swapping Mock -> Live Spotify in Milestone 2

protocol SpotifyServicing {
    var isLiveConnected: Bool { get }
    var nowPlayingOptions: [SpotifyCatalogItem] { get }
    func search(query: String) async -> [SpotifyCatalogItem]
}

// MARK: - Observable controller injected into SwiftUI environment

@MainActor
@Observable
final class SpotifyController {
    private let service: any SpotifyServicing

    var isLiveConnected: Bool { service.isLiveConnected }
    var nowPlaying: SpotifyCatalogItem?
    var playbackBanner: String?
    private var nowPlayingIndex: Int = 0
    private var bannerTask: Task<Void, Never>?

    init(service: any SpotifyServicing = MockSpotifyService()) {
        self.service = service
        self.nowPlaying = service.nowPlayingOptions.first
    }

    func cycleDemoNowPlaying() {
        let options = service.nowPlayingOptions
        guard !options.isEmpty else { return }
        nowPlayingIndex = (nowPlayingIndex + 1) % options.count
        nowPlaying = options[nowPlayingIndex]
        CrateHaptics.selection()
    }

    func search(query: String) async -> [SpotifyCatalogItem] {
        await service.search(query: query)
    }

    /// Triggers playback. In Milestone 1 (Demo Mode), shows a gentle confirmation
    /// banner; in Milestone 2 this calls the Spotify Web API / deep link.
    func play(title: String, artist: String, spotifyURI: String?) {
        CrateHaptics.medium()
        let message = isLiveConnected
            ? "Playing “\(title)” on Spotify"
            : "Demo mode: would play “\(title)” by \(artist) on Spotify"
        showBanner(message)
    }

    func openInSpotify(label: String, spotifyURI: String?) {
        CrateHaptics.light()
        let message = isLiveConnected
            ? "Opening \(label) in Spotify"
            : "Demo mode: connect Spotify in Milestone 2 to open \(label)"
        showBanner(message)
    }

    func showBanner(_ message: String) {
        bannerTask?.cancel()
        playbackBanner = message
        bannerTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3.0))
            if !Task.isCancelled {
                playbackBanner = nil
            }
        }
    }
}

// MARK: - Milestone 1 Mock Spotify Catalog

struct MockSpotifyService: SpotifyServicing {
    let isLiveConnected = false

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
            id: "sp-velvet-horizon",
            kind: .album,
            title: "Blue Horizon",
            artistName: "Velvet Noon",
            albumTitle: "Blue Horizon",
            releaseYear: 2024,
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
            id: "sp-artist-coltrane",
            kind: .artist,
            title: "John Coltrane",
            artistName: "John Coltrane",
            artworkSeed: "john-coltrane-artist"
        ),
        SpotifyCatalogItem(
            id: "sp-artist-radiohead",
            kind: .artist,
            title: "Radiohead",
            artistName: "Radiohead",
            artworkSeed: "radiohead-artist"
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
        SpotifyCatalogItem(
            id: "sp-song-xtal",
            kind: .song,
            title: "Xtal",
            artistName: "Aphex Twin",
            albumTitle: "Selected Ambient Works 85–92",
            releaseYear: 1992,
            durationSeconds: 294,
            artworkSeed: "aphex-saw-8592"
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
