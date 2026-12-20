import SwiftUI

@main
struct CloudSurfApp: App {
    @StateObject private var browser = BrowserStore()

    var body: some Scene {
        WindowGroup {
            BrowserScreen()
                .environmentObject(browser)
                .preferredColorScheme(browser.appearance.colorScheme)
        }
    }
}
