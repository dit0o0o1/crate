import Foundation

enum SpotifyAPIError: LocalizedError {
    case invalidLink
    case httpError(Int, String)
    case decodingError

    var errorDescription: String? {
        switch self {
        case .invalidLink:
            return "Couldn't recognize a Spotify album, artist, or song link."
        case .httpError(let code, let detail):
            return "Spotify returned HTTP \(code): \(detail)"
        case .decodingError:
            return "Couldn't read Spotify's response."
        }
    }
}

enum SpotifyPlaybackOutcome {
    case started
    case noActiveDevice
    case premiumRequired
}

struct ParsedSpotifyLink {
    let kind: CrateItemKind
    let id: String
}

// MARK: - Link parser (handles open.spotify.com, intl-xx, spotify: URIs, and spotify.link short URLs)

enum SpotifyLinkParser {
    /// Extracts a Spotify URL or URI from raw pasted/shared text.
    static func extractCandidateURL(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // Direct spotify: URI
        if let range = trimmed.range(of: #"spotify:(album|track|artist):[A-Za-z0-9]+"#, options: .regularExpression) {
            return String(trimmed[range])
        }

        // Standard open.spotify.com or spotify.link URL anywhere in shared text
        if let range = trimmed.range(of: #"https?://[^\s]+"#, options: .regularExpression) {
            let candidate = String(trimmed[range]).trimmingCharacters(in: CharacterSet(charactersIn: ".,)>]\"'"))
            if candidate.contains("spotify.com") || candidate.contains("spotify.link") || candidate.contains("spoti.fi") {
                return candidate
            }
        }
        return nil
    }

    /// Parses a normalized Spotify URL or URI into (kind, id).
    static func parse(_ raw: String) -> ParsedSpotifyLink? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)

        // spotify:album:<id>
        if trimmed.hasPrefix("spotify:") {
            let parts = trimmed.split(separator: ":")
            guard parts.count >= 3 else { return nil }
            let typeStr = String(parts[1]).lowercased()
            let id = String(parts[2])
            guard !id.isEmpty else { return nil }
            switch typeStr {
            case "album": return ParsedSpotifyLink(kind: .album, id: id)
            case "artist": return ParsedSpotifyLink(kind: .artist, id: id)
            case "track": return ParsedSpotifyLink(kind: .song, id: id)
            default: return nil
            }
        }

        guard let url = URL(string: trimmed) else { return nil }
        let segments = url.pathComponents.filter { $0 != "/" }
        // Handles both /album/<id> and /intl-en/album/<id>
        for index in segments.indices {
            let seg = segments[index].lowercased()
            let nextIndex = segments.index(after: index)
            guard nextIndex < segments.endIndex else { continue }
            let id = segments[nextIndex]
            guard !id.isEmpty else { continue }
            switch seg {
            case "album": return ParsedSpotifyLink(kind: .album, id: id)
            case "artist": return ParsedSpotifyLink(kind: .artist, id: id)
            case "track": return ParsedSpotifyLink(kind: .song, id: id)
            default: continue
            }
        }
        return nil
    }

    /// Follows redirects for short links like https://spotify.link/...
    static func resolveIfShortLink(_ raw: String) async -> String {
        if parse(raw) != nil { return raw }
        guard let url = URL(string: raw),
              let host = url.host?.lowercased(),
              host.contains("spotify.link") || host.contains("spoti.fi") else {
            return raw
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 8
        if let (_, response) = try? await URLSession.shared.data(for: request),
           let finalURL = response.url?.absoluteString {
            return finalURL
        }
        return raw
    }

    /// Converts a spotify: URI to an https://open.spotify.com/... URL for universal opening.
    static func webURL(for spotifyURI: String?) -> URL? {
        guard let spotifyURI, let parsed = parse(spotifyURI) else { return nil }
        let segment: String
        switch parsed.kind {
        case .album: segment = "album"
        case .artist: segment = "artist"
        case .song: segment = "track"
        }
        return URL(string: "https://open.spotify.com/\(segment)/\(parsed.id)")
    }
}

// MARK: - Live Spotify Web API Client

struct SpotifyWebAPI {
    private let baseURL = "https://api.spotify.com/v1"

    func fetchCurrentUserDisplayName(accessToken: String) async throws -> String {
        struct ProfileDTO: Decodable {
            let display_name: String?
            let id: String
        }
        let dto: ProfileDTO = try await get("/me", accessToken: accessToken)
        return (dto.display_name?.isEmpty == false ? dto.display_name : nil) ?? dto.id
    }

    func fetchNowPlayingOrRecent(accessToken: String) async throws -> (item: SpotifyCatalogItem, isCurrentlyPlaying: Bool)? {
        // 1. Try actively playing track
        if let data = try await getRaw("/me/player/currently-playing", accessToken: accessToken), !data.isEmpty {
            if let dto = try? JSONDecoder().decode(CurrentlyPlayingDTO.self, from: data),
               let track = dto.item {
                return (mapTrack(track), true)
            }
        }

        // 2. Fall back to most recently played track
        if let data = try await getRaw("/me/player/recently-played?limit=1", accessToken: accessToken), !data.isEmpty {
            if let dto = try? JSONDecoder().decode(RecentlyPlayedDTO.self, from: data),
               let track = dto.items.first?.track {
                return (mapTrack(track), false)
            }
        }

        return nil
    }

    func search(query: String, accessToken: String) async throws -> [SpotifyCatalogItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        var components = URLComponents(string: "\(baseURL)/search")!
        components.queryItems = [
            URLQueryItem(name: "q", value: trimmed),
            URLQueryItem(name: "type", value: "album,artist,track"),
            URLQueryItem(name: "limit", value: "6"),
        ]
        guard let url = components.url else { return [] }

        let dto: SearchResponseDTO = try await getURL(url, accessToken: accessToken)
        let albums = (dto.albums?.items ?? []).map(mapSimpleAlbum)
        let artists = (dto.artists?.items ?? []).map(mapArtist)
        let tracks = (dto.tracks?.items ?? []).map(mapTrack)
        return albums + tracks + artists
    }

    func fetchAlbum(id: String, accessToken: String) async throws -> SpotifyCatalogItem {
        let dto: FullAlbumDTO = try await get("/albums/\(id)", accessToken: accessToken)
        return mapFullAlbum(dto)
    }

    func fetchTrackWithAlbum(id: String, accessToken: String) async throws -> SpotifyCatalogItem {
        let dto: TrackDTO = try await get("/tracks/\(id)", accessToken: accessToken)
        var item = mapTrack(dto)
        if let albumID = dto.album?.id,
           let fullAlbum = try? await fetchAlbum(id: albumID, accessToken: accessToken) {
            item = SpotifyCatalogItem(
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
        }
        return item
    }

    func fetchArtist(id: String, accessToken: String) async throws -> SpotifyCatalogItem {
        let dto: ArtistDTO = try await get("/artists/\(id)", accessToken: accessToken)
        return mapArtist(dto)
    }

    func fetchByLink(_ raw: String, accessToken: String) async throws -> SpotifyCatalogItem {
        let candidate = SpotifyLinkParser.extractCandidateURL(from: raw) ?? raw
        let resolved = await SpotifyLinkParser.resolveIfShortLink(candidate)
        guard let parsed = SpotifyLinkParser.parse(resolved) else {
            throw SpotifyAPIError.invalidLink
        }
        switch parsed.kind {
        case .album:
            return try await fetchAlbum(id: parsed.id, accessToken: accessToken)
        case .artist:
            return try await fetchArtist(id: parsed.id, accessToken: accessToken)
        case .song:
            return try await fetchTrackWithAlbum(id: parsed.id, accessToken: accessToken)
        }
    }

    func startPlayback(spotifyURI: String, accessToken: String) async throws -> SpotifyPlaybackOutcome {
        var request = URLRequest(url: URL(string: "\(baseURL)/me/player/play")!)
        request.httpMethod = "PUT"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: Any]
        if spotifyURI.contains(":track:") {
            payload = ["uris": [spotifyURI]]
        } else {
            payload = ["context_uri": spotifyURI]
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            return .noActiveDevice
        }
        switch http.statusCode {
        case 200...299:
            return .started
        case 404:
            return .noActiveDevice
        case 403:
            let body = String(data: data, encoding: .utf8) ?? ""
            if body.localizedCaseInsensitiveContains("PREMIUM_REQUIRED") {
                return .premiumRequired
            }
            return .noActiveDevice
        default:
            let detail = String(data: data, encoding: .utf8) ?? ""
            throw SpotifyAPIError.httpError(http.statusCode, detail)
        }
    }

    // MARK: - HTTP helpers

    private func get<T: Decodable>(_ path: String, accessToken: String) async throws -> T {
        guard let url = URL(string: "\(baseURL)\(path)") else {
            throw SpotifyAPIError.invalidLink
        }
        return try await getURL(url, accessToken: accessToken)
    }

    private func getURL<T: Decodable>(_ url: URL, accessToken: String) async throws -> T {
        guard let data = try await getRawURL(url, accessToken: accessToken) else {
            throw SpotifyAPIError.decodingError
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw SpotifyAPIError.decodingError
        }
    }

    private func getRaw(_ path: String, accessToken: String) async throws -> Data? {
        guard let url = URL(string: "\(baseURL)\(path)") else { return nil }
        return try await getRawURL(url, accessToken: accessToken)
    }

    private func getRawURL(_ url: URL, accessToken: String) async throws -> Data? {
        var request = URLRequest(url: url)
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 12

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw SpotifyAPIError.httpError(0, "No response")
        }
        if http.statusCode == 204 { return nil }
        guard (200..<300).contains(http.statusCode) else {
            let detail = String(data: data, encoding: .utf8) ?? ""
            throw SpotifyAPIError.httpError(http.statusCode, detail)
        }
        return data
    }

    // MARK: - DTOs & mapping

    private struct ImageDTO: Decodable {
        let url: String
    }

    private struct SimpleArtistDTO: Decodable {
        let id: String?
        let name: String
    }

    private struct ArtistDTO: Decodable {
        let id: String
        let name: String
        let uri: String?
        let images: [ImageDTO]?
    }

    private struct SimpleAlbumDTO: Decodable {
        let id: String
        let name: String
        let uri: String?
        let release_date: String?
        let images: [ImageDTO]?
        let artists: [SimpleArtistDTO]?
    }

    private struct AlbumTrackDTO: Decodable {
        let id: String
        let track_number: Int
        let name: String
        let duration_ms: Int
    }

    private struct FullAlbumDTO: Decodable {
        let id: String
        let name: String
        let uri: String?
        let release_date: String?
        let images: [ImageDTO]?
        let artists: [SimpleArtistDTO]?
        let tracks: TracksPageDTO?

        struct TracksPageDTO: Decodable {
            let items: [AlbumTrackDTO]
        }
    }

    private struct TrackDTO: Decodable {
        let id: String
        let name: String
        let uri: String?
        let duration_ms: Int?
        let artists: [SimpleArtistDTO]?
        let album: SimpleAlbumDTO?
    }

    private struct CurrentlyPlayingDTO: Decodable {
        let item: TrackDTO?
    }

    private struct RecentlyPlayedDTO: Decodable {
        let items: [HistoryItem]
        struct HistoryItem: Decodable {
            let track: TrackDTO
        }
    }

    private struct SearchResponseDTO: Decodable {
        let albums: Page<SimpleAlbumDTO>?
        let artists: Page<ArtistDTO>?
        let tracks: Page<TrackDTO>?

        struct Page<T: Decodable>: Decodable {
            let items: [T]
        }
    }

    private func parseYear(_ releaseDate: String?) -> Int {
        guard let releaseDate, releaseDate.count >= 4 else { return 0 }
        return Int(releaseDate.prefix(4)) ?? 0
    }

    private func mapSimpleAlbum(_ dto: SimpleAlbumDTO) -> SpotifyCatalogItem {
        let artists = (dto.artists ?? []).map(\.name).joined(separator: ", ")
        return SpotifyCatalogItem(
            id: dto.id,
            kind: .album,
            title: dto.name,
            artistName: artists.isEmpty ? "Unknown Artist" : artists,
            artistID: dto.artists?.first?.id,
            albumTitle: dto.name,
            albumID: dto.id,
            releaseYear: parseYear(dto.release_date),
            artworkURL: dto.images?.first?.url,
            artworkSeed: dto.id,
            spotifyURI: dto.uri ?? "spotify:album:\(dto.id)"
        )
    }

    private func mapFullAlbum(_ dto: FullAlbumDTO) -> SpotifyCatalogItem {
        let artists = (dto.artists ?? []).map(\.name).joined(separator: ", ")
        let trackStubs = (dto.tracks?.items ?? []).map {
            SpotifyTrackStub(
                id: $0.id,
                number: $0.track_number,
                title: $0.name,
                durationSeconds: $0.duration_ms / 1000
            )
        }
        return SpotifyCatalogItem(
            id: dto.id,
            kind: .album,
            title: dto.name,
            artistName: artists.isEmpty ? "Unknown Artist" : artists,
            artistID: dto.artists?.first?.id,
            albumTitle: dto.name,
            albumID: dto.id,
            releaseYear: parseYear(dto.release_date),
            artworkURL: dto.images?.first?.url,
            artworkSeed: dto.id,
            spotifyURI: dto.uri ?? "spotify:album:\(dto.id)",
            tracks: trackStubs
        )
    }

    private func mapArtist(_ dto: ArtistDTO) -> SpotifyCatalogItem {
        SpotifyCatalogItem(
            id: dto.id,
            kind: .artist,
            title: dto.name,
            artistName: dto.name,
            artistID: dto.id,
            artworkURL: dto.images?.first?.url,
            artworkSeed: dto.id,
            spotifyURI: dto.uri ?? "spotify:artist:\(dto.id)"
        )
    }

    private func mapTrack(_ dto: TrackDTO) -> SpotifyCatalogItem {
        let artists = (dto.artists ?? []).map(\.name).joined(separator: ", ")
        return SpotifyCatalogItem(
            id: dto.id,
            kind: .song,
            title: dto.name,
            artistName: artists.isEmpty ? "Unknown Artist" : artists,
            artistID: dto.artists?.first?.id,
            albumTitle: dto.album?.name ?? "",
            albumID: dto.album?.id,
            releaseYear: parseYear(dto.album?.release_date),
            durationSeconds: (dto.duration_ms ?? 0) / 1000,
            artworkURL: dto.album?.images?.first?.url,
            artworkSeed: dto.album?.id ?? dto.id,
            spotifyURI: dto.uri ?? "spotify:track:\(dto.id)"
        )
    }
}
