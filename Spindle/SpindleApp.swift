import SwiftUI

@main
struct SpindleApp: App {
    @StateObject private var pod: PodController

    init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        _pod = StateObject(wrappedValue: PodController())
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(pod)
                .preferredColorScheme(.light)
        }
    }
}
