import SwiftData
import SwiftUI

struct ArtistSheetTarget: Identifiable {
    let name: String
    var id: String { name.lowercased() }
}

/// Lightweight artist card presented as a bottom sheet.
struct ArtistCardSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(SpotifyController.self) private var spotify

    @Query private var albums: [Album]
    @Query private var savedArtists: [ArtistEntry]
    @Query private var savedSongs: [SongEntry]

    let artistName: String

    @State private var isEditing = false
    @State private var editNotes = ""
    @State private var editRating = 0
    @State private var editTags: [String] = []
    @State private var newTagText = ""

    private var artistEntry: ArtistEntry? {
        savedArtists.first { $0.name.caseInsensitiveCompare(artistName) == .orderedSame }
    }

    private var matchingAlbums: [Album] {
        albums
            .filter { $0.artistName.caseInsensitiveCompare(artistName) == .orderedSame }
            .sorted { $0.addedAt > $1.addedAt }
    }

    private var favoriteTracks: [(title: String, duration: Int)] {
        let albumFavs = matchingAlbums.flatMap { $0.sortedTracks.filter(\.isFavorite) }
            .map { ($0.title, $0.durationSeconds) }
        let songFavs = savedSongs
            .filter { $0.artistName.caseInsensitiveCompare(artistName) == .orderedSame && $0.isFavorite }
            .map { ($0.title, $0.durationSeconds) }
        return albumFavs + songFavs
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Text(headerCaption)
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(1.6)
                        .foregroundStyle(Theme.inkSecondary)
                        .padding(.top, 18)

                    ArtistPortraitView(
                        name: artistName,
                        imageURL: artistEntry?.imageURL,
                        seed: artistEntry?.artworkSeed ?? artistName,
                        size: 96
                    )

                    Text(artistName)
                        .font(.crateTitle)
                        .foregroundStyle(Theme.ink)

                    if let entry = artistEntry {
                        InteractiveStarsView(
                            rating: Binding(
                                get: { entry.rating },
                                set: {
                                    entry.rating = $0
                                    entry.updatedAt = .now
                                    try? modelContext.save()
                                }
                            ),
                            starSize: 18,
                            filledColor: Theme.ink,
                            emptyColor: Theme.inkTertiary.opacity(0.5)
                        )

                        if !entry.tags.isEmpty {
                            FlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                                ForEach(entry.tags, id: \.self) { tag in
                                    TapeTag(text: tag)
                                }
                            }
                        }

                        if !entry.notes.isEmpty {
                            HStack(alignment: .top, spacing: 6) {
                                Text("❝")
                                    .font(.system(size: 24, weight: .bold, design: .serif))
                                    .foregroundStyle(Theme.accent)
                                    .offset(y: -4)
                                Text(entry.notes)
                                    .font(.crateNote)
                                    .foregroundStyle(Theme.ink)
                                    .multilineTextAlignment(.leading)
                            }
                            .padding(.horizontal, 8)
                        }
                    } else {
                        Button {
                            CrateHaptics.success()
                            LibraryRepository.addArtist(
                                name: artistName,
                                rating: 0,
                                notes: "",
                                tags: [],
                                discoveredAt: .now,
                                in: modelContext
                            )
                        } label: {
                            Label("Save Artist to Crate", systemImage: "plus")
                        }
                        .buttonStyle(CrateOutlineButtonStyle())
                    }

                    if !matchingAlbums.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionRuleHeader(title: "In Your Crate")

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(matchingAlbums) { album in
                                        NavigationLink(value: album) {
                                            VStack(alignment: .leading, spacing: 4) {
                                                CoverArtworkView(
                                                    title: album.title,
                                                    artist: album.artistName,
                                                    artworkURL: album.artworkURL,
                                                    seed: album.artworkSeed,
                                                    size: 92,
                                                    cornerRadius: 5
                                                )
                                                .shadow(color: Color.black.opacity(0.12), radius: 5, x: 0, y: 3)

                                                Text(album.title)
                                                    .font(.caption.weight(.medium))
                                                    .foregroundStyle(Theme.ink)
                                                    .lineLimit(1)
                                                    .frame(width: 92, alignment: .leading)
                                            }
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }

                    if !favoriteTracks.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionRuleHeader(title: "Favorite Songs")

                            ForEach(Array(favoriteTracks.prefix(5).enumerated()), id: \.offset) { idx, track in
                                HStack(spacing: 8) {
                                    Text(String(format: "%02d", idx + 1))
                                        .font(.crateMono)
                                        .foregroundStyle(Theme.inkTertiary)
                                    Text(track.title)
                                        .font(.subheadline)
                                        .foregroundStyle(Theme.ink)
                                        .lineLimit(1)
                                        .layoutPriority(1)
                                    DottedLeader()
                                    Image(systemName: "heart.fill")
                                        .font(.caption2)
                                        .foregroundStyle(Theme.accent)
                                    if track.duration > 0 {
                                        Text(CrateFormat.duration(track.duration))
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(Theme.inkSecondary)
                                            .layoutPriority(1)
                                    }
                                }
                            }
                        }
                    }

                    if isEditing, let entry = artistEntry {
                        artistInlineEditor(entry: entry)
                    }

                    HStack(spacing: 12) {
                        Button {
                            spotify.openInSpotify(label: artistName, spotifyURI: artistEntry?.spotifyURI)
                        } label: {
                            Label("Open in Spotify", systemImage: "music.note")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(CratePrimaryButtonStyle())

                        if let entry = artistEntry {
                            Button {
                                if isEditing {
                                    saveInlineEdit(entry)
                                } else {
                                    editNotes = entry.notes
                                    editRating = entry.rating
                                    editTags = entry.tags
                                    isEditing = true
                                }
                            } label: {
                                Text(isEditing ? "Save" : "Edit")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(CrateOutlineButtonStyle())
                        }
                    }
                    .padding(.top, 6)
                }
                .padding(.horizontal, Theme.screenPadding)
                .padding(.bottom, 26)
            }
            .background { PaperBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Album.self) { album in
                AlbumDetailView(album: album)
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var headerCaption: String {
        if let entry = artistEntry {
            return "ARTIST · ADDED \(CrateFormat.shortDate(entry.addedAt).uppercased())"
        }
        return "ARTIST IN YOUR CRATE"
    }

    private func artistInlineEditor(entry: ArtistEntry) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionRuleHeader(title: "Edit Artist Note")
            TextField("Why you love this artist…", text: $editNotes, axis: .vertical)
                .font(.crateNote)
                .lineLimit(3...5)
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Theme.paperRaised)
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.rule, lineWidth: 0.8))
                )

            HStack {
                TextField("Add tag", text: $newTagText)
                    .font(.caption)
                    .textInputAutocapitalization(.never)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Theme.paperRaised)
                    )
                Button("Add tag") {
                    let clean = newTagText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    if !clean.isEmpty, !editTags.contains(clean) {
                        editTags.append(clean)
                    }
                    newTagText = ""
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.accent)
            }

            if !editTags.isEmpty {
                FlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                    ForEach(editTags, id: \.self) { tag in
                        TapeTag(text: tag, removable: true) {
                            editTags.removeAll { $0 == tag }
                        }
                    }
                }
            }
        }
    }

    private func saveInlineEdit(_ entry: ArtistEntry) {
        entry.notes = editNotes.trimmingCharacters(in: .whitespacesAndNewlines)
        entry.tags = LibraryRepository.normalizedTags(editTags)
        entry.updatedAt = .now
        try? modelContext.save()
        CrateHaptics.success()
        isEditing = false
    }
}
