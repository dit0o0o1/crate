import SwiftData
import SwiftUI

enum SearchScope: String, CaseIterable, Identifiable {
    case crate = "In my Crate"
    case spotify = "On Spotify"

    var id: String { rawValue }
}

struct SearchTabView: View {
    @Environment(SpotifyController.self) private var spotify

    @Query(sort: \Album.addedAt, order: .reverse) private var albums: [Album]
    @Query(sort: \ArtistEntry.name) private var artists: [ArtistEntry]
    @Query(sort: \SongEntry.addedAt, order: .reverse) private var songs: [SongEntry]

    @Binding var addDraft: AddItemDraft?

    @State private var query = ""
    @State private var scope: SearchScope = .crate
    @State private var activeTag: String? = nil
    @State private var spotifyResults: [SpotifyCatalogItem] = []
    @State private var isSearchingSpotify = false
    @State private var loadingItemID: String? = nil
    @State private var selectedArtistName: String? = nil
    @State private var selectedSong: SongEntry? = nil

    private var allTags: [String] {
        LibraryRepository.allTags(albums: albums, artists: artists, songs: songs)
    }

    private var cleanQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var matchingAlbums: [Album] {
        albums.filter { album in
            let tagOK = activeTag == nil || album.tags.contains(activeTag!)
            if cleanQuery.isEmpty { return tagOK }
            return tagOK && (
                album.title.lowercased().contains(cleanQuery)
                    || album.artistName.lowercased().contains(cleanQuery)
                    || album.notes.lowercased().contains(cleanQuery)
                    || album.tags.contains { $0.contains(cleanQuery) }
            )
        }
    }

    private var matchingAlbumTracks: [(track: Track, album: Album)] {
        guard !cleanQuery.isEmpty else { return [] }
        var hits: [(Track, Album)] = []
        for album in albums {
            if let activeTag, !album.tags.contains(activeTag) { continue }
            for track in album.sortedTracks where track.title.lowercased().contains(cleanQuery) {
                hits.append((track, album))
            }
        }
        return hits
    }

    private var matchingSongs: [SongEntry] {
        songs.filter { song in
            let tagOK = activeTag == nil || song.tags.contains(activeTag!)
            if cleanQuery.isEmpty { return activeTag != nil && tagOK }
            return tagOK && (
                song.title.lowercased().contains(cleanQuery)
                    || song.artistName.lowercased().contains(cleanQuery)
                    || song.albumTitle.lowercased().contains(cleanQuery)
                    || song.notes.lowercased().contains(cleanQuery)
            )
        }
    }

    private var matchingArtists: [String] {
        let names = Array(Set(artists.map(\.name) + albums.map(\.artistName))).sorted()
        return names.filter { name in
            if let activeTag {
                let matchesSaved = artists.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }?.tags.contains(activeTag) ?? false
                let matchesAlbum = albums.contains { $0.artistName.caseInsensitiveCompare(name) == .orderedSame && $0.tags.contains(activeTag) }
                if !matchesSaved && !matchesAlbum { return false }
            }
            if cleanQuery.isEmpty { return activeTag != nil }
            return name.lowercased().contains(cleanQuery)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Search")
                        .font(.crateDisplay)
                        .foregroundStyle(Theme.ink)

                    searchBar

                    Picker("Scope", selection: $scope) {
                        ForEach(SearchScope.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)

                    if scope == .crate {
                        crateSearchBody
                    } else {
                        spotifySearchBody
                    }
                }
                .padding(.horizontal, Theme.screenPadding)
                .padding(.top, 10)
                .padding(.bottom, 32)
            }
            .background { PaperBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Album.self) { album in
                AlbumDetailView(album: album)
            }
            .sheet(item: Binding(
                get: { selectedArtistName.map { ArtistSheetTarget(name: $0) } },
                set: { selectedArtistName = $0?.name }
            )) { target in
                ArtistCardSheet(artistName: target.name)
            }
            .sheet(item: $selectedSong) { song in
                SongCardSheet(song: song)
            }
            .task(id: "\(scope.rawValue)-\(query)-\(spotify.isLiveConnected)") {
                guard scope == .spotify else { return }
                if spotify.isLiveConnected {
                    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else {
                        spotifyResults = []
                        isSearchingSpotify = false
                        return
                    }
                    isSearchingSpotify = true
                    try? await Task.sleep(for: .milliseconds(300))
                    guard !Task.isCancelled else { return }
                    spotifyResults = await spotify.search(query: trimmed)
                    isSearchingSpotify = false
                } else {
                    spotifyResults = await spotify.search(query: query)
                }
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Theme.inkSecondary)

            TextField(
                scope == .crate ? "Search albums, songs, artists, notes…" : "Search Spotify albums, artists, songs…",
                text: $query
            )
            .font(.body)
            .foregroundStyle(Theme.ink)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()

            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.inkTertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            Capsule(style: .continuous)
                .fill(Theme.paperRaised)
                .overlay(Capsule(style: .continuous).stroke(Theme.rule, lineWidth: 0.9))
                .shadow(color: Color.black.opacity(0.03), radius: 4, x: 0, y: 2)
        )
    }

    // MARK: - In my Crate

    @ViewBuilder
    private var crateSearchBody: some View {
        if let activeTag {
            HStack(spacing: 8) {
                Text("Tag:")
                    .font(.caption)
                    .foregroundStyle(Theme.inkSecondary)
                TapeTag(text: activeTag, isSelected: true, removable: true) {
                    withAnimation { self.activeTag = nil }
                }
                Spacer()
            }
        }

        if cleanQuery.isEmpty && activeTag == nil {
            browseByTagSection
            if !albums.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    SectionRuleHeader(title: "Recent in Your Crate")
                    ForEach(albums.prefix(4)) { album in
                        NavigationLink(value: album) {
                            searchAlbumRow(album)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        } else {
            let hasHits = !matchingAlbums.isEmpty || !matchingSongs.isEmpty || !matchingAlbumTracks.isEmpty || !matchingArtists.isEmpty

            if !hasHits {
                VStack(spacing: 10) {
                    Text("Nothing in your Crate matches “\(query.isEmpty ? (activeTag ?? "") : query)”")
                        .font(.crateHeadline)
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                    Button {
                        scope = .spotify
                    } label: {
                        Text("Search on Spotify instead")
                    }
                    .buttonStyle(CrateOutlineButtonStyle())
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
            } else {
                if !matchingAlbums.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionRuleHeader(title: "Albums")
                        ForEach(matchingAlbums) { album in
                            NavigationLink(value: album) {
                                searchAlbumRow(album)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if !matchingSongs.isEmpty || !matchingAlbumTracks.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionRuleHeader(title: "Songs")
                        ForEach(matchingSongs) { song in
                            Button {
                                selectedSong = song
                            } label: {
                                HStack(spacing: 12) {
                                    CoverArtworkView(
                                        title: song.title,
                                        artist: song.artistName,
                                        artworkURL: song.artworkURL,
                                        seed: song.artworkSeed,
                                        size: 46,
                                        cornerRadius: 4
                                    )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(song.title)
                                            .font(.crateTileTitle)
                                            .foregroundStyle(Theme.ink)
                                        Text(song.albumTitle.isEmpty ? song.artistName : "from \(song.albumTitle)")
                                            .font(.caption)
                                            .foregroundStyle(Theme.inkSecondary)
                                    }
                                    Spacer()
                                    if song.isFavorite {
                                        Image(systemName: "heart.fill")
                                            .font(.caption)
                                            .foregroundStyle(Theme.accent)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                        }

                        ForEach(matchingAlbumTracks, id: \.track.id) { hit in
                            NavigationLink(value: hit.album) {
                                HStack(spacing: 12) {
                                    CoverArtworkView(
                                        title: hit.album.title,
                                        artist: hit.album.artistName,
                                        artworkURL: hit.album.artworkURL,
                                        seed: hit.album.artworkSeed,
                                        size: 46,
                                        cornerRadius: 4
                                    )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(hit.track.title)
                                            .font(.crateTileTitle)
                                            .foregroundStyle(Theme.ink)
                                        Text("from \(hit.album.title)")
                                            .font(.caption)
                                            .foregroundStyle(Theme.inkSecondary)
                                    }
                                    Spacer()
                                    if hit.track.isFavorite {
                                        Image(systemName: "heart.fill")
                                            .font(.caption)
                                            .foregroundStyle(Theme.accent)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if !matchingArtists.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionRuleHeader(title: "Artists")
                        ForEach(matchingArtists, id: \.self) { name in
                            let saved = artists.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
                            Button {
                                selectedArtistName = name
                            } label: {
                                HStack(spacing: 12) {
                                    ArtistPortraitView(name: name, imageURL: saved?.imageURL, seed: saved?.artworkSeed ?? name, size: 46)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(name)
                                            .font(.crateTileTitle)
                                            .foregroundStyle(Theme.ink)
                                        Text("Artist")
                                            .font(.caption)
                                            .foregroundStyle(Theme.inkSecondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(Theme.inkTertiary)
                                }
                                .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            browseByTagSection
                .padding(.top, 8)
        }
    }

    private func searchAlbumRow(_ album: Album) -> some View {
        HStack(spacing: 12) {
            CoverArtworkView(
                title: album.title,
                artist: album.artistName,
                artworkURL: album.artworkURL,
                seed: album.artworkSeed,
                size: 50,
                cornerRadius: 5
            )
            VStack(alignment: .leading, spacing: 2) {
                Text(album.title)
                    .font(.crateTileTitle)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(album.artistName)
                    .font(.caption)
                    .foregroundStyle(Theme.inkSecondary)
                    .lineLimit(1)
            }
            Spacer()
            CompactStarsView(rating: album.rating, tint: Theme.accent, size: 11)
        }
        .padding(.vertical, 4)
    }

    private var browseByTagSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionRuleHeader(title: "Browse by Tag")

            if allTags.isEmpty {
                Text("Tags you add to albums, artists, or songs will show up here.")
                    .font(.caption)
                    .foregroundStyle(Theme.inkTertiary)
            } else {
                FlowLayout(horizontalSpacing: 10, verticalSpacing: 10) {
                    ForEach(allTags, id: \.self) { tag in
                        TapeTag(text: tag, isSelected: activeTag == tag) {
                            withAnimation {
                                activeTag = (activeTag == tag) ? nil : tag
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - On Spotify (Live Web API when connected, demo catalog otherwise)

    private var spotifySearchBody: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: spotify.isLiveConnected ? "checkmark.circle.fill" : "sparkles")
                    .font(.caption)
                    .foregroundStyle(spotify.isLiveConnected ? .green : Theme.accent)
                Text(spotify.isLiveConnected
                    ? "Live Spotify catalog"
                    : "Demo catalog · connect Spotify in Profile for live search")
                    .font(.caption)
                    .foregroundStyle(Theme.inkSecondary)

                Spacer()

                if spotify.isLiveConnected {
                    PasteButton(payloadType: String.self) { strings in
                        guard let raw = strings.first else { return }
                        Task {
                            if let draft = await spotify.importFromSpotifyLink(raw, source: "Copied from Spotify") {
                                addDraft = draft
                            }
                        }
                    }
                    .buttonBorderShape(.capsule)
                    .tint(Theme.accent)
                }
            }

            if !spotify.isLiveConnected {
                VStack(spacing: 8) {
                    Image(systemName: "waveform")
                        .font(.title2)
                        .foregroundStyle(Theme.inkTertiary)
                    Text("Connect Spotify in Profile")
                        .font(.crateHeadline)
                        .foregroundStyle(Theme.ink)
                    Text("Sign in with your Spotify account in the Profile tab to search Spotify and add albums in one tap.")
                        .font(.caption)
                        .foregroundStyle(Theme.inkSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
            } else if isSearchingSpotify {
                HStack {
                    Spacer()
                    ProgressView("Searching Spotify…")
                        .font(.caption)
                        .foregroundStyle(Theme.inkSecondary)
                        .padding(.vertical, 32)
                    Spacer()
                }
            } else if cleanQuery.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.title2)
                        .foregroundStyle(Theme.inkTertiary)
                    Text("Type an album, artist, or song name")
                        .font(.crateHeadline)
                        .foregroundStyle(Theme.ink)
                    Text("Or copy a link from Spotify and tap Paste above.")
                        .font(.caption)
                        .foregroundStyle(Theme.inkSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
            } else if spotifyResults.isEmpty {
                Text("No Spotify results for “\(query)”.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSecondary)
                    .padding(.vertical, 24)
            } else {
                ForEach(spotifyResults) { item in
                    HStack(spacing: 12) {
                        if item.kind == .artist {
                            ArtistPortraitView(name: item.title, imageURL: item.artworkURL, seed: item.artworkSeed, size: 48)
                        } else {
                            CoverArtworkView(
                                title: item.title,
                                artist: item.artistName,
                                artworkURL: item.artworkURL,
                                seed: item.artworkSeed,
                                size: 48,
                                cornerRadius: 5
                            )
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title)
                                .font(.crateTileTitle)
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                            Text(item.kind == .artist ? "Artist" : "\(item.artistName) · \(item.kind.rawValue)")
                                .font(.caption)
                                .foregroundStyle(Theme.inkSecondary)
                                .lineLimit(1)
                        }

                        Spacer()

                        Button {
                            CrateHaptics.light()
                            Task {
                                loadingItemID = item.id
                                defer { loadingItemID = nil }
                                addDraft = await spotify.prepareDraft(for: item, source: "Found on Spotify")
                            }
                        } label: {
                            Group {
                                if loadingItemID == item.id {
                                    ProgressView()
                                        .tint(.white)
                                        .scaleEffect(0.7)
                                        .frame(width: 40, height: 14)
                                } else {
                                    Label("Add", systemImage: "plus")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.white)
                                }
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Theme.accent))
                        }
                        .buttonStyle(.plain)
                        .disabled(loadingItemID != nil)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }
}
