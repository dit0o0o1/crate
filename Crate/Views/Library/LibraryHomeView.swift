import SwiftData
import SwiftUI

struct LibraryHomeView: View {
    @Environment(SpotifyController.self) private var spotify
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase

    @Query(sort: \Album.addedAt, order: .reverse) private var albums: [Album]
    @Query(sort: \Shelf.sortOrder) private var shelves: [Shelf]
    @Query(sort: \ArtistEntry.addedAt, order: .reverse) private var artists: [ArtistEntry]
    @Query(sort: \SongEntry.addedAt, order: .reverse) private var songs: [SongEntry]

    @Binding var addDraft: AddItemDraft?
    @Binding var selectedTab: CrateTab

    @State private var selectedArtistName: String?
    @State private var selectedSong: SongEntry?
    @State private var isPreparingAdd = false

    private var todayString: String {
        Date.now.formatted(.dateTime.weekday(.wide).month(.wide).day())
    }

    private var uniqueArtistCount: Int {
        Set(albums.map { $0.artistName.lowercased() } + artists.map { $0.name.lowercased() }).count
    }

    private var isLibraryEmpty: Bool {
        albums.isEmpty && artists.isEmpty && songs.isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    headerSection

                    spotifyTopSection
                        .padding(.horizontal, Theme.screenPadding)

                    if isLibraryEmpty {
                        emptyCrateWelcomeCard
                            .padding(.horizontal, Theme.screenPadding)
                    } else {
                        if !albums.isEmpty {
                            recentlyAddedShelf
                        }

                        ForEach(shelves) { shelf in
                            if !shelf.orderedAlbums.isEmpty {
                                shelfRow(shelf)
                            }
                        }

                        if !artists.isEmpty || !songs.isEmpty {
                            artistsAndSongsStrip
                        }

                        if !albums.isEmpty {
                            allAlbumsFooterCard
                                .padding(.horizontal, Theme.screenPadding)
                        }
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .background { PaperBackground() }
            .refreshable {
                await spotify.refreshNowPlaying()
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Album.self) { album in
                AlbumDetailView(album: album)
            }
            .navigationDestination(for: Shelf.self) { shelf in
                ShelfDetailView(shelf: shelf)
            }
            .navigationDestination(for: LibraryRoute.self) { route in
                switch route {
                case .allAlbums:
                    AllAlbumsView()
                }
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
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active && spotify.isLiveConnected {
                    Task { await spotify.refreshNowPlaying() }
                }
            }
        }
    }

    // MARK: - Editorial Header

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Text(todayString)
                    .font(.system(size: 13, weight: .regular, design: .default))
                    .foregroundStyle(Theme.inkSecondary)

                HStack(spacing: 0) {
                    Rectangle()
                        .fill(Theme.accent.opacity(0.4))
                        .frame(width: 34, height: 1)
                    Circle()
                        .fill(Theme.accent.opacity(0.55))
                        .frame(width: 4, height: 4)
                }

                Spacer()

                Text("CRATE")
                    .font(.system(size: 12, weight: .semibold, design: .serif))
                    .tracking(2.2)
                    .foregroundStyle(Theme.ink)
            }

            HStack(alignment: .firstTextBaseline) {
                Text("Your Crate")
                    .font(.crateDisplay)
                    .foregroundStyle(Theme.ink)

                Spacer()

                Button {
                    CrateHaptics.light()
                    addDraft = .blank()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 34, height: 34)
                        .background(
                            Circle()
                                .fill(Theme.paperRaised)
                                .overlay(Circle().stroke(Theme.rule, lineWidth: 0.8))
                        )
                }
                .accessibilityLabel("Add to Crate")
            }
        }
        .padding(.horizontal, Theme.screenPadding)
    }

    // MARK: - Spotify Now Playing + Zero-Prompt Paste Link

    @ViewBuilder
    private var spotifyTopSection: some View {
        if spotify.isLiveConnected {
            VStack(alignment: .leading, spacing: 10) {
                if let nowPlaying = spotify.nowPlaying {
                    NowPlayingSpotifyCard(
                        item: nowPlaying,
                        statusLabel: spotify.nowPlayingIsLiveActive ? "Now playing on Spotify" : "Recently played on Spotify",
                        isBusy: isPreparingAdd || spotify.isLoadingNowPlaying,
                        onAdd: {
                            CrateHaptics.light()
                            Task {
                                isPreparingAdd = true
                                defer { isPreparingAdd = false }
                                let source = spotify.nowPlayingIsLiveActive ? "Now playing on Spotify" : "Recently played on Spotify"
                                addDraft = await spotify.prepareDraft(for: nowPlaying, source: source)
                            }
                        },
                        onRefresh: {
                            Task { await spotify.refreshNowPlaying() }
                        }
                    )
                } else {
                    HStack(spacing: 12) {
                        Image(systemName: "waveform")
                            .foregroundStyle(Theme.inkTertiary)
                        Text("Play something on Spotify to quick-add it here")
                            .font(.caption)
                            .foregroundStyle(Theme.inkSecondary)
                        Spacer()
                        Button("Refresh") {
                            Task { await spotify.refreshNowPlaying() }
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                            .fill(Theme.paperRaised)
                            .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).stroke(Theme.rule, lineWidth: 0.8))
                    )
                }

                HStack(spacing: 10) {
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

                    Text("In Spotify: Share → Copy Link, then tap Paste")
                        .font(.caption2)
                        .foregroundStyle(Theme.inkTertiary)
                        .lineLimit(1)
                }
            }
        } else {
            HStack(spacing: 12) {
                Image(systemName: "waveform")
                    .font(.headline)
                    .foregroundStyle(Theme.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Connect Spotify")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                    Text("Add what you're listening to or paste links in one tap.")
                        .font(.caption)
                        .foregroundStyle(Theme.inkSecondary)
                }
                Spacer()
                Button("Set up") {
                    selectedTab = .profile
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule(style: .continuous).fill(Theme.accent))
                .buttonStyle(.plain)
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .fill(Theme.paperRaised)
                    .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).stroke(Theme.rule, lineWidth: 0.8))
            )
        }
    }

    // MARK: - Clean Empty State (replaces filler sample content)

    private var emptyCrateWelcomeCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionRuleHeader(title: "Start Your Collection")

            Text("Only the records you truly love.")
                .font(.crateTitle2)
                .foregroundStyle(Theme.ink)

            Text("Add an album from what's playing on Spotify, search the Spotify catalog, or paste a Spotify link—then give it a rating, tags, and a short note.")
                .font(.subheadline)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                Button {
                    selectedTab = .search
                } label: {
                    Label("Search Spotify", systemImage: "magnifyingglass")
                }
                .buttonStyle(CratePrimaryButtonStyle())

                Button {
                    addDraft = .blank()
                } label: {
                    Text("Add manually")
                }
                .buttonStyle(CrateOutlineButtonStyle())
            }
            .padding(.top, 2)
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .fill(Theme.paperRaised)
                .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).stroke(Theme.rule, lineWidth: 0.8))
        )
    }

    // MARK: - Recently Added Shelf

    private var recentlyAddedShelf: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Recently Added")
                    .font(.crateTitle2)
                    .foregroundStyle(Theme.ink)

                Spacer()

                NavigationLink(value: LibraryRoute.allAlbums) {
                    HStack(spacing: 4) {
                        Text("See all")
                        Image(systemName: "arrow.right")
                            .font(.caption2)
                    }
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSecondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, Theme.screenPadding)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(albums.prefix(10)) { album in
                        NavigationLink(value: album) {
                            AlbumShelfTile(album: album)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, Theme.screenPadding)
            }
        }
    }

    // MARK: - User-Curated Shelf Row

    private func shelfRow(_ shelf: Shelf) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                Text(shelf.name)
                    .font(.crateTitle2)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)

                if !shelf.moodTag.isEmpty {
                    Text("[ \(shelf.moodTag.uppercased()) ]")
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .tracking(0.6)
                        .foregroundStyle(Theme.accent)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2.5)
                        .background(
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(Theme.tape.opacity(0.6))
                        )
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                NavigationLink(value: shelf) {
                    HStack(spacing: 4) {
                        Text("See all")
                        Image(systemName: "arrow.right")
                            .font(.caption2)
                    }
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSecondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, Theme.screenPadding)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(shelf.orderedAlbums) { album in
                        NavigationLink(value: album) {
                            AlbumShelfTile(album: album)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, Theme.screenPadding)
            }
        }
    }

    // MARK: - Saved Artists & Standalone Songs strip

    private var artistsAndSongsStrip: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionRuleHeader(title: "Saved Artists & Songs")
                .padding(.horizontal, Theme.screenPadding)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(artists) { artist in
                        Button {
                            CrateHaptics.light()
                            selectedArtistName = artist.name
                        } label: {
                            HStack(spacing: 10) {
                                ArtistPortraitView(name: artist.name, imageURL: artist.imageURL, seed: artist.artworkSeed, size: 42)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(artist.name)
                                        .font(.crateTileTitle)
                                        .foregroundStyle(Theme.ink)
                                        .lineLimit(1)
                                    Text("Artist")
                                        .font(.caption2)
                                        .foregroundStyle(Theme.inkSecondary)
                                }
                            }
                            .padding(.vertical, 8)
                            .padding(.horizontal, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Theme.paperRaised)
                                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.rule, lineWidth: 0.7))
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    ForEach(songs) { song in
                        Button {
                            CrateHaptics.light()
                            selectedSong = song
                        } label: {
                            HStack(spacing: 10) {
                                CoverArtworkView(
                                    title: song.title,
                                    artist: song.artistName,
                                    artworkURL: song.artworkURL,
                                    seed: song.artworkSeed,
                                    size: 42,
                                    cornerRadius: 5
                                )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(song.title)
                                        .font(.crateTileTitle)
                                        .foregroundStyle(Theme.ink)
                                        .lineLimit(1)
                                    Text(song.artistName)
                                        .font(.caption2)
                                        .foregroundStyle(Theme.inkSecondary)
                                        .lineLimit(1)
                                }
                            }
                            .padding(.vertical, 8)
                            .padding(.horizontal, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Theme.paperRaised)
                                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.rule, lineWidth: 0.7))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, Theme.screenPadding)
            }
        }
    }

    // MARK: - Full "All Albums" Collection Card

    private var allAlbumsFooterCard: some View {
        NavigationLink(value: LibraryRoute.allAlbums) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("YOUR COLLECTION")
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(1.5)
                        .foregroundStyle(Theme.inkSecondary)
                    Text("Browse All Albums")
                        .font(.crateHeadline)
                        .foregroundStyle(Theme.ink)
                    Text("\(albums.count) \(albums.count == 1 ? "album" : "albums") · \(uniqueArtistCount) \(uniqueArtistCount == 1 ? "artist" : "artists")")
                        .font(.caption)
                        .foregroundStyle(Theme.inkSecondary)
                }

                Spacer()

                Image(systemName: "square.grid.2x2")
                    .font(.title3)
                    .foregroundStyle(Theme.accent)
                    .padding(10)
                    .background(
                        Circle()
                            .fill(Theme.accent.opacity(0.12))
                    )
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .fill(Theme.paperRaised)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                            .stroke(Theme.rule, lineWidth: 0.8)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

enum LibraryRoute: Hashable {
    case allAlbums
}

// MARK: - Now Playing on Spotify Pill Card

private struct NowPlayingSpotifyCard: View {
    let item: SpotifyCatalogItem
    let statusLabel: String
    let isBusy: Bool
    let onAdd: () -> Void
    let onRefresh: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onRefresh) {
                HStack(spacing: 12) {
                    CoverArtworkView(
                        title: item.title,
                        artist: item.artistName,
                        artworkURL: item.artworkURL,
                        seed: item.artworkSeed,
                        size: 44,
                        cornerRadius: 6
                    )

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Image(systemName: "waveform")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Theme.accent)
                            Text(statusLabel)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Theme.accent)
                                .lineLimit(1)
                        }

                        Text("\(item.title) · \(item.artistName)")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer(minLength: 6)

            Button(action: onAdd) {
                Group {
                    if isBusy {
                        ProgressView()
                            .tint(.white)
                            .scaleEffect(0.75)
                            .frame(width: 42, height: 15)
                    } else {
                        Label("Add", systemImage: "plus")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule(style: .continuous).fill(Theme.accent))
            }
            .buttonStyle(.plain)
            .disabled(isBusy)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .fill(Theme.paperRaised)
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                        .stroke(Theme.rule, lineWidth: 0.8)
                )
                .shadow(color: Color.black.opacity(0.04), radius: 6, x: 0, y: 2)
        )
    }
}

// MARK: - Horizontal Album Shelf Tile

struct AlbumShelfTile: View {
    let album: Album
    var tileWidth: CGFloat = 132

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            CoverArtworkView(
                title: album.title,
                artist: album.artistName,
                artworkURL: album.artworkURL,
                seed: album.artworkSeed,
                size: tileWidth,
                cornerRadius: 5
            )
            .shadow(color: Color.black.opacity(0.14), radius: 7, x: 0, y: 4)

            VStack(alignment: .leading, spacing: 2) {
                Text(album.title)
                    .font(.crateTileTitle)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)

                Text(album.artistName)
                    .font(.caption)
                    .foregroundStyle(Theme.inkSecondary)
                    .lineLimit(1)

                if album.rating > 0 {
                    CompactStarsView(rating: album.rating, tint: Theme.ink, size: 9)
                        .padding(.top, 1)
                }
            }
        }
        .frame(width: tileWidth, alignment: .leading)
    }
}
