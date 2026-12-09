import SwiftUI

@main
struct ChimmoApp: App {
    init() {
        IntertidalTopographyLUT.prewarmIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            ResonanceRootView()
        }
    }
}
