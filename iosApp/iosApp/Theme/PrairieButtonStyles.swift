import SwiftUI

/// App-wide default `ButtonStyle` that suppresses the tvOS system focus
/// treatment (the large white "slab" halo SwiftUI paints around focused
/// buttons). Applied at the window root so every `Button` that does not
/// explicitly set its own style renders as just its label, with a quiet
/// press-scale tick — no stray focus chrome leaking in.
///
/// Individual components that need their own focus visuals should opt in
/// with a locally-scoped `ButtonStyle` (e.g. `TVPillButtonStyle`, or the
/// invisible focus host behind `TVCircleActionButton`) — never with
/// `.buttonStyle(.plain)` on tvOS,
/// which still triggers the system highlight on `Button` bounds.
struct PrairieFlatButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.easeOut(duration: PrairieTheme.fastDuration), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PrairieFlatButtonStyle {
    /// App-wide flat style that does not add any platform focus chrome.
    static var prairieFlat: PrairieFlatButtonStyle { .init() }
}

// MARK: - Ghost chip button style (shared)

/// Translucent pill with a focus-aware outline for secondary utility actions
/// (Sign Out, Cancel).
struct GhostChipButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        GhostChipBody(configuration: configuration)
    }
}

private struct GhostChipBody: View {
    let configuration: ButtonStyle.Configuration
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .foregroundStyle(isFocused ? Color.prairieBackground : Color.white.opacity(0.75))
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(
                Capsule().fill(
                    isFocused ? Color.white : Color.white.opacity(0.08)
                )
            )
            .overlay(
                Capsule().stroke(
                    isFocused ? Color.clear : Color.white.opacity(0.22),
                    lineWidth: 1
                )
            )
            .scaleEffect(isFocused ? 1.04 : 1.0)
            .opacity(configuration.isPressed ? 0.75 : 1.0)
            #if os(tvOS)
            .focusEffectDisabled()
            #endif
            .animation(.easeOut(duration: PrairieTheme.fastDuration), value: isFocused)
    }
}

// MARK: - Primary & Secondary Action Button Styles

// These styles serve tvOS focus appearance and the pre-Liquid-Glass iOS 18
// fallback. iOS/macOS 26+ continue to use native glass through the routing
// helpers below.

/// Primary action button — filled pill with dark text. At rest the pill is
/// a dimmed white so focus can brighten it to solid white; on tvOS focus
/// also adds a scale + glow so the button is distinguishable even when
/// surrounded by other white-ish surfaces (e.g. focused text fields).
struct PrairiePrimaryButtonStyle: ButtonStyle {
    var isLoading: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        PrimaryButtonBody(configuration: configuration, isLoading: isLoading)
    }
}

private struct PrimaryButtonBody: View {
    let configuration: ButtonStyle.Configuration
    let isLoading: Bool
    @Environment(\.isFocused) private var isFocused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 8) {
            if isLoading {
                ProgressView()
                    .tint(Color.prairieBackground)
                    .scaleEffect(0.8)
            }
            configuration.label
        }
        .font(.prairieSubheadline)
        .foregroundStyle(Color.prairieBackground)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .padding(.horizontal, 18)
        .background(
            Capsule().fill(
                isLoading ? Color.prairieOnSurface.opacity(0.6)
                : isFocused ? Color.prairieOnSurface
                : Color.prairieOnSurface.opacity(0.72)
            )
        )
        .overlay(
            Capsule().stroke(
                isFocused ? Color.white : Color.clear,
                lineWidth: isFocused ? 4 : 0
            )
        )
        .overlay {
            #if os(tvOS)
            if isFocused {
                Capsule()
                    .stroke(Color.white.opacity(0.36), lineWidth: 7)
                    .padding(-6)
                    .blur(radius: 6)
            }
            #endif
        }
        .scaleEffect(isFocused && !reduceMotion ? 1.055 : 1.0)
        .shadow(
            color: isFocused ? Color.prairieOnSurface.opacity(0.48) : .clear,
            radius: isFocused ? 24 : 0,
            y: isFocused ? 8 : 0
        )
        .opacity(configuration.isPressed ? 0.8 : 1.0)
        #if os(tvOS)
        .focusEffectDisabled()
        #endif
        .animation(.easeInOut(duration: PrairieTheme.fastDuration), value: configuration.isPressed)
        .animation(PrairieTheme.springAnimation, value: isFocused)
    }
}

/// Secondary action button — outlined pill.
struct PrairieSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        SecondaryButtonBody(configuration: configuration)
    }
}

private struct SecondaryButtonBody: View {
    let configuration: ButtonStyle.Configuration
    @Environment(\.isFocused) private var isFocused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        configuration.label
            .font(.prairieSubheadline)
            .foregroundStyle(isFocused ? Color.prairieBackground : Color.prairieOnSurface)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 18)
            .background(
                Capsule()
                    .fill(isFocused ? Color.prairieOnSurface.opacity(0.96) : Color.clear)
            )
            .overlay(
                Capsule().stroke(
                    isFocused ? Color.white : Color.white.opacity(0.3),
                    lineWidth: isFocused ? 3 : 1.5
                )
            )
            .scaleEffect(isFocused && !reduceMotion ? 1.045 : 1.0)
            .shadow(
                color: isFocused ? Color.prairieOnSurface.opacity(0.36) : .clear,
                radius: isFocused ? 18 : 0,
                y: isFocused ? 6 : 0
            )
            .opacity(configuration.isPressed ? 0.7 : 1.0)
            #if os(tvOS)
            .focusEffectDisabled()
            #endif
            .animation(.easeOut(duration: PrairieTheme.fastDuration), value: configuration.isPressed)
            .animation(PrairieTheme.springAnimation, value: isFocused)
    }
}

// MARK: - Prairie Button Style Routing

extension View {
    /// Primary action button: native Liquid Glass on iOS/macOS 26+, the
    /// established Prairie style on iOS 18, and focus-reactive Prairie
    /// chrome on tvOS.
    @ViewBuilder
    func prairiePrimaryButton(isLoading: Bool = false) -> some View {
        #if os(tvOS)
        self.buttonStyle(PrairiePrimaryButtonStyle(isLoading: isLoading))
        #elseif os(iOS)
        if #available(iOS 26.0, *) {
            modernPrairiePrimaryButton(isLoading: isLoading)
        } else {
            self.buttonStyle(PrairiePrimaryButtonStyle(isLoading: isLoading))
        }
        #else
        modernPrairiePrimaryButton(isLoading: isLoading)
        #endif
    }

    /// Secondary action button: native glass on iOS/macOS, `PrairieSecondaryButtonStyle`
    /// on tvOS.
    @ViewBuilder
    func prairieSecondaryButton() -> some View {
        #if os(tvOS)
        self.buttonStyle(PrairieSecondaryButtonStyle())
        #elseif os(iOS)
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glass)
        } else {
            self.buttonStyle(PrairieSecondaryButtonStyle())
        }
        #else
        self.buttonStyle(.glass)
        #endif
    }

    @available(iOS 26.0, macOS 26.0, *)
    private func modernPrairiePrimaryButton(isLoading: Bool) -> some View {
        // `.glassProminent` can't take the in-flight state, so surface it the
        // only way a modifier can: disable the button and overlay a spinner.
        self
            .buttonStyle(.glassProminent)
            .tint(.prairieOnSurface)
            .foregroundStyle(Color.prairieBackground)
            .disabled(isLoading)
            .overlay {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .tint(Color.prairieBackground)
                }
            }
    }

    func prairieInputChrome(isFocused: Bool) -> some View {
        self
            .background(PrairieInputBackground(isFocused: isFocused))
            .scaleEffect(isFocused ? 1.02 : 1.0)
            .shadow(
                color: isFocused ? Color.prairieOnSurface.opacity(0.22) : .clear,
                radius: isFocused ? 18 : 0,
                y: 0
            )
            // On tvOS the system paints a bright white platter under the
            // TextField when it gains focus, which completely hides our dark
            // fill + placeholder. Suppressing it lets PrairieInputBackground
            // carry focus via the fill/stroke change instead.
            #if os(tvOS)
            .focusEffectDisabled()
            #endif
            .animation(PrairieTheme.springAnimation, value: isFocused)
    }
}

// MARK: - Prairie Text Field Style

private struct PrairieInputBackground: View {
    let isFocused: Bool

    var body: some View {
        // At-rest stroke bumped to 22% so the field boundary reads clearly
        // against pure black auth canvases. `prairieOutline` (12%) is
        // tuned for dividers and was too faint here.
        let strokeColor: Color = isFocused ? .prairieOnSurface : Color.white.opacity(0.22)
        let strokeWidth: CGFloat = isFocused ? 3 : 1.5
        // Slightly elevated fill gives the field a visible silhouette on
        // pure-black backgrounds without washing it into the focus
        // platter when tvOS lights the field up.
        let fillColor: Color = .prairieSurfaceElevated

        RoundedRectangle(cornerRadius: PrairieTheme.cornerRadius)
            .fill(fillColor)
            .overlay(
                RoundedRectangle(cornerRadius: PrairieTheme.cornerRadius)
                    .stroke(strokeColor, lineWidth: strokeWidth)
            )
    }
}

/// Dark-themed text field with rounded surface background.
struct PrairieTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        PrairieTextFieldBody(configuration: configuration)
    }
}

private struct PrairieTextFieldBody<Label: View>: View {
    let configuration: TextField<Label>
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration
            .font(.prairieBody)
            // tvOS renders an unavoidable bright-white focus platter under
            // any focused TextField (`.focusEffectDisabled()` doesn't
            // suppress it for text fields the way it does for Buttons).
            // Rather than fight the platform, flip the text color to dark
            // on focus so the typed value reads black-on-white instead of
            // white-on-white.
            .foregroundStyle(textColor)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .prairieInputChrome(isFocused: isFocused)
            .tint(isFocused ? .prairieBackground : .prairieOnSurface)
    }

    private var textColor: Color {
        #if os(tvOS)
        isFocused ? .prairieBackground : .prairieOnSurface
        #else
        .prairieOnSurface
        #endif
    }
}
