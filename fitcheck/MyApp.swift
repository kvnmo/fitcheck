import SwiftUI

@main struct MyApp: App {
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(model)
                // Read again whenever the app comes forward: new weigh-ins and meals land in Apple Health in between.
                .task(id: scenePhase) {
                    if scenePhase == .active { await model.refresh() }
                }
        }
    }
}
