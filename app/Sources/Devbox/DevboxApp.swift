import AppKit
import SwiftUI

/// The app's entry: one window, RootView inside it.
@main
struct DevboxApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        WindowGroup("devbox") {
            RootView()
        }
        .defaultSize(width: 1100, height: 700)
        .windowResizability(.contentMinSize)
    }
}

/// A regular app even when started as a bare executable (swift run), so
/// its window comes to the front with a menu bar; and it quits with its
/// window.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
