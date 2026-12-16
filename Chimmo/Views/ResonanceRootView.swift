import SwiftUI

/// The stage and its instrument survive changes of light, sheets and widget actions.
public struct ResonanceRootView: View {
    @StateObject private var vm: ResonanceViewModel
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.scenePhase) private var scenePhase

    private let preferences: UserDefaults

    public init(preferences: UserDefaults = .standard) {
        self.preferences = preferences
        _vm = StateObject(wrappedValue: ResonanceViewModel(preferences: preferences))
    }

    private var isNightResolved: Bool {
        vm.resolvedIsNight(systemScheme: systemScheme)
    }

    public var body: some View {
        ConcertHost(vm: vm, preferences: preferences, isNight: isNightResolved)
            .preferredColorScheme(vm.appearanceMode.colorScheme)
            .onAppear {
                vm.updateSystemColorScheme(systemScheme)
                vm.refreshFromSharedWidgetStateIfNewer()
            }
            .onChange(of: systemScheme) { _, newScheme in
                vm.updateSystemColorScheme(newScheme)
            }
            .onChange(of: scenePhase) { _, newPhase in
                vm.handleScenePhase(newPhase)
                if newPhase == .active { vm.refreshFromSharedWidgetStateIfNewer() }
            }
            .onChange(of: vm.isTidestoneFullScreenPresented) { _, _ in
                vm.updateScreenIdleTimerPolicy()
            }
    }
}

private struct ConcertHost: View {
    @ObservedObject var vm: ResonanceViewModel
    @StateObject private var session: StarPerformance
    let isNight: Bool

    init(vm: ResonanceViewModel, preferences: UserDefaults, isNight: Bool) {
        self.vm = vm
        _session = StateObject(wrappedValue: StarPerformance(vm: vm, preferences: preferences))
        self.isNight = isNight
    }

    var body: some View {
        StarLoomView(engine: StarRenderer.shared, vm: vm, session: session, night: isNight)
            .onOpenURL { url in
                guard url.scheme?.lowercased() == "chimmo" else { return }
                session.stop()
                vm.handleDeepLink(url)
                if vm.isTidestoneFullScreenPresented { session.showMeadow() }
            }
    }
}
