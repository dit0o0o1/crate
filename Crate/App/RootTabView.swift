import SwiftData
import SwiftUI

enum CrateTab: Hashable {
    case library
    case shelves
    case search
    case profile
}

struct RootTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(SpotifyController.self) private var spotify
    @AppStorage("crate.themePreference") private var themeRaw: String = AppThemePreference.light.rawValue

    @State private var selectedTab: CrateTab = .library
    @State private var addDraft: AddItemDraft? = nil

    private var preferredScheme: ColorScheme? {
        (AppThemePreference(rawValue: themeRaw) ?? .light).colorScheme
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            LibraryHomeView(addDraft: $addDraft, selectedTab: $selectedTab)
                .tabItem {
                    Label("Library", systemImage: "opticaldisc")
                }
                .tag(CrateTab.library)

            ShelvesTabView()
                .tabItem {
                    Label("Shelves", systemImage: "books.vertical")
                }
                .tag(CrateTab.shelves)

            SearchTabView(addDraft: $addDraft)
                .tabItem {
                    Label("Search", systemImage: "magnifyingglass")
                }
                .tag(CrateTab.search)

            ProfileTabView()
                .tabItem {
                    Label("Profile", systemImage: "person")
                }
                .tag(CrateTab.profile)
        }
        .tint(Theme.accent)
        .sheet(item: $addDraft) { draft in
            AddToCrateSheet(draft: draft)
        }
        .overlay(alignment: .bottom) {
            toastOverlay
                .padding(.bottom, 64)
                .allowsHitTesting(false)
        }
        .task {
            LibraryRepository.runOneTimeMigrations(in: modelContext)
        }
        .onOpenURL { url in
            handleIncomingURL(url)
        }
        .preferredColorScheme(preferredScheme)
    }

    @ViewBuilder
    private var toastOverlay: some View {
        if spotify.isImportingLink {
            HStack(spacing: 8) {
                ProgressView()
                    .tint(.white)
                    .scaleEffect(0.8)
                Text("Fetching from Spotify…")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                Capsule(style: .continuous)
                    .fill(Color(hex: 0x1F1B16, opacity: 0.92))
                    .shadow(color: Color.black.opacity(0.22), radius: 10, x: 0, y: 4)
            )
            .padding(.horizontal, 20)
        } else if let banner = spotify.playbackBanner {
            Text(banner)
                .font(.caption.weight(.medium))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    Capsule(style: .continuous)
                        .fill(Color(hex: 0x1F1B16, opacity: 0.92))
                        .shadow(color: Color.black.opacity(0.22), radius: 10, x: 0, y: 4)
                )
                .padding(.horizontal, 20)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .animation(.spring(response: 0.35, dampingFraction: 0.8), value: spotify.playbackBanner)
        }
    }

    /// Handles `crate://import?url=<spotify_url>` from Apple Shortcuts / Share Sheet
    /// or other apps.
    private func handleIncomingURL(_ url: URL) {
        guard url.scheme?.lowercased() == "crate" else { return }
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return }

        let targetURL = components.queryItems?.first(where: { $0.name == "url" })?.value
            ?? components.queryItems?.first(where: { $0.name == "text" })?.value
        guard let targetURL, !targetURL.isEmpty else { return }

        Task {
            if let draft = await spotify.importFromSpotifyLink(targetURL, source: "Shared from Spotify") {
                addDraft = draft
            }
        }
    }
}
