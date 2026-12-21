import SwiftData
import SwiftUI

struct ShelvesTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Shelf.sortOrder) private var shelves: [Shelf]

    @State private var showCreateShelf = false

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("CURATED COLLECTIONS")
                                    .font(.system(size: 11, weight: .semibold))
                                    .tracking(1.6)
                                    .foregroundStyle(Theme.inkSecondary)
                                Text("Shelves")
                                    .font(.crateDisplay)
                                    .foregroundStyle(Theme.ink)
                            }

                            Spacer()

                            Button {
                                CrateHaptics.light()
                                showCreateShelf = true
                            } label: {
                                Label("New shelf", systemImage: "plus")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(Capsule(style: .continuous).fill(Theme.accent))
                            }
                            .buttonStyle(.plain)
                        }

                        if shelves.isEmpty {
                            emptyState
                        } else {
                            LazyVStack(spacing: 14) {
                                ForEach(shelves) { shelf in
                                    NavigationLink(value: shelf) {
                                        ShelfOverviewCard(shelf: shelf)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, Theme.screenPadding)
                    .padding(.top, 10)
                    .padding(.bottom, 32)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Shelf.self) { shelf in
                ShelfDetailView(shelf: shelf)
            }
            .navigationDestination(for: Album.self) { album in
                AlbumDetailView(album: album)
            }
            .sheet(isPresented: $showCreateShelf) {
                ShelfEditorSheet(shelf: nil)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "books.vertical")
                .font(.largeTitle)
                .foregroundStyle(Theme.inkTertiary)
            Text("No shelves yet")
                .font(.crateHeadline)
                .foregroundStyle(Theme.ink)
            Text("Group albums by mood, season, or anything personal—like “Late Night” or “Desert Island”.")
                .font(.subheadline)
                .foregroundStyle(Theme.inkSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 52)
    }
}

private struct ShelfOverviewCard: View {
    let shelf: Shelf

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(shelf.name)
                            .font(.crateHeadline)
                            .foregroundStyle(Theme.ink)
                        if !shelf.moodTag.isEmpty {
                            Text(shelf.moodTag.uppercased())
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(Theme.accent)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                                        .fill(Theme.tape.opacity(0.65))
                                )
                        }
                    }

                    if !shelf.summary.isEmpty {
                        Text(shelf.summary)
                            .font(.caption)
                            .foregroundStyle(Theme.inkSecondary)
                            .lineLimit(2)
                    }
                }

                Spacer()

                Text("\(shelf.albums.count)")
                    .font(.crateMono)
                    .foregroundStyle(Theme.inkSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Theme.paperSunken))
            }

            if shelf.orderedAlbums.isEmpty {
                Text("Empty shelf · tap to add records")
                    .font(.caption)
                    .foregroundStyle(Theme.inkTertiary)
                    .padding(.vertical, 6)
            } else {
                HStack(spacing: 8) {
                    ForEach(shelf.orderedAlbums.prefix(4)) { album in
                        CoverArtworkView(
                            title: album.title,
                            artist: album.artistName,
                            artworkURL: album.artworkURL,
                            seed: album.artworkSeed,
                            size: 64,
                            cornerRadius: 4
                        )
                        .shadow(color: Color.black.opacity(0.10), radius: 4, x: 0, y: 2)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.inkTertiary)
                }
            }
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
}

// MARK: - Shelf Detail View

struct ShelfDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var shelf: Shelf
    @State private var showEditSheet = false
    @State private var showAddAlbumsSheet = false
    @State private var showDeleteConfirm = false

    private let columns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16),
    ]

    var body: some View {
        ZStack {
            PaperBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        if !shelf.moodTag.isEmpty {
                            TapeTag(text: shelf.moodTag.lowercased())
                        }
                        Text(shelf.name)
                            .font(.crateDisplay)
                            .foregroundStyle(Theme.ink)
                        if !shelf.summary.isEmpty {
                            Text(shelf.summary)
                                .font(.crateNote)
                                .foregroundStyle(Theme.inkSecondary)
                        }
                        Text("\(shelf.albums.count) \(shelf.albums.count == 1 ? "album" : "albums")")
                            .font(.caption)
                            .foregroundStyle(Theme.inkTertiary)
                            .padding(.top, 2)
                    }

                    Button {
                        CrateHaptics.light()
                        showAddAlbumsSheet = true
                    } label: {
                        Label("Add or remove albums", systemImage: "plus")
                    }
                    .buttonStyle(CrateOutlineButtonStyle())

                    if shelf.orderedAlbums.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "square.stack")
                                .font(.largeTitle)
                                .foregroundStyle(Theme.inkTertiary)
                            Text("This shelf is empty")
                                .font(.crateHeadline)
                                .foregroundStyle(Theme.ink)
                            Text("Pick albums from your Crate to place here.")
                                .font(.subheadline)
                                .foregroundStyle(Theme.inkSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 44)
                    } else {
                        SectionRuleHeader(title: "On this shelf")
                        LazyVGrid(columns: columns, spacing: 20) {
                            ForEach(shelf.orderedAlbums) { album in
                                NavigationLink(value: album) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        CoverArtworkView(
                                            title: album.title,
                                            artist: album.artistName,
                                            artworkURL: album.artworkURL,
                                            seed: album.artworkSeed,
                                            cornerRadius: 6
                                        )
                                        .shadow(color: Color.black.opacity(0.12), radius: 7, x: 0, y: 4)

                                        Text(album.title)
                                            .font(.crateTileTitle)
                                            .foregroundStyle(Theme.ink)
                                            .lineLimit(1)
                                        Text(album.artistName)
                                            .font(.caption)
                                            .foregroundStyle(Theme.inkSecondary)
                                            .lineLimit(1)
                                        CompactStarsView(rating: album.rating, tint: Theme.ink, size: 9)
                                    }
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button(role: .destructive) {
                                        LibraryRepository.removeAlbum(album, from: shelf)
                                        try? modelContext.save()
                                    } label: {
                                        Label("Remove from shelf", systemImage: "minus.circle")
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, Theme.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showEditSheet = true
                    } label: {
                        Label("Edit shelf", systemImage: "pencil")
                    }
                    Button {
                        showAddAlbumsSheet = true
                    } label: {
                        Label("Manage albums", systemImage: "plus.square.on.square")
                    }
                    Divider()
                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Label("Delete shelf", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(Theme.ink)
                }
            }
        }
        .sheet(isPresented: $showEditSheet) {
            ShelfEditorSheet(shelf: shelf)
        }
        .sheet(isPresented: $showAddAlbumsSheet) {
            ShelfAlbumsPickerSheet(shelf: shelf)
        }
        .confirmationDialog("Delete shelf “\(shelf.name)”?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete shelf", role: .destructive) {
                modelContext.delete(shelf)
                try? modelContext.save()
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your albums will stay in your Crate.")
        }
    }
}

// MARK: - Create / Edit Shelf Sheet

struct ShelfEditorSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let shelf: Shelf?

    @State private var name: String
    @State private var moodTag: String
    @State private var summary: String

    init(shelf: Shelf?) {
        self.shelf = shelf
        _name = State(initialValue: shelf?.name ?? "")
        _moodTag = State(initialValue: shelf?.moodTag ?? "")
        _summary = State(initialValue: shelf?.summary ?? "")
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()

                Form {
                    Section("Shelf Details") {
                        TextField("Name (e.g. Late Night)", text: $name)
                        TextField("Mood label (optional, e.g. Midnight Mood)", text: $moodTag)
                        TextField("Short note (optional)", text: $summary, axis: .vertical)
                            .lineLimit(2...4)
                    }
                    .listRowBackground(Theme.paperRaised)
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle(shelf == nil ? "New Shelf" : "Edit Shelf")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Theme.inkSecondary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !cleanName.isEmpty else { return }
                        if let shelf {
                            shelf.name = cleanName
                            shelf.moodTag = moodTag.trimmingCharacters(in: .whitespacesAndNewlines)
                            shelf.summary = summary.trimmingCharacters(in: .whitespacesAndNewlines)
                            shelf.updatedAt = .now
                            try? modelContext.save()
                        } else {
                            LibraryRepository.createShelf(name: cleanName, moodTag: moodTag, summary: summary, in: modelContext)
                        }
                        CrateHaptics.success()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.accent)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - Add/Remove Albums for a Shelf

private struct ShelfAlbumsPickerSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Album.addedAt, order: .reverse) private var allAlbums: [Album]

    let shelf: Shelf

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()

                List {
                    ForEach(allAlbums) { album in
                        let included = shelf.albums.contains(where: { $0.id == album.id })
                        Button {
                            CrateHaptics.selection()
                            LibraryRepository.toggleAlbum(album, on: shelf)
                            try? modelContext.save()
                        } label: {
                            HStack(spacing: 12) {
                                CoverArtworkView(
                                    title: album.title,
                                    artist: album.artistName,
                                    artworkURL: album.artworkURL,
                                    seed: album.artworkSeed,
                                    size: 44,
                                    cornerRadius: 4
                                )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(album.title)
                                        .font(.crateTileTitle)
                                        .foregroundStyle(Theme.ink)
                                    Text(album.artistName)
                                        .font(.caption)
                                        .foregroundStyle(Theme.inkSecondary)
                                }
                                Spacer()
                                Image(systemName: included ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(included ? Theme.accent : Theme.inkTertiary)
                            }
                        }
                        .listRowBackground(Theme.paperRaised)
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle(shelf.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(Theme.accent)
                }
            }
        }
    }
}
