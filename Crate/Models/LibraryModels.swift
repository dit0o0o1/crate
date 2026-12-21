import Foundation
import SwiftData

// MARK: - Album

@Model
final class Album {
    var id: UUID
    var catalogNumber: Int
    var title: String
    var artistName: String
    var releaseYear: Int
    var artworkURL: String?
    var artworkSeed: String
    var spotifyID: String?
    var spotifyURI: String?
    /// Whole stars only: 0 = unrated, 1...5 = rated.
    var rating: Int
    var notes: String
    var tags: [String]
    var discoveredAt: Date
    var addedAt: Date
    var updatedAt: Date

    @Relationship(deleteRule: .cascade, inverse: \Track.album)
    var tracks: [Track] = []

    var shelves: [Shelf] = []

    init(
        id: UUID = UUID(),
        catalogNumber: Int,
        title: String,
        artistName: String,
        releaseYear: Int,
        artworkURL: String? = nil,
        artworkSeed: String? = nil,
        spotifyID: String? = nil,
        spotifyURI: String? = nil,
        rating: Int = 0,
        notes: String = "",
        tags: [String] = [],
        discoveredAt: Date = .now,
        addedAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.catalogNumber = catalogNumber
        self.title = title
        self.artistName = artistName
        self.releaseYear = releaseYear
        self.artworkURL = artworkURL
        self.artworkSeed = artworkSeed ?? "\(title)-\(artistName)"
        self.spotifyID = spotifyID
        self.spotifyURI = spotifyURI
        self.rating = min(max(rating, 0), 5)
        self.notes = notes
        self.tags = tags
        self.discoveredAt = discoveredAt
        self.addedAt = addedAt
        self.updatedAt = updatedAt
    }

    var sortedTracks: [Track] {
        tracks.sorted { $0.number < $1.number }
    }

    var totalDurationSeconds: Int {
        tracks.reduce(0) { $0 + $1.durationSeconds }
    }

    var metadataLine: String {
        var parts: [String] = []
        if releaseYear > 0 { parts.append(String(releaseYear)) }
        if !tracks.isEmpty {
            parts.append("\(tracks.count) \(tracks.count == 1 ? "track" : "tracks")")
            if totalDurationSeconds > 0 {
                parts.append(CrateFormat.totalMinutes(totalDurationSeconds))
            }
        }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Track (belongs to an Album)

@Model
final class Track {
    var id: UUID
    var number: Int
    var title: String
    var durationSeconds: Int
    var isFavorite: Bool
    var spotifyID: String?
    var spotifyURI: String?
    var notes: String
    var album: Album?

    init(
        id: UUID = UUID(),
        number: Int,
        title: String,
        durationSeconds: Int,
        isFavorite: Bool = false,
        spotifyID: String? = nil,
        spotifyURI: String? = nil,
        notes: String = ""
    ) {
        self.id = id
        self.number = number
        self.title = title
        self.durationSeconds = durationSeconds
        self.isFavorite = isFavorite
        self.spotifyID = spotifyID
        self.spotifyURI = spotifyURI
        self.notes = notes
    }
}

// MARK: - ArtistEntry (lightweight artist card)

@Model
final class ArtistEntry {
    var id: UUID
    var name: String
    var imageURL: String?
    var artworkSeed: String
    var spotifyID: String?
    var spotifyURI: String?
    /// Whole stars only: 0 = unrated, 1...5 = rated.
    var rating: Int
    var notes: String
    var tags: [String]
    var discoveredAt: Date
    var addedAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        imageURL: String? = nil,
        artworkSeed: String? = nil,
        spotifyID: String? = nil,
        spotifyURI: String? = nil,
        rating: Int = 0,
        notes: String = "",
        tags: [String] = [],
        discoveredAt: Date = .now,
        addedAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.imageURL = imageURL
        self.artworkSeed = artworkSeed ?? name
        self.spotifyID = spotifyID
        self.spotifyURI = spotifyURI
        self.rating = min(max(rating, 0), 5)
        self.notes = notes
        self.tags = tags
        self.discoveredAt = discoveredAt
        self.addedAt = addedAt
        self.updatedAt = updatedAt
    }
}

// MARK: - SongEntry (standalone saved song card)

@Model
final class SongEntry {
    var id: UUID
    var title: String
    var artistName: String
    var albumTitle: String
    var releaseYear: Int
    var durationSeconds: Int
    var artworkURL: String?
    var artworkSeed: String
    var spotifyID: String?
    var spotifyURI: String?
    /// Whole stars only: 0 = unrated, 1...5 = rated.
    var rating: Int
    var isFavorite: Bool
    var notes: String
    var tags: [String]
    var discoveredAt: Date
    var addedAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        artistName: String,
        albumTitle: String = "",
        releaseYear: Int = 0,
        durationSeconds: Int = 0,
        artworkURL: String? = nil,
        artworkSeed: String? = nil,
        spotifyID: String? = nil,
        spotifyURI: String? = nil,
        rating: Int = 0,
        isFavorite: Bool = true,
        notes: String = "",
        tags: [String] = [],
        discoveredAt: Date = .now,
        addedAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.title = title
        self.artistName = artistName
        self.albumTitle = albumTitle
        self.releaseYear = releaseYear
        self.durationSeconds = durationSeconds
        self.artworkURL = artworkURL
        self.artworkSeed = artworkSeed ?? "\(albumTitle.isEmpty ? title : albumTitle)-\(artistName)"
        self.spotifyID = spotifyID
        self.spotifyURI = spotifyURI
        self.rating = min(max(rating, 0), 5)
        self.isFavorite = isFavorite
        self.notes = notes
        self.tags = tags
        self.discoveredAt = discoveredAt
        self.addedAt = addedAt
        self.updatedAt = updatedAt
    }
}

// MARK: - Shelf (hand-curated collection)

@Model
final class Shelf {
    var id: UUID
    var name: String
    var moodTag: String
    var summary: String
    var sortOrder: Int
    var albumOrder: [UUID]
    var createdAt: Date
    var updatedAt: Date

    @Relationship(inverse: \Album.shelves)
    var albums: [Album] = []

    init(
        id: UUID = UUID(),
        name: String,
        moodTag: String = "",
        summary: String = "",
        sortOrder: Int = 0,
        albumOrder: [UUID] = [],
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.moodTag = moodTag
        self.summary = summary
        self.sortOrder = sortOrder
        self.albumOrder = albumOrder
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var orderedAlbums: [Album] {
        let indexByID = Dictionary(uniqueKeysWithValues: albumOrder.enumerated().map { ($1, $0) })
        return albums.sorted { lhs, rhs in
            let li = indexByID[lhs.id] ?? Int.max
            let ri = indexByID[rhs.id] ?? Int.max
            if li != ri { return li < ri }
            return lhs.addedAt > rhs.addedAt
        }
    }
}
