import SwiftUI

extension View {
    /// The font of a root page's title (Home, a library, For You, Calendar).
    func rootPageTitleFont(_ font: Font = .prairieTitle) -> some View {
        self.font(font)
    }
}
