import SwiftData
import SwiftUI
import UniformTypeIdentifiers

enum AppThemePreference: String, CaseIterable, Identifiable {
    case system = "System"
    case light = "Warm Paper"
    case dark = "Listening Room"

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct CrateJSONDocument: Transferable {
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { doc in
            doc.data
        }
    }
}

struct ProfileTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(SpotifyController.self) private var spotify

    @Query private var albums: [Album]
    @Query private var artists: [ArtistEntry]
    @Query private var songs: [SongEntry]
    @Query private var shelves: [Shelf]

    @AppStorage("crate.themePreference") private var themeRaw: String = AppThemePreference.light.rawValue
    @State private var showResetConfirm = false

    private var themePreference: Binding<AppThemePreference> {
        Binding(
            get: { AppThemePreference(rawValue: themeRaw) ?? .light },
            set: { themeRaw = $0.rawValue }
        )
    }

    private var favoriteTrackCount: Int {
        albums.flatMap(\.tracks).filter(\.isFavorite).count + songs.filter(\.isFavorite).count
    }

    private var exportDocument: CrateJSONDocument {
        let data = (try? LibraryRepository.exportJSON(in: modelContext)) ?? Data("{}".utf8)
        return CrateJSONDocument(data: data)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("YOUR ARCHIVE")
                                .font(.system(size: 11, weight: .semibold))
                                .tracking(1.6)
                                .foregroundStyle(Theme.inkSecondary)
                            Text("Profile")
                                .font(.crateDisplay)
                                .foregroundStyle(Theme.ink)
                        }

                        statsCard
                        appearanceSection
                        spotifySection
                        dataSection
                    }
                    .padding(.horizontal, Theme.screenPadding)
                    .padding(.top, 10)
                    .padding(.bottom, 36)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .confirmationDialog("Reset your Crate to the original sample library?", isPresented: $showResetConfirm, titleVisibility: .visible) {
                Button("Reset sample library", role: .destructive) {
                    LibraryRepository.resetToSampleData(in: modelContext)
                    spotify.showBanner("Restored sample library")
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This replaces any albums, shelves, or notes you added locally.")
            }
        }
    }

    private var statsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionRuleHeader(title: "Collection Summary")

            HStack(spacing: 0) {
                statBlock(value: albums.count, label: "Albums")
                statBlock(value: shelves.count, label: "Shelves")
                statBlock(value: artists.count, label: "Artists")
                statBlock(value: favoriteTrackCount, label: "Favorites")
            }
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .fill(Theme.paperRaised)
                    .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).stroke(Theme.rule, lineWidth: 0.8))
            )
        }
    }

    private func statBlock(value: Int, label: String) -> some View {
        VStack(spacing: 4) {
            Text("\(value)")
                .font(.crateTitle2)
                .foregroundStyle(Theme.ink)
            Text(label)
                .font(.caption2)
                .foregroundStyle(Theme.inkSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionRuleHeader(title: "Appearance")

            Picker("Theme", selection: themePreference) {
                ForEach(AppThemePreference.allCases) { option in
                    Text(option.rawValue).tag(option)
                }
            }
            .pickerStyle(.segmented)

            Text("Warm Paper is the default editorial look; Listening Room uses warm espresso tones for late-night browsing.")
                .font(.caption)
                .foregroundStyle(Theme.inkSecondary)
        }
    }

    private var spotifySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionRuleHeader(title: "Spotify Integration")

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(spotify.isLiveConnected ? "Spotify Connected" : "Demo Mode (Milestone 1)")
                            .font(.crateTileTitle)
                            .foregroundStyle(Theme.ink)
                        Text("Live OAuth PKCE, Share → Crate, and playback arrive in Milestone 2.")
                            .font(.caption)
                            .foregroundStyle(Theme.inkSecondary)
                    }
                    Spacer()
                    Circle()
                        .fill(spotify.isLiveConnected ? Color.green : Theme.accent)
                        .frame(width: 9, height: 9)
                }

                if let now = spotify.nowPlaying {
                    Divider().overlay(Theme.rule)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("SIMULATED NOW PLAYING")
                                .font(.system(size: 9.5, weight: .semibold))
                                .tracking(1.2)
                                .foregroundStyle(Theme.inkTertiary)
                            Text("\(now.title) · \(now.artistName)")
                                .font(.caption)
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                        }
                        Spacer()
                        Button("Switch track") {
                            spotify.cycleDemoNowPlaying()
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                    }
                }
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .fill(Theme.paperRaised)
                    .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).stroke(Theme.rule, lineWidth: 0.8))
            )
        }
    }

    private var dataSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionRuleHeader(title: "Library Data & Portability")

            VStack(spacing: 0) {
                ShareLink(
                    item: exportDocument,
                    preview: SharePreview("Crate-Library.json", icon: Image(systemName: "doc.text"))
                ) {
                    HStack {
                        Label("Export Library as JSON", systemImage: "square.and.arrow.up")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Theme.ink)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(Theme.inkTertiary)
                    }
                    .padding(14)
                }

                Divider().overlay(Theme.rule)

                Button(role: .destructive) {
                    showResetConfirm = true
                } label: {
                    HStack {
                        Label("Reset Sample Library", systemImage: "arrow.counterclockwise")
                            .font(.subheadline)
                            .foregroundStyle(Theme.accent)
                        Spacer()
                    }
                    .padding(14)
                }
                .buttonStyle(.plain)
            }
            .background(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .fill(Theme.paperRaised)
                    .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).stroke(Theme.rule, lineWidth: 0.8))
            )

            Text("Stored privately on this iPhone using SwiftData. Every record uses a stable UUID and clean JSON schema so backend sync (Vercel + MongoDB or Cloud) can be added anytime.")
                .font(.caption)
                .foregroundStyle(Theme.inkTertiary)
        }
    }
}
