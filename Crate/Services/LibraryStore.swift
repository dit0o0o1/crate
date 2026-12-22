import Foundation
import SwiftData

// MARK: - Sync / Export DTOs (future-proof for Vercel + MongoDB or Cloud sync)

struct CrateExportSnapshot: Codable {
    var schemaVersion: Int = 1
    var exportedAt: Date = .now
    var albums: [AlbumDTO]
    var artists: [ArtistDTO]
    var songs: [SongDTO]
    var shelves: [ShelfDTO]

    struct AlbumDTO: Codable {
        var id: UUID
        var catalogNumber: Int
        var title: String
        var artistName: String
        var releaseYear: Int
        var artworkURL: String?
        var spotifyID: String?
        var spotifyURI: String?
        var rating: Int
        var notes: String
        var tags: [String]
        var discoveredAt: Date
        var addedAt: Date
        var updatedAt: Date
        var tracks: [TrackDTO]
    }

    struct TrackDTO: Codable {
        var id: UUID
        var number: Int
        var title: String
        var durationSeconds: Int
        var isFavorite: Bool
        var spotifyID: String?
    }

    struct ArtistDTO: Codable {
        var id: UUID
        var name: String
        var imageURL: String?
        var spotifyID: String?
        var rating: Int
        var notes: String
        var tags: [String]
        var discoveredAt: Date
        var addedAt: Date
    }

    struct SongDTO: Codable {
        var id: UUID
        var title: String
        var artistName: String
        var albumTitle: String
        var releaseYear: Int
        var durationSeconds: Int
        var spotifyID: String?
        var rating: Int
        var isFavorite: Bool
        var notes: String
        var tags: [String]
        var discoveredAt: Date
        var addedAt: Date
    }

    struct ShelfDTO: Codable {
        var id: UUID
        var name: String
        var moodTag: String
        var summary: String
        var sortOrder: Int
        var albumIDs: [UUID]
    }
}

// MARK: - Library Repository (all writes, seeding, and JSON export)

enum LibraryRepository {
    static func nextCatalogNumber(in context: ModelContext) -> Int {
        let descriptor = FetchDescriptor<Album>(sortBy: [SortDescriptor(\.catalogNumber, order: .reverse)])
        let highest = (try? context.fetch(descriptor).first?.catalogNumber) ?? 0
        return highest + 1
    }

    @discardableResult
    static func addAlbum(
        title: String,
        artistName: String,
        releaseYear: Int,
        artworkURL: String? = nil,
        artworkSeed: String? = nil,
        spotifyID: String? = nil,
        spotifyURI: String? = nil,
        rating: Int,
        notes: String,
        tags: [String],
        discoveredAt: Date,
        shelves: [Shelf],
        tracks: [SpotifyTrackStub] = [],
        in context: ModelContext
    ) -> Album {
        let catalogNo = nextCatalogNumber(in: context)
        let album = Album(
            catalogNumber: catalogNo,
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            artistName: artistName.trimmingCharacters(in: .whitespacesAndNewlines),
            releaseYear: releaseYear,
            artworkURL: artworkURL,
            artworkSeed: artworkSeed,
            spotifyID: spotifyID,
            spotifyURI: spotifyURI,
            rating: rating,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            tags: normalizedTags(tags),
            discoveredAt: discoveredAt,
            addedAt: .now,
            updatedAt: .now
        )
        context.insert(album)

        for stub in tracks {
            let trackURI = stub.id.isEmpty ? nil : "spotify:track:\(stub.id)"
            let track = Track(
                number: stub.number,
                title: stub.title,
                durationSeconds: stub.durationSeconds,
                spotifyID: stub.id.isEmpty ? nil : stub.id,
                spotifyURI: trackURI
            )
            track.album = album
            album.tracks.append(track)
        }

        for shelf in shelves {
            addAlbum(album, to: shelf)
        }

        try? context.save()
        return album
    }

    @discardableResult
    static func addArtist(
        name: String,
        imageURL: String? = nil,
        artworkSeed: String? = nil,
        spotifyID: String? = nil,
        spotifyURI: String? = nil,
        rating: Int,
        notes: String,
        tags: [String],
        discoveredAt: Date,
        in context: ModelContext
    ) -> ArtistEntry {
        let entry = ArtistEntry(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            imageURL: imageURL,
            artworkSeed: artworkSeed,
            spotifyID: spotifyID,
            spotifyURI: spotifyURI,
            rating: rating,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            tags: normalizedTags(tags),
            discoveredAt: discoveredAt
        )
        context.insert(entry)
        try? context.save()
        return entry
    }

    @discardableResult
    static func addSong(
        title: String,
        artistName: String,
        albumTitle: String,
        releaseYear: Int,
        durationSeconds: Int,
        artworkURL: String? = nil,
        artworkSeed: String? = nil,
        spotifyID: String? = nil,
        spotifyURI: String? = nil,
        rating: Int,
        notes: String,
        tags: [String],
        discoveredAt: Date,
        in context: ModelContext
    ) -> SongEntry {
        let entry = SongEntry(
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            artistName: artistName.trimmingCharacters(in: .whitespacesAndNewlines),
            albumTitle: albumTitle.trimmingCharacters(in: .whitespacesAndNewlines),
            releaseYear: releaseYear,
            durationSeconds: durationSeconds,
            artworkURL: artworkURL,
            artworkSeed: artworkSeed,
            spotifyID: spotifyID,
            spotifyURI: spotifyURI,
            rating: rating,
            isFavorite: true,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            tags: normalizedTags(tags),
            discoveredAt: discoveredAt
        )
        context.insert(entry)
        try? context.save()
        return entry
    }

    @discardableResult
    static func createShelf(
        name: String,
        moodTag: String = "",
        summary: String = "",
        in context: ModelContext
    ) -> Shelf {
        let existing = (try? context.fetch(FetchDescriptor<Shelf>())) ?? []
        let nextOrder = (existing.map(\.sortOrder).max() ?? -1) + 1
        let shelf = Shelf(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            moodTag: moodTag.trimmingCharacters(in: .whitespacesAndNewlines),
            summary: summary.trimmingCharacters(in: .whitespacesAndNewlines),
            sortOrder: nextOrder
        )
        context.insert(shelf)
        try? context.save()
        return shelf
    }

    static func addAlbum(_ album: Album, to shelf: Shelf) {
        if !shelf.albums.contains(where: { $0.id == album.id }) {
            shelf.albums.append(album)
        }
        if !shelf.albumOrder.contains(album.id) {
            shelf.albumOrder.append(album.id)
        }
        shelf.updatedAt = .now
    }

    static func removeAlbum(_ album: Album, from shelf: Shelf) {
        shelf.albums.removeAll { $0.id == album.id }
        shelf.albumOrder.removeAll { $0 == album.id }
        shelf.updatedAt = .now
    }

    static func toggleAlbum(_ album: Album, on shelf: Shelf) {
        if shelf.albums.contains(where: { $0.id == album.id }) {
            removeAlbum(album, from: shelf)
        } else {
            addAlbum(album, to: shelf)
        }
    }

    static func normalizedTags(_ raw: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for tag in raw {
            let clean = tag.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !clean.isEmpty, !seen.contains(clean) else { continue }
            seen.insert(clean)
            result.append(clean)
        }
        return result
    }

    static func allTags(albums: [Album], artists: [ArtistEntry], songs: [SongEntry]) -> [String] {
        var counts: [String: Int] = [:]
        for tag in albums.flatMap(\.tags) + artists.flatMap(\.tags) + songs.flatMap(\.tags) {
            counts[tag, default: 0] += 1
        }
        return counts.sorted { lhs, rhs in
            if lhs.value != rhs.value { return lhs.value > rhs.value }
            return lhs.key < rhs.key
        }.map(\.key)
    }

    // MARK: - JSON export

    static func exportJSON(in context: ModelContext) throws -> Data {
        let albums = (try? context.fetch(FetchDescriptor<Album>(sortBy: [SortDescriptor(\.catalogNumber)]))) ?? []
        let artists = (try? context.fetch(FetchDescriptor<ArtistEntry>(sortBy: [SortDescriptor(\.name)]))) ?? []
        let songs = (try? context.fetch(FetchDescriptor<SongEntry>(sortBy: [SortDescriptor(\.addedAt, order: .reverse)]))) ?? []
        let shelves = (try? context.fetch(FetchDescriptor<Shelf>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []

        let snapshot = CrateExportSnapshot(
            albums: albums.map { album in
                CrateExportSnapshot.AlbumDTO(
                    id: album.id,
                    catalogNumber: album.catalogNumber,
                    title: album.title,
                    artistName: album.artistName,
                    releaseYear: album.releaseYear,
                    artworkURL: album.artworkURL,
                    spotifyID: album.spotifyID,
                    spotifyURI: album.spotifyURI,
                    rating: album.rating,
                    notes: album.notes,
                    tags: album.tags,
                    discoveredAt: album.discoveredAt,
                    addedAt: album.addedAt,
                    updatedAt: album.updatedAt,
                    tracks: album.sortedTracks.map {
                        CrateExportSnapshot.TrackDTO(
                            id: $0.id,
                            number: $0.number,
                            title: $0.title,
                            durationSeconds: $0.durationSeconds,
                            isFavorite: $0.isFavorite,
                            spotifyID: $0.spotifyID
                        )
                    }
                )
            },
            artists: artists.map {
                CrateExportSnapshot.ArtistDTO(
                    id: $0.id,
                    name: $0.name,
                    imageURL: $0.imageURL,
                    spotifyID: $0.spotifyID,
                    rating: $0.rating,
                    notes: $0.notes,
                    tags: $0.tags,
                    discoveredAt: $0.discoveredAt,
                    addedAt: $0.addedAt
                )
            },
            songs: songs.map {
                CrateExportSnapshot.SongDTO(
                    id: $0.id,
                    title: $0.title,
                    artistName: $0.artistName,
                    albumTitle: $0.albumTitle,
                    releaseYear: $0.releaseYear,
                    durationSeconds: $0.durationSeconds,
                    spotifyID: $0.spotifyID,
                    rating: $0.rating,
                    isFavorite: $0.isFavorite,
                    notes: $0.notes,
                    tags: $0.tags,
                    discoveredAt: $0.discoveredAt,
                    addedAt: $0.addedAt
                )
            },
            shelves: shelves.map {
                CrateExportSnapshot.ShelfDTO(
                    id: $0.id,
                    name: $0.name,
                    moodTag: $0.moodTag,
                    summary: $0.summary,
                    sortOrder: $0.sortOrder,
                    albumIDs: $0.orderedAlbums.map(\.id)
                )
            }
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(snapshot)
    }

    // MARK: - Filler cleanup, backfill & library reset

    private static let sampleAlbumSeeds: Set<String> = [
        "sketches-for-dusk-0",
        "after-the-rain-3",
        "static-and-drift-6",
        "coastal-echoes-2",
        "subterranean-4",
        "quiet-hours-5",
        "architecture-of-sound-1",
        "dust-and-light-7",
    ]

    private static let sampleArtistSeeds: Set<String> = [
        "camille-v-portrait",
        "keith-vance-portrait",
    ]

    private static let sampleSongSeeds: Set<String> = [
        "room-402-nadia",
        "kaito-kyoto-snow",
    ]

    private static let sampleShelfNames: Set<String> = [
        "Late Night",
        "Desert Island Albums",
        "Sunday Morning",
    ]

    private static let sampleAlbumTitles: Set<String> = [
        "Sketches for Dusk",
        "After the Rain",
        "Static & Drift",
        "Coastal Echoes",
        "Subterranean",
        "Quiet Hours",
        "The Architecture of Sound",
        "Dust & Light",
    ]

    /// Runs once on upgrade to remove Milestone 1 filler content while keeping
    /// all real albums, artists, songs, and custom shelves the user added.
    @MainActor
    static func runOneTimeMigrations(in context: ModelContext) {
        let defaults = UserDefaults.standard

        if !defaults.bool(forKey: "crate.purgedSampleFillerV2") {
            let ok = purgeSampleFiller(in: context)
            if ok {
                defaults.set(true, forKey: "crate.purgedSampleFillerV2")
            }
        }

        backfillTrackURIs(in: context)
    }

    @discardableResult
    @MainActor
    static func purgeSampleFiller(in context: ModelContext) -> Bool {
        let albums = (try? context.fetch(FetchDescriptor<Album>())) ?? []
        var removedAnySampleAlbum = false
        var deletedAlbumIDs = Set<UUID>()

        for album in albums {
            let isMockSpotify = album.spotifyID?.hasPrefix("sp-") == true
            let isSeededSample = album.spotifyID == nil && (
                sampleAlbumSeeds.contains(album.artworkSeed) || sampleAlbumTitles.contains(album.title)
            )
            guard isMockSpotify || isSeededSample else { continue }

            let attachedShelves = Array(album.shelves)
            for shelf in attachedShelves {
                removeAlbum(album, from: shelf)
            }
            album.shelves.removeAll()
            deletedAlbumIDs.insert(album.id)
            context.delete(album)
            removedAnySampleAlbum = true
        }

        let artists = (try? context.fetch(FetchDescriptor<ArtistEntry>())) ?? []
        for artist in artists {
            let isMock = artist.spotifyID?.hasPrefix("sp-") == true
            let isSeeded = artist.spotifyID == nil && sampleArtistSeeds.contains(artist.artworkSeed)
            if isMock || isSeeded {
                context.delete(artist)
            }
        }

        let songs = (try? context.fetch(FetchDescriptor<SongEntry>())) ?? []
        for song in songs {
            let isMock = song.spotifyID?.hasPrefix("sp-") == true
            let isSeeded = song.spotifyID == nil && sampleSongSeeds.contains(song.artworkSeed)
            if isMock || isSeeded {
                context.delete(song)
            }
        }

        do {
            try context.save()
        } catch {
            return false
        }

        // Remove default sample shelves ONLY if they hold no real user albums
        let shelves = (try? context.fetch(FetchDescriptor<Shelf>())) ?? []
        for shelf in shelves where sampleShelfNames.contains(shelf.name) {
            let hasRealAlbums = shelf.albums.contains { !deletedAlbumIDs.contains($0.id) }
            if !hasRealAlbums {
                context.delete(shelf)
            }
        }

        // Re-number remaining real albums cleanly starting from No. 001
        if removedAnySampleAlbum {
            let remaining = (try? context.fetch(FetchDescriptor<Album>(sortBy: [SortDescriptor(\.addedAt)]))) ?? []
            for (index, album) in remaining.enumerated() {
                album.catalogNumber = index + 1
            }
        }

        do {
            try context.save()
            return true
        } catch {
            return false
        }
    }

    /// Backfills missing spotifyURI on tracks of previously added Spotify albums.
    static func backfillTrackURIs(in context: ModelContext) {
        let tracks = (try? context.fetch(FetchDescriptor<Track>())) ?? []
        var changed = false
        for track in tracks where track.spotifyURI == nil {
            if let sid = track.spotifyID, !sid.isEmpty {
                track.spotifyURI = "spotify:track:\(sid)"
                changed = true
            }
        }
        if changed {
            try? context.save()
        }
    }

    static func clearAllData(in context: ModelContext) {
        try? context.delete(model: Shelf.self)
        try? context.delete(model: Track.self)
        try? context.delete(model: Album.self)
        try? context.delete(model: ArtistEntry.self)
        try? context.delete(model: SongEntry.self)
        try? context.save()
    }
}
