import DesignSystem
import SwiftUI

@main
struct BHealthyApp: App {
    init() {
        FontRegistry.registerFonts()
    }

    var body: some Scene {
        WindowGroup {
            // Until Today exists, the app opens on the design system, so
            // colors, type, buttons and haptics can be checked on the phone.
            DesignGalleryView()
        }
    }
}
