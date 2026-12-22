import SwiftData
import SwiftUI

@main
struct CrateApp: App {
    let modelContainer: ModelContainer
    @State private var spotifyController = SpotifyController()

    init() {
        CrateAppearance.configureUIKit()

        let schema = Schema([
            Album.self,
            Track.self,
            ArtistEntry.self,
            SongEntry.self,
            Shelf.self,
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            let container = try ModelContainer(for: schema, configurations: [configuration])
            LibraryRepository.runOneTimeMigrations(in: container.mainContext)
            self.modelContainer = container
        } catch {
            fatalError("Could not initialize Crate SwiftData store: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(spotifyController)
        }
        .modelContainer(modelContainer)
    }
}
