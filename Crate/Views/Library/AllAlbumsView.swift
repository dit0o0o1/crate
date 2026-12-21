import SwiftData
import SwiftUI

enum AlbumSortOption: String, CaseIterable, Identifiable {
    case dateAdded = "Date added"
    case dateDiscovered = "Date discovered"
    case rating = "Rating"
    case artist = "Artist"
    case releaseYear = "Release year"
    case title = "Title"

    var id: String { rawValue }

    var groupsByMonth: Bool {
        self == .dateAdded || self == .dateDiscovered
    }
}

enum LibraryDisplayMode: String {
    case grid
    case list
}

struct AllAlbumsView: View {
    @Query(sort: \Album.addedAt, order: .reverse) private var albums: [Album]

    @State private var sortOption: AlbumSortOption = .dateAdded
    @State private var selectedTag: String? = nil
    @State private var displayMode: LibraryDisplayMode = .grid

    private var allTags: [String] {
        var set = Set<String>()
        for album in albums {
            for tag in album.tags { set.insert(tag) }
        }
        return set.sorted()
    }

    private var filteredAlbums: [Album] {
        let base: [Album]
        if let selectedTag {
            base = albums.filter { $0.tags.contains(selectedTag) }
        } else {
            base = albums
        }

        switch sortOption {
        case .dateAdded:
            return base.sorted { $0.addedAt > $1.addedAt }
        case .dateDiscovered:
            return base.sorted { $0.discoveredAt > $1.discoveredAt }
        case .rating:
            return base.sorted { ($0.rating, $0.addedAt) > ($1.rating, $1.addedAt) }
        case .artist:
            return base.sorted { ($0.artistName.lowercased(), $0.releaseYear) < ($1.artistName.lowercased(), $1.releaseYear) }
        case .releaseYear:
            return base.sorted { ($0.releaseYear, $0.title) > ($1.releaseYear, $1.title) }
        case .title:
            return base.sorted { $0.title.lowercased() < $1.title.lowercased() }
        }
    }

    private var groupedByMonth: [(title: String, albums: [Album])] {
        var order: [String] = []
        var buckets: [String: [Album]] = [:]
        for album in filteredAlbums {
            let date = sortOption == .dateDiscovered ? album.discoveredAt : album.addedAt
            let key = CrateFormat.monthYear(date)
            if buckets[key] == nil { order.append(key) }
            buckets[key, default: []].append(album)
        }
        return order.map { ($0, buckets[$0] ?? []) }
    }

    private var uniqueArtistCount: Int {
        Set(filteredAlbums.map { $0.artistName.lowercased() }).count
    }

    private let columns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16),
    ]

    var body: some View {
        ZStack {
            PaperBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    controlsRow

                    if let selectedTag {
                        HStack(spacing: 8) {
                            Text("Filtered by")
                                .font(.caption)
                                .foregroundStyle(Theme.inkSecondary)
                            TapeTag(text: selectedTag, isSelected: true, removable: true) {
                                withAnimation { self.selectedTag = nil }
                            }
                            Spacer()
                        }
                    }

                    if filteredAlbums.isEmpty {
                        emptyState
                    } else if sortOption.groupsByMonth {
                        ForEach(groupedByMonth, id: \.title) { group in
                            VStack(alignment: .leading, spacing: 14) {
                                SectionRuleHeader(title: group.title)
                                albumCollectionContent(group.albums)
                            }
                            .padding(.top, 4)
                        }
                    } else {
                        albumCollectionContent(filteredAlbums)
                    }
                }
                .padding(.horizontal, Theme.screenPadding)
                .padding(.top, 6)
                .padding(.bottom, 32)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text("YOUR COLLECTION")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(1.6)
                    .foregroundStyle(Theme.inkSecondary)

                Rectangle()
                    .fill(Theme.tape)
                    .frame(width: 28, height: 10)
                    .rotationEffect(.degrees(-2))
            }

            Text("All Albums")
                .font(.crateDisplay)
                .foregroundStyle(Theme.ink)

            Text("\(filteredAlbums.count) \(filteredAlbums.count == 1 ? "album" : "albums") · \(uniqueArtistCount) \(uniqueArtistCount == 1 ? "artist" : "artists")")
                .font(.subheadline)
                .foregroundStyle(Theme.inkSecondary)
        }
    }

    private var controlsRow: some View {
        HStack(spacing: 10) {
            Menu {
                ForEach(AlbumSortOption.allCases) { option in
                    Button {
                        CrateHaptics.selection()
                        sortOption = option
                    } label: {
                        if sortOption == option {
                            Label(option.rawValue, systemImage: "checkmark")
                        } else {
                            Text(option.rawValue)
                        }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Text("Sort: \(sortOption.rawValue)")
                        .font(.caption.weight(.medium))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                }
                .foregroundStyle(Theme.accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    Capsule(style: .continuous)
                        .fill(Theme.paperRaised)
                        .overlay(Capsule(style: .continuous).stroke(Theme.rule, lineWidth: 0.8))
                )
            }

            Menu {
                Button("All tags") {
                    CrateHaptics.selection()
                    selectedTag = nil
                }
                Divider()
                ForEach(allTags, id: \.self) { tag in
                    Button {
                        CrateHaptics.selection()
                        selectedTag = tag
                    } label: {
                        if selectedTag == tag {
                            Label(tag, systemImage: "checkmark")
                        } else {
                            Text(tag)
                        }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "tag")
                        .font(.caption2)
                    Text(selectedTag ?? "Tags")
                        .font(.caption.weight(.medium))
                }
                .foregroundStyle(selectedTag == nil ? Theme.ink : Theme.accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    Capsule(style: .continuous)
                        .fill(Theme.paperRaised)
                        .overlay(Capsule(style: .continuous).stroke(Theme.rule, lineWidth: 0.8))
                )
            }

            Spacer()

            // Grid / List toggle
            HStack(spacing: 2) {
                displayModeButton(.grid, systemImage: "square.grid.2x2")
                displayModeButton(.list, systemImage: "list.bullet")
            }
            .padding(3)
            .background(
                Capsule(style: .continuous)
                    .fill(Theme.paperSunken)
            )
        }
    }

    private func displayModeButton(_ mode: LibraryDisplayMode, systemImage: String) -> some View {
        Button {
            CrateHaptics.selection()
            withAnimation(.easeInOut(duration: 0.18)) {
                displayMode = mode
            }
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(displayMode == mode ? Color.white : Theme.inkSecondary)
                .frame(width: 30, height: 26)
                .background(
                    Capsule(style: .continuous)
                        .fill(displayMode == mode ? Theme.accent : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func albumCollectionContent(_ items: [Album]) -> some View {
        switch displayMode {
        case .grid:
            LazyVGrid(columns: columns, spacing: 20) {
                ForEach(items) { album in
                    NavigationLink(value: album) {
                        AlbumGridCard(album: album)
                    }
                    .buttonStyle(.plain)
                }
            }
        case .list:
            LazyVStack(spacing: 0) {
                ForEach(items) { album in
                    NavigationLink(value: album) {
                        AlbumListRow(album: album)
                    }
                    .buttonStyle(.plain)

                    if album.id != items.last?.id {
                        Divider().overlay(Theme.rule)
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "opticaldisc")
                .font(.largeTitle)
                .foregroundStyle(Theme.inkTertiary)
            Text("No matching albums")
                .font(.crateHeadline)
                .foregroundStyle(Theme.ink)
            Text("Try clearing your tag filter or add a new record to your Crate.")
                .font(.subheadline)
                .foregroundStyle(Theme.inkSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }
}

private struct AlbumGridCard: View {
    let album: Album

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            CoverArtworkView(
                title: album.title,
                artist: album.artistName,
                artworkURL: album.artworkURL,
                seed: album.artworkSeed,
                cornerRadius: 6
            )
            .shadow(color: Color.black.opacity(0.12), radius: 8, x: 0, y: 4)

            VStack(alignment: .leading, spacing: 2) {
                Text(album.title)
                    .font(.crateTileTitle)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)

                Text(album.artistName)
                    .font(.caption)
                    .foregroundStyle(Theme.inkSecondary)
                    .lineLimit(1)

                HStack(alignment: .center) {
                    CompactStarsView(rating: album.rating, tint: Theme.ink, size: 9)
                    Spacer()
                    Text(CrateFormat.catalog(album.catalogNumber))
                        .font(.crateMono)
                        .foregroundStyle(Theme.inkTertiary)
                }
                .padding(.top, 2)
            }
        }
    }
}

private struct AlbumListRow: View {
    let album: Album

    var body: some View {
        HStack(spacing: 14) {
            CoverArtworkView(
                title: album.title,
                artist: album.artistName,
                artworkURL: album.artworkURL,
                seed: album.artworkSeed,
                size: 56,
                cornerRadius: 5
            )

            VStack(alignment: .leading, spacing: 3) {
                Text(album.title)
                    .font(.crateTileTitle)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)

                Text("\(album.artistName) · \(album.releaseYear > 0 ? String(album.releaseYear) : "Album")")
                    .font(.caption)
                    .foregroundStyle(Theme.inkSecondary)
                    .lineLimit(1)

                if !album.tags.isEmpty {
                    Text(album.tags.prefix(3).joined(separator: " · "))
                        .font(.caption2)
                        .foregroundStyle(Theme.inkTertiary)
                        .lineLimit(1)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                CompactStarsView(rating: album.rating, tint: Theme.accent, size: 10)
                Text(CrateFormat.catalog(album.catalogNumber))
                    .font(.crateMono)
                    .foregroundStyle(Theme.inkTertiary)
            }
        }
        .padding(.vertical, 10)
    }
}
