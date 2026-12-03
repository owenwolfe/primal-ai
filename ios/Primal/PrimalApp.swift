import SwiftUI

@main
struct PrimalApp: App {
    var body: some Scene {
        WindowGroup {
            ScanView().preferredColorScheme(.light)
        }
    }
}
