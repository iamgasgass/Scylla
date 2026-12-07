import SwiftUI

@main
struct ScyllaApp: App {
    @State private var jitMonitor = JITMonitor()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(jitMonitor)
                .preferredColorScheme(.dark)
        }
    }
}
