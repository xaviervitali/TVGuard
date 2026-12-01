import SwiftUI

@main
struct TVGuardApp: App {
    @State private var model = TunnelsModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(model)
        }
    }
}
