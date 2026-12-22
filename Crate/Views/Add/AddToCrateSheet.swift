import SwiftData
import SwiftUI

/// Bottom sheet used when adding from Now Playing, Search on Spotify,
/// manual entry, or (in Milestone 2) the iOS Share Extension.
/// Everything except the item title/artist is optional so a quick save takes one tap.
struct AddToCrateSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(SpotifyController.self) private var spotify

    @Query(sort: \Shelf.sortOrder) private var shelves: [Shelf]
    @Query private var existingAlbums: [Album]
    @Query private var existingArtists: [ArtistEntry]
    @Query private var existingSongs: [SongEntry]

    let draft: AddItemDraft

    @State private var selectedKind: CrateItemKind
    @State private var albumTitle: String
    @State private var artistName: String
    @State private var songTitle: String
    @State private var releaseYearText: String
    @State private var rating: Int = 0
    @State private var notes: String = ""
    @State private var selectedTags: [String] = []
    @State private var selectedShelfIDs: Set<UUID> = []
    @State private var discoveredAt: Date = .now

    @State private var isAddingTag = false
    @State private var newTagText = ""
    @State private var isAddingShelf = false
    @State private var newShelfName = ""

    private var isManualEntry: Bool {
        draft.spotifyID == nil && draft.albumTitle.isEmpty && draft.artistName.isEmpty && draft.songTitle.isEmpty
    }

    private var suggestedTags: [String] {
        let existing = LibraryRepository.allTags(albums: existingAlbums, artists: existingArtists, songs: existingSongs)
        let defaults = ["late night", "road trip", "Sunday morning", "winter", "walking"]
        let merged = LibraryRepository.normalizedTags(selectedTags + existing + defaults)
        return Array(merged.prefix(8))
    }

    private var primaryTitle: String {
        switch selectedKind {
        case .album:
            return albumTitle.isEmpty ? songTitle : albumTitle
        case .artist:
            return artistName
        case .song:
            return songTitle.isEmpty ? albumTitle : songTitle
        }
    }

    private var canSave: Bool {
        switch selectedKind {
        case .album:
            return !primaryTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && !artistName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .artist:
            return !artistName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .song:
            return !primaryTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && !artistName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    private var isAlreadySaved: Bool {
        switch selectedKind {
        case .album:
            let albumSpotifyID = draft.spotifyAlbumID ?? draft.spotifyID
            return existingAlbums.contains { existing in
                if let sid = albumSpotifyID, let esid = existing.spotifyID, !sid.isEmpty, sid == esid {
                    return true
                }
                return existing.title.caseInsensitiveCompare(primaryTitle) == .orderedSame
                    && existing.artistName.caseInsensitiveCompare(artistName) == .orderedSame
            }
        case .artist:
            return existingArtists.contains { existing in
                if let sid = draft.spotifyArtistID, let esid = existing.spotifyID, !sid.isEmpty, sid == esid {
                    return true
                }
                return existing.name.caseInsensitiveCompare(artistName) == .orderedSame
            }
        case .song:
            return existingSongs.contains { existing in
                if let sid = draft.spotifyID, let esid = existing.spotifyID, !sid.isEmpty, sid == esid {
                    return true
                }
                return existing.title.caseInsensitiveCompare(primaryTitle) == .orderedSame
                    && existing.artistName.caseInsensitiveCompare(artistName) == .orderedSame
            }
        }
    }

    init(draft: AddItemDraft) {
        self.draft = draft
        _selectedKind = State(initialValue: draft.initialKind)
        _albumTitle = State(initialValue: draft.albumTitle)
        _artistName = State(initialValue: draft.artistName)
        _songTitle = State(initialValue: draft.songTitle)
        _releaseYearText = State(initialValue: draft.releaseYear > 0 ? String(draft.releaseYear) : "")
    }

    var body: some View {
        VStack(spacing: 0) {
            // Sheet Header
            HStack {
                Text("Add to Crate")
                    .font(.crateTitle)
                    .foregroundStyle(Theme.ink)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.inkSecondary)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Theme.paperSunken))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, 20)
            .padding(.bottom, 14)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if isManualEntry {
                        manualFieldsCard
                    } else {
                        previewCard
                    }

                    if isAlreadySaved {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundStyle(Theme.accent)
                            Text("Already in your Crate — saving will add another copy.")
                                .font(.caption)
                                .foregroundStyle(Theme.inkSecondary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Theme.tape.opacity(0.45))
                        )
                    }

                        // Segmented control: Album | Artist | Song
                        Picker("Type", selection: $selectedKind) {
                            ForEach(CrateItemKind.allCases) { kind in
                                Text(kind.rawValue).tag(kind)
                            }
                        }
                        .pickerStyle(.segmented)

                        // Whole-star rating
                        VStack(alignment: .leading, spacing: 8) {
                            fieldLabel("RATING")
                            InteractiveStarsView(rating: $rating, starSize: 24)
                        }

                        // Optional liner notes
                        VStack(alignment: .leading, spacing: 8) {
                            fieldLabel("NOTES")
                            ZStack(alignment: .topLeading) {
                                if notes.isEmpty {
                                    Text("Why I love it… (optional)")
                                        .font(.crateNote)
                                        .foregroundStyle(Theme.inkTertiary)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 12)
                                }
                                TextEditor(text: $notes)
                                    .font(.crateNote)
                                    .foregroundStyle(Theme.ink)
                                    .scrollContentBackground(.hidden)
                                    .frame(minHeight: 78)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                            }
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Theme.paperRaised)
                                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.rule, lineWidth: 0.9))
                            )
                        }

                        // Masking-tape tags
                        VStack(alignment: .leading, spacing: 10) {
                            fieldLabel("TAGS")
                            FlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                                ForEach(suggestedTags, id: \.self) { tag in
                                    let isSelected = selectedTags.contains(tag)
                                    TapeTag(text: tag, isSelected: isSelected) {
                                        if isSelected {
                                            selectedTags.removeAll { $0 == tag }
                                        } else {
                                            selectedTags.append(tag)
                                        }
                                    }
                                }

                                if isAddingTag {
                                    HStack(spacing: 6) {
                                        TextField("tag", text: $newTagText)
                                            .font(.caption)
                                            .textInputAutocapitalization(.never)
                                            .frame(width: 84)
                                            .onSubmit { addCustomTag() }
                                        Button("Add") { addCustomTag() }
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(Theme.accent)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Capsule().fill(Theme.paperRaised).overlay(Capsule().stroke(Theme.rule, lineWidth: 0.8)))
                                } else {
                                    Button {
                                        isAddingTag = true
                                    } label: {
                                        Label("new tag", systemImage: "plus")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(Theme.inkSecondary)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5.5)
                                            .background(Capsule().stroke(Theme.rule, lineWidth: 0.9))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        // Shelves checklist (for Albums)
                        if selectedKind == .album {
                            VStack(alignment: .leading, spacing: 6) {
                                fieldLabel("SHELVES")
                                VStack(spacing: 0) {
                                    ForEach(shelves) { shelf in
                                        let isChecked = selectedShelfIDs.contains(shelf.id)
                                        Button {
                                            CrateHaptics.selection()
                                            if isChecked {
                                                selectedShelfIDs.remove(shelf.id)
                                            } else {
                                                selectedShelfIDs.insert(shelf.id)
                                            }
                                        } label: {
                                            HStack(spacing: 12) {
                                                Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                                                    .font(.title3)
                                                    .foregroundStyle(isChecked ? Theme.accent : Theme.inkTertiary)
                                                Text(shelf.name)
                                                    .font(.subheadline)
                                                    .foregroundStyle(Theme.ink)
                                                Spacer()
                                            }
                                            .padding(.vertical, 10)
                                        }
                                        .buttonStyle(.plain)
                                        Divider().overlay(Theme.rule)
                                    }

                                    if isAddingShelf {
                                        HStack {
                                            TextField("Shelf name", text: $newShelfName)
                                                .font(.subheadline)
                                                .onSubmit { createQuickShelf() }
                                            Button("Create") { createQuickShelf() }
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(Theme.accent)
                                        }
                                        .padding(.vertical, 10)
                                    } else {
                                        Button {
                                            isAddingShelf = true
                                        } label: {
                                            HStack(spacing: 12) {
                                                Image(systemName: "plus")
                                                    .font(.subheadline.weight(.semibold))
                                                    .foregroundStyle(Theme.accent)
                                                    .frame(width: 22)
                                                Text("New shelf")
                                                    .font(.subheadline)
                                                    .foregroundStyle(Theme.ink)
                                                Spacer()
                                            }
                                            .padding(.vertical, 10)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }

                        // Discovered date row
                        HStack {
                            Image(systemName: "calendar")
                                .foregroundStyle(Theme.inkSecondary)
                            DatePicker("Discovered", selection: $discoveredAt, displayedComponents: .date)
                                .font(.subheadline)
                                .foregroundStyle(Theme.ink)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Theme.paperRaised)
                                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.rule, lineWidth: 0.8))
                        )
                    }
                    .padding(.horizontal, Theme.screenPadding)
                    .padding(.bottom, 20)
                }

                // Pinned Save CTA
                VStack(spacing: 0) {
                    Divider().overlay(Theme.rule)
                    Button {
                        saveItem()
                    } label: {
                        Text("Save to Crate")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(canSave ? Theme.accent : Theme.accent.opacity(0.4))
                            )
                    }
                    .disabled(!canSave)
                    .padding(.horizontal, Theme.screenPadding)
                    .padding(.vertical, 12)
                }
            .background(Theme.paper)
        }
        .background { PaperBackground() }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private var previewCard: some View {
        HStack(spacing: 12) {
            if selectedKind == .artist {
                ArtistPortraitView(name: artistName, imageURL: draft.artistImageURL, seed: draft.artworkSeed, size: 54)
            } else {
                CoverArtworkView(
                    title: primaryTitle,
                    artist: artistName,
                    artworkURL: draft.artworkURL,
                    seed: draft.artworkSeed,
                    size: 54,
                    cornerRadius: 6
                )
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(primaryTitle.isEmpty ? artistName : primaryTitle)
                    .font(.crateTileTitle)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)

                if selectedKind != .artist {
                    Text(artistName)
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSecondary)
                        .lineLimit(1)
                }

                HStack(spacing: 5) {
                    Image(systemName: "waveform")
                        .font(.caption2)
                    Text(draft.sourceLabel)
                        .font(.caption)
                }
                .foregroundStyle(Theme.inkTertiary)
            }

            Spacer()
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.paperRaised)
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.rule, lineWidth: 0.8))
        )
    }

    private var manualFieldsCard: some View {
        VStack(spacing: 10) {
            if selectedKind == .album {
                styledTextField("Album title", text: $albumTitle)
                styledTextField("Artist", text: $artistName)
                styledTextField("Release year (optional)", text: $releaseYearText)
                    .keyboardType(.numberPad)
            } else if selectedKind == .artist {
                styledTextField("Artist name", text: $artistName)
            } else {
                styledTextField("Song title", text: $songTitle)
                styledTextField("Artist", text: $artistName)
                styledTextField("Album (optional)", text: $albumTitle)
            }
        }
    }

    private func styledTextField(_ placeholder: String, text: Binding<String>) -> some View {
        TextField(placeholder, text: text)
            .font(.body)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Theme.paperRaised)
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.rule, lineWidth: 0.8))
            )
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .tracking(1.4)
            .foregroundStyle(Theme.inkSecondary)
    }

    private func addCustomTag() {
        let clean = newTagText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !clean.isEmpty, !selectedTags.contains(clean) {
            selectedTags.append(clean)
        }
        newTagText = ""
        isAddingTag = false
    }

    private func createQuickShelf() {
        let clean = newShelfName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let shelf = LibraryRepository.createShelf(name: clean, in: modelContext)
        selectedShelfIDs.insert(shelf.id)
        newShelfName = ""
        isAddingShelf = false
        CrateHaptics.light()
    }

    private func saveItem() {
        let year = Int(releaseYearText) ?? draft.releaseYear

        switch selectedKind {
        case .album:
            let chosenShelves = shelves.filter { selectedShelfIDs.contains($0.id) }
            let resolvedSpotifyID = draft.spotifyAlbumID ?? draft.spotifyID
            let resolvedSpotifyURI = draft.spotifyAlbumID.map { "spotify:album:\($0)" } ?? draft.spotifyURI
            let saved = LibraryRepository.addAlbum(
                title: primaryTitle,
                artistName: artistName,
                releaseYear: year,
                artworkURL: draft.artworkURL,
                artworkSeed: draft.artworkSeed,
                spotifyID: resolvedSpotifyID,
                spotifyURI: resolvedSpotifyURI,
                rating: rating,
                notes: notes,
                tags: selectedTags,
                discoveredAt: discoveredAt,
                shelves: chosenShelves,
                tracks: draft.tracks,
                in: modelContext
            )
            spotify.showBanner("Saved “\(saved.title)” as Crate \(CrateFormat.catalog(saved.catalogNumber))")

        case .artist:
            let artistSpotifyID = draft.spotifyArtistID
            let artistURI = artistSpotifyID.map { "spotify:artist:\($0)" }
            let saved = LibraryRepository.addArtist(
                name: artistName,
                imageURL: draft.artistImageURL,
                artworkSeed: draft.artworkSeed,
                spotifyID: artistSpotifyID,
                spotifyURI: artistURI,
                rating: rating,
                notes: notes,
                tags: selectedTags,
                discoveredAt: discoveredAt,
                in: modelContext
            )
            if saved.imageURL == nil, let aid = artistSpotifyID {
                let context = modelContext
                let controller = spotify
                Task { @MainActor in
                    if let portraitURL = await controller.fetchArtistPortraitURL(artistID: aid) {
                        saved.imageURL = portraitURL
                        try? context.save()
                    }
                }
            }
            spotify.showBanner("Saved artist \(saved.name) to your Crate")

        case .song:
            let saved = LibraryRepository.addSong(
                title: primaryTitle,
                artistName: artistName,
                albumTitle: albumTitle,
                releaseYear: year,
                durationSeconds: draft.durationSeconds,
                artworkURL: draft.artworkURL,
                artworkSeed: draft.artworkSeed,
                spotifyID: draft.spotifyID,
                spotifyURI: draft.spotifyURI,
                rating: rating,
                notes: notes,
                tags: selectedTags,
                discoveredAt: discoveredAt,
                in: modelContext
            )
            spotify.showBanner("Saved “\(saved.title)” to your Crate")
        }

        CrateHaptics.success()
        dismiss()
    }
}
