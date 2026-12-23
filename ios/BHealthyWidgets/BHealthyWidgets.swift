import DesignSystem
import SwiftUI
import WidgetKit

/// What the app shows outside itself.
@main
struct BHealthyWidgets: WidgetBundle {
    init() {
        FontRegistry.registerFonts()
    }

    var body: some Widget {
        SessionOutside()
    }
}
