import SwiftData
import SwiftUI

/// Lightweight song card presented as a bottom sheet for standalone saved songs.
struct SongCardSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(SpotifyController.self) private var spotify

    @Bindable var song: SongEntry

    @State private var isEditing = false
    @State private var editNotes = ""
    @State private var editTags: [String] = []
    @State private var newTagText = ""

    var body: some View {
        ZStack {
            PaperBackground(ambientColor: ArtworkPalette.glow(for: song.artworkSeed))

            ScrollView {
                VStack(spacing: 16) {
                    Text("SONG · ADDED \(CrateFormat.shortDate(song.addedAt).uppercased())")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(1.6)
                        .foregroundStyle(Theme.inkSecondary)
                        .padding(.top, 18)

                    CoverArtworkView(
                        title: song.title,
                        artist: song.artistName,
                        artworkURL: song.artworkURL,
                        seed: song.artworkSeed,
                        size: 132,
                        cornerRadius: 6
                    )
                    .shadow(color: Color.black.opacity(0.16), radius: 10, x: 0, y: 5)

                    VStack(spacing: 4) {
                        Text(song.title)
                            .font(.crateTitle)
                            .foregroundStyle(Theme.ink)
                            .multilineTextAlignment(.center)

                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkSecondary)
                            .multilineTextAlignment(.center)
                    }

                    HStack(spacing: 16) {
                        InteractiveStarsView(
                            rating: Binding(
                                get: { song.rating },
                                set: {
                                    song.rating = $0
                                    song.updatedAt = .now
                                    try? modelContext.save()
                                }
                            ),
                            starSize: 18
                        )

                        Button {
                            CrateHaptics.light()
                            song.isFavorite.toggle()
                            song.updatedAt = .now
                            try? modelContext.save()
                        } label: {
                            Image(systemName: song.isFavorite ? "heart.fill" : "heart")
                                .font(.title3)
                                .foregroundStyle(song.isFavorite ? Theme.accent : Theme.inkTertiary)
                        }
                        .buttonStyle(.plain)
                    }

                    if !song.tags.isEmpty {
                        FlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                            ForEach(song.tags, id: \.self) { tag in
                                TapeTag(text: tag)
                            }
                        }
                    }

                    HStack(alignment: .center, spacing: 14) {
                        if !song.notes.isEmpty {
                            HStack(alignment: .top, spacing: 6) {
                                Text("❝")
                                    .font(.system(size: 24, weight: .bold, design: .serif))
                                    .foregroundStyle(Theme.accent)
                                    .offset(y: -4)
                                Text(song.notes)
                                    .font(.crateNote)
                                    .foregroundStyle(Theme.ink)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        } else {
                            Spacer()
                        }

                        DiscoveredStampView(date: song.discoveredAt, size: 54)
                    }

                    if isEditing {
                        songInlineEditor
                    }

                    HStack(spacing: 12) {
                        Button {
                            spotify.play(title: song.title, artist: song.artistName, spotifyURI: song.spotifyURI)
                        } label: {
                            Label("Play on Spotify", systemImage: "play.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(CratePrimaryButtonStyle())

                        Button {
                            if isEditing {
                                song.notes = editNotes.trimmingCharacters(in: .whitespacesAndNewlines)
                                song.tags = LibraryRepository.normalizedTags(editTags)
                                song.updatedAt = .now
                                try? modelContext.save()
                                CrateHaptics.success()
                                isEditing = false
                            } else {
                                editNotes = song.notes
                                editTags = song.tags
                                isEditing = true
                            }
                        } label: {
                            Text(isEditing ? "Save" : "Edit")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(CrateOutlineButtonStyle())
                    }
                    .padding(.top, 4)

                    Button(role: .destructive) {
                        modelContext.delete(song)
                        try? modelContext.save()
                        dismiss()
                    } label: {
                        Text("Remove song from Crate")
                            .font(.caption)
                            .foregroundStyle(Theme.inkTertiary)
                    }
                    .padding(.top, 4)
                }
                .padding(.horizontal, Theme.screenPadding)
                .padding(.bottom, 26)
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var subtitle: String {
        var parts = [song.artistName]
        if !song.albumTitle.isEmpty { parts.append(song.albumTitle) }
        if song.durationSeconds > 0 { parts.append(CrateFormat.duration(song.durationSeconds)) }
        return parts.joined(separator: " · ")
    }

    private var songInlineEditor: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionRuleHeader(title: "Edit Note & Tags")
            TextField("Why I love this song…", text: $editNotes, axis: .vertical)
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
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.paperRaised))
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
}
