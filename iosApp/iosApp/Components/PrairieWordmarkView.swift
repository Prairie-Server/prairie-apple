import SwiftUI

struct PrairieWordmarkView: View {
    var width: CGFloat = 150

    var body: some View {
        Image("PrairieWordmark")
            .resizable()
            .scaledToFit()
            .frame(width: width)
            .accessibilityLabel("Prairie") // i18n-ignore: brand name
    }
}
