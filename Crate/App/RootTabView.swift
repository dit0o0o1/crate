import SwiftData
import SwiftUI

enum CrateTab: Hashable {
    case library
    case shelves
    case search
    case profile
}

struct RootTabView: View {
    @Environment(SpotifyController.self) private var spotify
    @AppStorage("crate.themePreference") private var themeRaw: String = AppThemePreference.light.rawValue

    @State private var selectedTab: CrateTab = .library
    @State private var addDraft: AddItemDraft? = nil

    private var preferredScheme: ColorScheme? {
        (AppThemePreference(rawValue: themeRaw) ?? .light).colorScheme
    }

    var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $selectedTab) {
                LibraryHomeView(addDraft: $addDraft)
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

            if let banner = spotify.playbackBanner {
                Text(banner)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color(hex: 0x1F1B16, opacity: 0.92))
                            .shadow(color: Color.black.opacity(0.22), radius: 10, x: 0, y: 4)
                    )
                    .padding(.top, 8)
                    .padding(.horizontal, 20)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .animation(.spring(response: 0.35, dampingFraction: 0.8), value: spotify.playbackBanner)
            }
        }
        .preferredColorScheme(preferredScheme)
    }
}
