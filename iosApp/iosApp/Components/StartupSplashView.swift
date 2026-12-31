import SwiftUI

/// The brand splash: the sunrise from `RisingSunLoading`, shown on every
/// launch over the app as it loads. It keeps looping for as long as the
/// caller still shows it.
struct StartupSplashView: View {
    /// Long enough for one sunrise and a moment at rest.
    private static let displayDuration: Duration = .seconds(1.8)

    #if os(tvOS)
    private static let iconSize: CGFloat = 240
    #else
    private static let iconSize: CGFloat = 120
    #endif

    let onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Color.prairieBackground.ignoresSafeArea()

            RisingSunIcon()
                .frame(width: Self.iconSize, height: Self.iconSize)
                .ignoresSafeArea()
        }
        .accessibilityLabel(.shellSplashLoading)
        .task {
            try? await Task.sleep(for: reduceMotion ? .seconds(1) : Self.displayDuration)
            guard !Task.isCancelled else { return }
            onFinished()
        }
    }
}

extension EnvironmentValues {
    /// True while the startup splash covers the app being built underneath it.
    @Entry var isStartupSplashVisible = false
}
