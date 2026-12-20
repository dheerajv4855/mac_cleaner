import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct MacCleanerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 1040, minHeight: 700)
        }
        .defaultSize(width: 1180, height: 780)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}

            CommandMenu("Scan") {
                Button("Smart Scan") {
                    model.selectedSection = .dashboard
                    model.smartScan()
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])

                Divider()

                Button("Scan Junk") {
                    model.selectedSection = .junk
                    model.scanJunk()
                }
                Button("Scan Large Files") {
                    model.selectedSection = .largeFiles
                    model.scanLargeFiles()
                }
                Button("Scan Unused Files") {
                    model.selectedSection = .unusedFiles
                    model.scanUnusedFiles()
                }
            }
        }
    }
}
