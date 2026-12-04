import SwiftUI
import AppKit

@main
struct MochiApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        // Used by build.sh to draw the app icon: `Mochi --render-icon out.png`
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--render-icon"), i + 1 < args.count {
            IconRenderer.render(to: args[i + 1])
            exit(0)
        }
    }

    var body: some Scene {
        MenuBarExtra {
            MenuView()
        } label: {
            MenuBarLabel()
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        let scheduler = Scheduler.shared
        scheduler.overlay = OverlayController()
        scheduler.pill = WarningPillController()
        scheduler.start()

        let settings = Settings.shared
        if !settings.hasLaunchedBefore {
            settings.hasLaunchedBefore = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                SettingsWindowController.shared.show()
            }
        }
    }
}
