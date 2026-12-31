import SwiftUI

/// Prairie's loading animation: the app icon with its play mark rising over
/// the hills like the sun. The web app draws the same art on the same timeline.
///
/// It fades in after a short delay, so a fast load never flashes it. With
/// Reduce Motion on it is a still icon above the word "Loading".
struct RisingSunLoading: View {
    #if os(tvOS)
    static let defaultSize: CGFloat = 144
    #else
    static let defaultSize: CGFloat = 72
    #endif

    var message: String?
    var size: CGFloat = defaultSize

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = false

    var body: some View {
        VStack(spacing: 12) {
            RisingSunIcon()
                .frame(width: size, height: size)
                .accessibilityElement()
                .accessibilityLabel(.commonLoading)
                .accessibilityHidden(message != nil || reduceMotion)

            if let message {
                Text(message)
                    .font(.prairieCaption)
                    .foregroundColor(.prairieSecondaryText)
            } else if reduceMotion {
                Text(.commonLoading)
                    .font(.prairieCaption)
                    .foregroundColor(.prairieSecondaryText)
            }
        }
        .opacity(isVisible ? 1 : 0)
        .onAppear {
            withAnimation(.easeOut(duration: 0.3).delay(0.18)) { isVisible = true }
        }
    }
}

/// The icon alone, looping one sunrise after another. Still with Reduce Motion on.
struct RisingSunIcon: View {
    private static let cycle: TimeInterval = 2.4

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            PrairieIconArt(progress: reduceMotion ? PrairieIconArt.atRest : progress(at: context.date))
        }
    }

    private func progress(at date: Date) -> Double {
        max(date.timeIntervalSince(start), 0)
            .truncatingRemainder(dividingBy: Self.cycle) / Self.cycle
    }
}

/// Prairie's app icon, drawn at `progress` (0 to 1) through a sunrise.
struct PrairieIconArt: View {
    /// The sun is up: the icon as it looks everywhere else.
    static let atRest = 0.5

    var progress = atRest

    private static let artSize: CGFloat = 1024
    private static let sunDrop = 270.0
    private static let fadeStart = 0.78
    private static let easing = UnitCurve.bezier(
        startControlPoint: UnitPoint(x: 0.22, y: 1),
        endControlPoint: UnitPoint(x: 0.36, y: 1)
    )
    private static let sky = Gradient(stops: [
        .init(color: Color(hex: "#9FC6E3"), location: 0),
        .init(color: Color(hex: "#B5C7CF"), location: 0.2),
        .init(color: Color(hex: "#D8C09A"), location: 0.36),
        .init(color: Color(hex: "#F4B058"), location: 0.5),
        .init(color: Color(hex: "#FFA420"), location: 0.66),
    ])
    private static let hillsColor = Color(hex: "#0A605D")

    private static let play: Path = {
        let top = CGPoint(x: 430, y: 413.5)
        let tip = CGPoint(x: 629, y: 552)
        let bottom = CGPoint(x: 430, y: 690.5)
        let start = CGPoint(x: 430, y: 552)
        var path = Path()
        path.move(to: start)
        path.addArc(tangent1End: top, tangent2End: tip, radius: 18)
        path.addArc(tangent1End: tip, tangent2End: bottom, radius: 19)
        path.addArc(tangent1End: bottom, tangent2End: start, radius: 18)
        path.closeSubpath()
        return path
    }()

    private static let hills: Path = {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        var path = Path()
        path.move(to: point(0, 686))
        path.addCurve(to: point(308, 619), control1: point(110, 645), control2: point(210, 619))
        path.addCurve(to: point(486, 650), control1: point(380, 619), control2: point(435, 636))
        path.addCurve(to: point(758, 707), control1: point(600, 636), control2: point(650, 662))
        path.addCurve(to: point(1024, 727), control1: point(860, 680), control2: point(910, 690))
        path.addLine(to: point(1024, 1024))
        path.addLine(to: point(0, 1024))
        path.closeSubpath()
        return path
    }()

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / Self.artSize
            context.scaleBy(x: scale, y: scale)

            let field = CGRect(x: 0, y: 0, width: Self.artSize, height: Self.artSize)
            context.clip(to: Path(roundedRect: field, cornerRadius: Self.artSize * 0.2))
            context.fill(
                Path(field),
                with: .linearGradient(
                    Self.sky,
                    startPoint: .zero,
                    endPoint: CGPoint(x: 0, y: Self.artSize)
                )
            )

            var sun = context
            sun.translateBy(x: 0, y: drop)
            sun.fill(Self.play, with: .color(.white.opacity(0.72 * sunOpacity)))

            context.fill(Self.hills, with: .color(Self.hillsColor))
        }
        .aspectRatio(1, contentMode: .fit)
    }

    /// How far below its resting place the sun sits: hidden at 0, up by `atRest`.
    private var drop: CGFloat {
        CGFloat(Self.sunDrop * (1 - Self.easing.value(at: min(progress / Self.atRest, 1))))
    }

    /// Full until `fadeStart`, then out by the end of the cycle.
    private var sunOpacity: Double {
        1 - Self.easing.value(at: max((progress - Self.fadeStart) / (1 - Self.fadeStart), 0))
    }
}
