import CoreGraphics

/// Layout value consumed by `ArtworkSurface` in the networking host. The app
/// target uses the matching metrics declared with `MacFeaturedHero`.
enum MacFeaturedHeroMetrics {
    static let windowFraction: CGFloat = 0.66
    static let minHeight: CGFloat = 380
    static let maxHeight: CGFloat = 760

    static func height(forWindowHeight windowHeight: CGFloat) -> CGFloat {
        min(maxHeight, max(minHeight, windowHeight * windowFraction))
    }
}
