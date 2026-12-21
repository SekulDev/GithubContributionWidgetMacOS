import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(
        _ sender: NSApplication
    ) -> Bool {
        return true  // Closing app after close last window
    }
}

@main
struct GithubContributionWidgetMacOSApp: App {

    @Environment(\.openURL) var openURL
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @State private var accounts = AccountsModel()

    var body: some Scene {
        WindowGroup {
            ContentView(accounts: accounts).onOpenURL { url in
                if let url = URL(string: url.absoluteString) {
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }
}
