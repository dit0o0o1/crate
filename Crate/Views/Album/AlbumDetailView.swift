import SwiftData
import SwiftUI

struct AlbumDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(SpotifyController.self) private var spotify

    @Bindable var album: Album

    @State private var showShelfPicker = false
    @State private var showEditSheet = false
    @State private var showArtistSheet = false
    @State private var showAddTrackAlert = false
    @State private var showDeleteConfirm = false
    @State private var newTagText = ""
    @State private var isAddingTag = false
    @State private var newTrackTitle = ""
    @State private var newTrackMinutes = "3:30"

    var body: some View {
        ZStack {
            PaperBackground(ambientColor: ArtworkPalette.glow(for: album.artworkSeed))

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    // Sleeve + sliding vinyl disc
                    HStack {
                        Spacer()
                        VinylSleeveView(
                            albumTitle: album.title,
                            artistName: album.artistName,
                            artworkURL: album.artworkURL,
                            artworkSeed: album.artworkSeed,
                            size: 196
                        )
                        Spacer()
                    }
                    .padding(.top, 6)

                    // Catalog number + title + artist + metadata
                    VStack(alignment: .leading, spacing: 6) {
                        SectionRuleHeader(title: "CRATE \(CrateFormat.catalog(album.catalogNumber))")

                        Text(album.title)
                            .font(.crateDisplay)
                            .foregroundStyle(Theme.ink)
                            .padding(.top, 2)

                        Button {
                            CrateHaptics.light()
                            showArtistSheet = true
                        } label: {
                            HStack(spacing: 4) {
                                Text(album.artistName)
                                    .font(.title3)
                                    .foregroundStyle(Theme.ink)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Theme.inkTertiary)
                            }
                        }
                        .buttonStyle(.plain)

                        if !album.metadataLine.isEmpty {
                            Text(album.metadataLine)
                                .font(.subheadline)
                                .foregroundStyle(Theme.inkSecondary)
                        }
                    }

                    // Primary actions + sticky-note whole-star rating
                    HStack(alignment: .center, spacing: 10) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 10) {
                                Button {
                                    spotify.play(title: album.title, artist: album.artistName, spotifyURI: album.spotifyURI)
                                } label: {
                                    Label("Play on Spotify", systemImage: "play.fill")
                                }
                                .buttonStyle(CratePrimaryButtonStyle())

                                Button {
                                    CrateHaptics.light()
                                    showShelfPicker = true
                                } label: {
                                    Text(album.shelves.isEmpty ? "Add to shelf" : "Shelves (\(album.shelves.count))")
                                }
                                .buttonStyle(CrateOutlineButtonStyle())
                            }
                        }

                        Spacer(minLength: 4)
                    }

                    // Sticky-note whole-star rating + Discovered stamp row
                    HStack(alignment: .center, spacing: 16) {
                        StickyRatingNote(rating: Binding(
                            get: { album.rating },
                            set: {
                                album.rating = $0
                                album.updatedAt = .now
                                try? modelContext.save()
                            }
                        ))

                        Spacer()

                        HStack(spacing: 12) {
                            DiscoveredStampView(date: album.discoveredAt, size: 58)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Added")
                                    .font(.caption2)
                                    .foregroundStyle(Theme.inkTertiary)
                                Text(CrateFormat.shortDate(album.addedAt))
                                    .font(.caption)
                                    .foregroundStyle(Theme.inkSecondary)
                            }
                        }
                        .onTapGesture {
                            showEditSheet = true
                        }
                    }

                    // Liner notes ("Why I love it")
                    linerNotesSection

                    // Masking-tape tags
                    tagsSection

                    // Track list with dotted leaders & favorite hearts
                    tracksSection
                }
                .padding(.horizontal, Theme.screenPadding)
                .padding(.bottom, 36)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showEditSheet = true
                    } label: {
                        Label("Edit details", systemImage: "pencil")
                    }

                    Button {
                        showShelfPicker = true
                    } label: {
                        Label("Manage shelves", systemImage: "books.vertical")
                    }

                    Button {
                        showAddTrackAlert = true
                    } label: {
                        Label("Add track", systemImage: "music.note.list")
                    }

                    Divider()

                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Label("Remove from Crate", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(Theme.ink)
                }
            }
        }
        .sheet(isPresented: $showShelfPicker) {
            ShelfMembershipSheet(album: album)
        }
        .sheet(isPresented: $showEditSheet) {
            EditAlbumSheet(album: album)
        }
        .sheet(isPresented: $showArtistSheet) {
            ArtistCardSheet(artistName: album.artistName)
        }
        .alert("Add Track", isPresented: $showAddTrackAlert) {
            TextField("Track title", text: $newTrackTitle)
            TextField("Duration (e.g. 3:45)", text: $newTrackMinutes)
            Button("Cancel", role: .cancel) {
                newTrackTitle = ""
            }
            Button("Add") {
                addManualTrack()
            }
        } message: {
            Text("Add a track to \(album.title).")
        }
        .confirmationDialog("Remove “\(album.title)” from your Crate?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Remove album", role: .destructive) {
                modelContext.delete(album)
                try? modelContext.save()
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    // MARK: - Liner notes

    private var linerNotesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionRuleHeader(title: "Liner Notes", trailingText: album.notes.isEmpty ? "Add note" : "Edit") {
                showEditSheet = true
            }

            Text("Why I love it")
                .font(.crateHeadline)
                .foregroundStyle(Theme.ink)

            if album.notes.isEmpty {
                Button {
                    showEditSheet = true
                } label: {
                    Text("Write a few words about what this record means to you…")
                        .font(.crateNote)
                        .foregroundStyle(Theme.inkTertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
            } else {
                HStack(alignment: .top, spacing: 8) {
                    Text("❝")
                        .font(.system(size: 30, weight: .bold, design: .serif))
                        .foregroundStyle(Theme.accent)
                        .offset(y: -6)

                    Text(album.notes)
                        .font(.crateNote)
                        .foregroundStyle(Theme.ink)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .onTapGesture {
                    showEditSheet = true
                }
            }
        }
    }

    // MARK: - Masking-tape tags

    private var tagsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            FlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                ForEach(album.tags, id: \.self) { tag in
                    TapeTag(text: tag)
                }

                if isAddingTag {
                    HStack(spacing: 6) {
                        TextField("tag", text: $newTagText)
                            .font(.caption)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .frame(width: 90)
                            .onSubmit { commitNewTag() }
                        Button("Add") { commitNewTag() }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Theme.paperRaised)
                            .overlay(Capsule(style: .continuous).stroke(Theme.rule, lineWidth: 0.8))
                    )
                } else {
                    Button {
                        CrateHaptics.light()
                        isAddingTag = true
                    } label: {
                        Label("tag", systemImage: "plus")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.inkSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5.5)
                            .background(
                                Capsule(style: .continuous)
                                    .stroke(Theme.rule, style: StrokeStyle(lineWidth: 0.9, dash: [3, 2]))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Tracks

    private var tracksSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionRuleHeader(
                title: "Tracks",
                trailingText: album.tracks.isEmpty ? "+ Add" : "\(album.tracks.filter(\.isFavorite).count) favorite"
            ) {
                if album.tracks.isEmpty {
                    showAddTrackAlert = true
                }
            }

            if album.tracks.isEmpty {
                Text("No tracks listed yet. Tap “+ Add” to list standout tracks.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkTertiary)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 11) {
                    ForEach(album.sortedTracks) { track in
                        trackRow(track)
                    }
                }
            }
        }
    }

    private func trackRow(_ track: Track) -> some View {
        HStack(spacing: 10) {
            Text(String(format: "%02d", track.number))
                .font(.crateMono)
                .foregroundStyle(Theme.inkTertiary)
                .frame(width: 22, alignment: .leading)

            Button {
                spotify.play(title: track.title, artist: album.artistName, spotifyURI: track.spotifyURI)
            } label: {
                Text(track.title)
                    .font(.subheadline.weight(track.isFavorite ? .semibold : .regular))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
            }
            .buttonStyle(.plain)

            DottedLeader()

            if track.durationSeconds > 0 {
                Text(CrateFormat.duration(track.durationSeconds))
                    .font(.subheadline.monospacedDigit().weight(track.isFavorite ? .semibold : .regular))
                    .foregroundStyle(track.isFavorite ? Theme.ink : Theme.inkSecondary)
            }

            Button {
                CrateHaptics.light()
                withAnimation(.spring(response: 0.25, dampingFraction: 0.65)) {
                    track.isFavorite.toggle()
                    album.updatedAt = .now
                    try? modelContext.save()
                }
            } label: {
                Image(systemName: track.isFavorite ? "heart.fill" : "heart")
                    .font(.system(size: 13))
                    .foregroundStyle(track.isFavorite ? Theme.accent : Theme.inkTertiary.opacity(0.6))
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(track.isFavorite ? "Unfavorite \(track.title)" : "Favorite \(track.title)")
        }
    }

    private func commitNewTag() {
        let clean = newTagText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !clean.isEmpty, !album.tags.contains(clean) {
            album.tags.append(clean)
            album.updatedAt = .now
            try? modelContext.save()
            CrateHaptics.light()
        }
        newTagText = ""
        isAddingTag = false
    }

    private func addManualTrack() {
        let title = newTrackTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        let parts = newTrackMinutes.split(separator: ":").compactMap { Int($0) }
        let seconds = parts.count == 2 ? (parts[0] * 60 + parts[1]) : 0
        let nextNum = (album.tracks.map(\.number).max() ?? 0) + 1
        let track = Track(number: nextNum, title: title, durationSeconds: seconds)
        track.album = album
        album.tracks.append(track)
        album.updatedAt = .now
        try? modelContext.save()
        newTrackTitle = ""
    }
}

// MARK: - Manage Shelves Sheet

struct ShelfMembershipSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Shelf.sortOrder) private var shelves: [Shelf]

    let album: Album
    @State private var newShelfName = ""
    @State private var isCreatingShelf = false

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()

                List {
                    Section {
                        ForEach(shelves) { shelf in
                            let included = shelf.albums.contains(where: { $0.id == album.id })
                            Button {
                                CrateHaptics.selection()
                                LibraryRepository.toggleAlbum(album, on: shelf)
                                try? modelContext.save()
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(shelf.name)
                                            .font(.crateTileTitle)
                                            .foregroundStyle(Theme.ink)
                                        if !shelf.moodTag.isEmpty {
                                            Text(shelf.moodTag.uppercased())
                                                .font(.caption2)
                                                .foregroundStyle(Theme.inkSecondary)
                                        }
                                    }
                                    Spacer()
                                    Image(systemName: included ? "checkmark.circle.fill" : "circle")
                                        .font(.title3)
                                        .foregroundStyle(included ? Theme.accent : Theme.inkTertiary)
                                }
                            }
                            .listRowBackground(Theme.paperRaised)
                        }

                        if isCreatingShelf {
                            HStack {
                                TextField("Shelf name", text: $newShelfName)
                                    .onSubmit { createAndAdd() }
                                Button("Add") { createAndAdd() }
                                    .foregroundStyle(Theme.accent)
                                    .disabled(newShelfName.trimmingCharacters(in: .whitespaces).isEmpty)
                            }
                            .listRowBackground(Theme.paperRaised)
                        } else {
                            Button {
                                isCreatingShelf = true
                            } label: {
                                Label("New shelf", systemImage: "plus")
                                    .foregroundStyle(Theme.accent)
                            }
                            .listRowBackground(Theme.paperRaised)
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Shelves")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(Theme.accent)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func createAndAdd() {
        let name = newShelfName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        let shelf = LibraryRepository.createShelf(name: name, in: modelContext)
        LibraryRepository.addAlbum(album, to: shelf)
        try? modelContext.save()
        newShelfName = ""
        isCreatingShelf = false
        CrateHaptics.success()
    }
}

// MARK: - Edit Album Sheet

struct EditAlbumSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var album: Album

    @State private var title: String
    @State private var artistName: String
    @State private var yearText: String
    @State private var rating: Int
    @State private var notes: String
    @State private var tags: [String]
    @State private var discoveredAt: Date
    @State private var newTag = ""

    init(album: Album) {
        self.album = album
        _title = State(initialValue: album.title)
        _artistName = State(initialValue: album.artistName)
        _yearText = State(initialValue: album.releaseYear > 0 ? String(album.releaseYear) : "")
        _rating = State(initialValue: album.rating)
        _notes = State(initialValue: album.notes)
        _tags = State(initialValue: album.tags)
        _discoveredAt = State(initialValue: album.discoveredAt)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()

                Form {
                    Section("Album") {
                        TextField("Title", text: $title)
                        TextField("Artist", text: $artistName)
                        TextField("Release year", text: $yearText)
                            .keyboardType(.numberPad)
                    }
                    .listRowBackground(Theme.paperRaised)

                    Section("Your Rating") {
                        InteractiveStarsView(rating: $rating)
                            .padding(.vertical, 4)
                    }
                    .listRowBackground(Theme.paperRaised)

                    Section("Why I love it") {
                        TextEditor(text: $notes)
                            .frame(minHeight: 90)
                            .font(.crateNote)
                    }
                    .listRowBackground(Theme.paperRaised)

                    Section("Tags") {
                        if !tags.isEmpty {
                            FlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                                ForEach(tags, id: \.self) { tag in
                                    TapeTag(text: tag, removable: true) {
                                        tags.removeAll { $0 == tag }
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        HStack {
                            TextField("Add a tag", text: $newTag)
                                .textInputAutocapitalization(.never)
                                .onSubmit { appendTag() }
                            Button("Add") { appendTag() }
                                .foregroundStyle(Theme.accent)
                                .disabled(newTag.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                    .listRowBackground(Theme.paperRaised)

                    Section("History") {
                        DatePicker("Discovered", selection: $discoveredAt, displayedComponents: .date)
                    }
                    .listRowBackground(Theme.paperRaised)
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Edit Album")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Theme.inkSecondary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        album.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
                        album.artistName = artistName.trimmingCharacters(in: .whitespacesAndNewlines)
                        album.releaseYear = Int(yearText) ?? album.releaseYear
                        album.rating = rating
                        album.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
                        album.tags = LibraryRepository.normalizedTags(tags)
                        album.discoveredAt = discoveredAt
                        album.updatedAt = .now
                        try? modelContext.save()
                        CrateHaptics.success()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.accent)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func appendTag() {
        let clean = newTag.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !clean.isEmpty else { return }
        if !tags.contains(clean) { tags.append(clean) }
        newTag = ""
    }
}
