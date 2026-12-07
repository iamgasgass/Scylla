import SwiftUI

/// Due schede: il rilevatore JIT (prima, perché lavora da solo all'avvio) e il catalogo
/// degli entitlement firmati.
struct RootView: View {
    @Environment(JITMonitor.self) private var jitMonitor
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            Tab("JIT", systemImage: jitTabSymbol) {
                JITView()
            }
            Tab("Entitlement", systemImage: "checkmark.shield") {
                EntitlementsView()
            }
        }
        .tint(.mint)
        .onChange(of: scenePhase, initial: true) { _, phase in
            jitMonitor.sceneDidChange(isActive: phase == .active)
        }
    }

    private var jitTabSymbol: String {
        jitMonitor.snapshot?.verdict.isJITAvailable == true ? "bolt.fill" : "bolt"
    }
}
