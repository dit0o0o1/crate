import SwiftData
import SwiftUI
import UIKit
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
    @State private var clientIDField: String = ""
    @State private var showResetConfirm = false
    @State private var showSetupGuide = false
    @State private var copiedRedirect = false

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
            .onAppear {
                if clientIDField.isEmpty {
                    clientIDField = spotify.clientIDInput
                }
            }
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

    // MARK: - Live Spotify OAuth PKCE Connection

    private var spotifySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionRuleHeader(title: "Spotify Integration")

            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(spotify.isLiveConnected
                            ? (spotify.connectedUserName.map { "Connected as \($0)" } ?? "Spotify Connected")
                            : "Not connected (Demo Mode)")
                            .font(.crateTileTitle)
                            .foregroundStyle(Theme.ink)
                        Text(spotify.isLiveConnected
                            ? "Live Now Playing, Spotify search, playback, and link import are active."
                            : "Connect your Spotify account using OAuth PKCE (no server or secret needed).")
                            .font(.caption)
                            .foregroundStyle(Theme.inkSecondary)
                    }
                    Spacer()
                    Circle()
                        .fill(spotify.isLiveConnected ? Color.green : Theme.accent)
                        .frame(width: 9, height: 9)
                }

                if spotify.isLiveConnected {
                    Divider().overlay(Theme.rule)

                    HStack(spacing: 10) {
                        Button {
                            Task { await spotify.refreshNowPlaying() }
                        } label: {
                            Label("Refresh Now Playing", systemImage: "arrow.clockwise")
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(CrateOutlineButtonStyle())

                        Button(role: .destructive) {
                            spotify.disconnect()
                        } label: {
                            Text("Disconnect")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.inkSecondary)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(Theme.paperSunken)
                                )
                        }
                        .buttonStyle(.plain)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("SHARE SHEET SHORTCUT TIP")
                            .font(.system(size: 9.5, weight: .semibold))
                            .tracking(1.2)
                            .foregroundStyle(Theme.inkTertiary)
                        Text("For one-tap “Share → Add to Crate” inside Spotify, create an Apple Shortcut with “Show in Share Sheet” that opens URL: crate://import?url=[Shortcut Input]")
                            .font(.caption2)
                            .foregroundStyle(Theme.inkSecondary)
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Theme.paperSunken.opacity(0.65))
                    )
                } else {
                    Divider().overlay(Theme.rule)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("SPOTIFY CLIENT ID")
                            .font(.system(size: 10, weight: .semibold))
                            .tracking(1.2)
                            .foregroundStyle(Theme.inkSecondary)

                        TextField("Paste your Spotify Client ID", text: $clientIDField)
                            .font(.subheadline.monospaced())
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Theme.paper)
                                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(Theme.rule, lineWidth: 0.8))
                            )
                    }

                    // Redirect URI with 1-tap copy
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("REDIRECT URI FOR SPOTIFY DASHBOARD")
                                .font(.system(size: 9.5, weight: .semibold))
                                .tracking(1.1)
                                .foregroundStyle(Theme.inkTertiary)
                            Text(SpotifyAuthManager.redirectURI)
                                .font(.caption.monospaced())
                                .foregroundStyle(Theme.ink)
                        }
                        Spacer()
                        Button {
                            UIPasteboard.general.string = SpotifyAuthManager.redirectURI
                            CrateHaptics.light()
                            copiedRedirect = true
                            Task {
                                try? await Task.sleep(for: .seconds(1.8))
                                copiedRedirect = false
                            }
                        } label: {
                            Text(copiedRedirect ? "Copied" : "Copy")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.accent)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(Theme.accent.opacity(0.12)))
                        }
                        .buttonStyle(.plain)
                    }

                    if let error = spotify.authError {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(Theme.accent)
                    }

                    Button {
                        Task { await spotify.connect(clientID: clientIDField) }
                    } label: {
                        HStack {
                            if spotify.isAuthenticating {
                                ProgressView()
                                    .tint(.white)
                                    .scaleEffect(0.85)
                            }
                            Text(spotify.isAuthenticating ? "Signing in…" : "Sign in with Spotify")
                                .font(.subheadline.weight(.semibold))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(CratePrimaryButtonStyle())
                    .disabled(spotify.isAuthenticating || clientIDField.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    DisclosureGroup("How to get a Client ID (1 min)", isExpanded: $showSetupGuide) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("1. Open developer.spotify.com/dashboard and log in with your Spotify Premium account.")
                            Text("2. Click “Create app”, name it Crate, and add the Redirect URI shown above: crate-spotify-auth://callback")
                            Text("3. Check “Web API”, save, open Settings, and copy the Client ID into the box above.")
                            Text("Note: Spotify Development Mode supports personal use (up to 5 approved users). Check Spotify's policy before a public App Store launch.")
                                .foregroundStyle(Theme.inkTertiary)
                                .padding(.top, 2)
                        }
                        .font(.caption)
                        .foregroundStyle(Theme.inkSecondary)
                        .padding(.top, 6)
                    }
                    .font(.caption.weight(.medium))
                    .tint(Theme.inkSecondary)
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
