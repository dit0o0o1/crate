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
            let track = Track(
                number: stub.number,
                title: stub.title,
                durationSeconds: stub.durationSeconds,
                spotifyID: stub.id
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

    // MARK: - Sample library seeding

    static func seedIfEmpty(in context: ModelContext) {
        let count = (try? context.fetchCount(FetchDescriptor<Album>())) ?? 0
        guard count == 0 else { return }
        seedSampleData(in: context)
    }

    static func resetToSampleData(in context: ModelContext) {
        try? context.delete(model: Shelf.self)
        try? context.delete(model: Track.self)
        try? context.delete(model: Album.self)
        try? context.delete(model: ArtistEntry.self)
        try? context.delete(model: SongEntry.self)
        try? context.save()
        seedSampleData(in: context)
    }

    private static func seedSampleData(in context: ModelContext) {
        let cal = Calendar.current
        func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
            cal.date(from: DateComponents(year: year, month: month, day: day)) ?? .now
        }

        // Shelves
        let lateNight = Shelf(
            name: "Late Night",
            moodTag: "MIDNIGHT MOOD",
            summary: "Headphones on, city lights through the window.",
            sortOrder: 0,
            createdAt: date(2026, 10, 12)
        )
        let desertIsland = Shelf(
            name: "Desert Island Albums",
            moodTag: "ALL-TIMERS",
            summary: "Records I could return to forever without skipping a track.",
            sortOrder: 1,
            createdAt: date(2026, 10, 15)
        )
        let sundayMorning = Shelf(
            name: "Sunday Morning",
            moodTag: "COFFEE & LIGHT",
            summary: "Warm acoustics and slow starts.",
            sortOrder: 2,
            createdAt: date(2026, 11, 2)
        )
        context.insert(lateNight)
        context.insert(desertIsland)
        context.insert(sundayMorning)

        // Albums
        let sketches = Album(
            catalogNumber: 47,
            title: "Sketches for Dusk",
            artistName: "Camille V.",
            releaseYear: 2019,
            artworkSeed: "sketches-for-dusk-0",
            rating: 4,
            notes: "The record that got me through the winter of '22. Best with headphones, walking home.",
            tags: ["late night", "walking", "winter"],
            discoveredAt: date(2022, 3, 3),
            addedAt: date(2026, 12, 18)
        )
        let sketchesTracks: [(Int, String, Int, Bool)] = [
            (1, "Dusk Prelude", 194, false),
            (2, "Empty Sidewalks", 261, true),
            (3, "Streetlamp Glow", 232, false),
            (4, "Fog & Asphalt", 308, false),
            (5, "Quiet Hours", 285, true),
            (6, "Midnight Tram", 217, false),
            (7, "Winter Solstice", 312, false),
            (8, "Walking Home", 298, false),
            (9, "Epilogue for Camille", 373, false),
        ]
        attachTracks(sketchesTracks, to: sketches)

        let afterRain = Album(
            catalogNumber: 52,
            title: "After the Rain",
            artistName: "Leo Marceau",
            releaseYear: 2023,
            artworkSeed: "after-the-rain-3",
            rating: 5,
            notes: "Warm felt piano and tape hiss. Feels like an apartment window steamed up from tea.",
            tags: ["rainy", "Sunday morning", "piano"],
            discoveredAt: date(2024, 1, 14),
            addedAt: date(2026, 12, 20)
        )
        attachTracks([
            (1, "Windowpane", 188, false),
            (2, "After the Rain", 244, true),
            (3, "Kettle & Wool", 211, false),
            (4, "Second Floor Light", 268, true),
            (5, "Cleared Skies", 295, false),
        ], to: afterRain)

        let staticDrift = Album(
            catalogNumber: 51,
            title: "Static & Drift",
            artistName: "Hana Park",
            releaseYear: 2021,
            artworkSeed: "static-and-drift-6",
            rating: 4,
            notes: "Crisp guitar loops and restrained percussion. Perfect when I need to focus.",
            tags: ["focus", "ambient", "walking"],
            discoveredAt: date(2023, 9, 8),
            addedAt: date(2026, 12, 15)
        )
        attachTracks([
            (1, "Tape Loop I", 204, false),
            (2, "Driftline", 252, true),
            (3, "Paper Lantern", 231, false),
            (4, "Northbound", 279, false),
            (5, "Static Rest", 318, true),
        ], to: staticDrift)

        let coastal = Album(
            catalogNumber: 50,
            title: "Coastal Echoes",
            artistName: "Saren Lind",
            releaseYear: 2020,
            artworkSeed: "coastal-echoes-2",
            rating: 5,
            notes: "First heard driving Highway 1 in fog. Every chorus opens up like the ocean.",
            tags: ["road trip", "Sunday morning", "coastal"],
            discoveredAt: date(2021, 7, 22),
            addedAt: date(2026, 12, 9)
        )
        attachTracks([
            (1, "Headland", 226, false),
            (2, "Salt & Cedar", 275, true),
            (3, "Gray Water", 248, false),
            (4, "Lighthouse", 310, true),
            (5, "Long Drive South", 289, false),
        ], to: coastal)

        let subterranean = Album(
            catalogNumber: 49,
            title: "Subterranean",
            artistName: "Theo Mercer",
            releaseYear: 2018,
            artworkSeed: "subterranean-4",
            rating: 4,
            notes: "Deep analog bass and muted trumpet. Unbeatable after midnight.",
            tags: ["late night", "jazz", "ambient"],
            discoveredAt: date(2020, 11, 19),
            addedAt: date(2026, 11, 27)
        )
        attachTracks([
            (1, "Platform 4", 242, false),
            (2, "Subterranean", 334, true),
            (3, "Brass in Rain", 288, false),
            (4, "Last Train", 305, true),
        ], to: subterranean)

        let quietHours = Album(
            catalogNumber: 48,
            title: "Quiet Hours",
            artistName: "Elena Rostova",
            releaseYear: 2022,
            artworkSeed: "quiet-hours-5",
            rating: 5,
            notes: "Cello and upright piano recorded in a small wooden room. You can hear the floorboards.",
            tags: ["late night", "winter", "piano"],
            discoveredAt: date(2023, 2, 11),
            addedAt: date(2026, 11, 19)
        )
        attachTracks([
            (1, "Three A.M.", 215, true),
            (2, "Wood & Bow", 264, false),
            (3, "Snow on the Sill", 290, true),
            (4, "Stillness", 247, false),
        ], to: quietHours)

        let architecture = Album(
            catalogNumber: 46,
            title: "The Architecture of Sound",
            artistName: "Keith Vance",
            releaseYear: 1974,
            artworkSeed: "architecture-of-sound-1",
            rating: 5,
            notes: "Classic spiritual jazz pressing. The percussion break on track 2 never gets old.",
            tags: ["jazz", "Sunday morning", "vinyl"],
            discoveredAt: date(2019, 5, 4),
            addedAt: date(2026, 11, 6)
        )
        attachTracks([
            (1, "Blueprint", 342, false),
            (2, "Cantilever", 418, true),
            (3, "Courtyard", 296, false),
            (4, "Golden Ratio", 384, true),
        ], to: architecture)

        let dustLight = Album(
            catalogNumber: 45,
            title: "Dust & Light",
            artistName: "Maya Lin",
            releaseYear: 2021,
            artworkSeed: "dust-and-light-7",
            rating: 5,
            notes: "Sunlit indie folk that somehow feels both nostalgic and brand new.",
            tags: ["Sunday morning", "road trip", "warm"],
            discoveredAt: date(2022, 8, 17),
            addedAt: date(2026, 10, 28)
        )
        attachTracks([
            (1, "Afternoon Dust", 214, true),
            (2, "Open Curtains", 248, false),
            (3, "Gold on the Floor", 273, true),
            (4, "Evening Quiet", 239, false),
        ], to: dustLight)

        let albums = [afterRain, staticDrift, coastal, subterranean, quietHours, sketches, architecture, dustLight]
        for album in albums {
            context.insert(album)
        }

        // Populate curated shelves
        for album in [sketches, subterranean, quietHours] {
            addAlbum(album, to: lateNight)
        }
        for album in [architecture, dustLight, coastal, afterRain] {
            addAlbum(album, to: desertIsland)
        }
        for album in [afterRain, coastal, dustLight, staticDrift] {
            addAlbum(album, to: sundayMorning)
        }

        // Saved Artists (lightweight cards)
        let camille = ArtistEntry(
            name: "Camille V.",
            artworkSeed: "camille-v-portrait",
            rating: 5,
            notes: "Every record feels like a late walk home.",
            tags: ["ambient", "piano", "late night"],
            discoveredAt: date(2022, 3, 3),
            addedAt: date(2026, 11, 2)
        )
        let keith = ArtistEntry(
            name: "Keith Vance",
            artworkSeed: "keith-vance-portrait",
            rating: 5,
            notes: "Warmest horn arrangements of the 1970s.",
            tags: ["jazz", "vinyl"],
            discoveredAt: date(2019, 5, 4),
            addedAt: date(2026, 11, 6)
        )
        context.insert(camille)
        context.insert(keith)

        // Standalone Saved Songs (lightweight cards)
        let savedSong1 = SongEntry(
            title: "Midnight Tea",
            artistName: "Nadia El-Amin",
            albumTitle: "Room 402",
            releaseYear: 2023,
            durationSeconds: 234,
            artworkSeed: "room-402-nadia",
            rating: 5,
            isFavorite: true,
            notes: "Never got into the full album, but this track is pure magic.",
            tags: ["late night", "rainy"],
            discoveredAt: date(2025, 11, 14),
            addedAt: date(2026, 12, 11)
        )
        let savedSong2 = SongEntry(
            title: "First Snow in Kyoto",
            artistName: "Kaito Tanaka",
            albumTitle: "Single",
            releaseYear: 2024,
            durationSeconds: 198,
            artworkSeed: "kaito-kyoto-snow",
            rating: 4,
            isFavorite: true,
            notes: "Found on a late-night playlist; acoustic guitar and distant rain.",
            tags: ["winter", "walking"],
            discoveredAt: date(2026, 1, 20),
            addedAt: date(2026, 12, 5)
        )
        context.insert(savedSong1)
        context.insert(savedSong2)

        try? context.save()
    }

    private static func attachTracks(_ items: [(Int, String, Int, Bool)], to album: Album) {
        for (num, title, duration, fav) in items {
            let track = Track(number: num, title: title, durationSeconds: duration, isFavorite: fav)
            track.album = album
            album.tracks.append(track)
        }
    }
}
