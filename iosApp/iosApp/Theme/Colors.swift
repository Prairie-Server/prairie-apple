import SwiftUI

extension Color {
    // MARK: - Core Palette (Prairie Dusk)
    //
    // Mirrors prairie-server Phase 3 / prairie-smarttv tokens:
    // deep slate surfaces + amber wheat accent (#e0a84a).

    /// Deep slate background (#141820)
    static let prairieBackground = Color(hex: "#141820")

    /// Elevated surface (#1c222c)
    static let prairieSurface = Color(hex: "#1C222C")

    /// Surface variant for containers (#0e1116 sidebar tone)
    static let prairieSurfaceVariant = Color(hex: "#0E1116")

    /// Surface for elevated containers (#222B38)
    static let prairieSurfaceElevated = Color(hex: "#222B38")

    /// Primary interactive / brand accent — amber wheat
    static let prairiePrimary = Color(hex: "#E0A84A")

    /// Kept for backwards compat — same as primary
    static let prairiePrimaryLight = Color(hex: "#E0A84A")

    /// Primary text color (#F2EEE6)
    static let prairieOnSurface = Color(hex: "#F2EEE6")

    /// Accent for enabled control states (toggles, prominent buttons).
    static let prairieAccent = Color(hex: "#E0A84A")

    // MARK: - Theatre Glass Settings tokens

    /// Deep theatre canvas behind all native Settings surfaces (#060608).
    static let prairieSettingsCanvas = Color(hex: "#060608")

    /// Single-layer dark translucent glass group fill (white @ 4.5%).
    static let prairieSettingsGlass = Color.white.opacity(0.045)

    /// Crisp outer border of a Theatre Glass group (white @ 6.8%).
    static let prairieSettingsGlassBorder = Color.white.opacity(0.068)

    /// 1px top specular highlight hairline on Theatre Glass groups (white @ 9%).
    static let prairieSettingsGlassSpecular = Color.white.opacity(0.09)

    /// Hairline internal divider between rows inside a glass group (white @ 6%).
    static let prairieSettingsDivider = Color.white.opacity(0.06)

    /// Primary ink on Theatre Glass surfaces (#F4F4F7).
    static let prairieSettingsTextPrimary = Color(hex: "#F4F4F7")

    /// Secondary ink on Theatre Glass surfaces (#F4F4F7 @ 76%).
    static let prairieSettingsTextSecondary = Color(hex: "#F4F4F7").opacity(0.76)

    /// Tertiary caption ink on Theatre Glass surfaces (#F4F4F7 @ 68%).
    static let prairieSettingsTextTertiary = Color(hex: "#F4F4F7").opacity(0.68)

    /// Neutral off-state switch track on dark glass (white @ 15%).
    static let prairieSettingsSwitchOff = Color.white.opacity(0.15)

    /// Destructive action ink on Theatre Glass surfaces (#FF453A).
    static let prairieSettingsDanger = Color(hex: "#FF453A")

    /// Brand accent for wordmark / first-run moments (same amber as dusk primary).
    static let prairieBrandOrange = Color(hex: "#E0A84A")

    /// Muted/secondary text (#9AA3B2)
    static let prairieSecondaryText = Color(hex: "#9AA3B2")

    /// Track of an on switch. Prairie keeps its amber accent on switches
    /// (upstream uses the system green because its palette is monochrome).
    static let prairieSwitchOn = Color.prairieAccent

    /// Row background of an inset-grouped list, shared by Settings and
    /// Downloads — Prairie's elevated slate surface.
    static let prairieGroupedCell = Color(hex: "#1C222C")

    /// Fill behind Settings row icons.
    static let prairieIconTile = Color(hex: "#222B38")

    /// Deep blue field behind the mark on the app icon.
    static let prairieIconField = Color(hex: "#010D9F")

    /// Storage-breakdown series color (Prairie sky).
    static let prairieBrandBlue = Color(hex: "#38BDF8")

    /// Storage-breakdown movies color (Prairie rose).
    static let prairieBrandRed = Color(hex: "#FB7185")

    /// Quietest label/caption ink — primary at 45% opacity.
    static let prairieTertiaryText = prairieOnSurface.opacity(0.45)

    /// Destructive/error container fill (#B00020)
    static let prairieError = Color(hex: "#B00020")

    /// Focused destructive fill on Apple TV (#D22F3F)
    static let prairieErrorFocused = Color(hex: "#D22F3F")

    static let prairieSuccess = Color.green

    /// Canonical emerald watched checkmark badge shared across all card types.
    static let prairieWatchedBadge = Color(.sRGB, red: 0, green: 0.737, blue: 0.49)

    /// Warning amber (ratings stars)
    static let prairieWarning = Color(hex: "#FFC107")

    /// Informational status tint (subtitle sync, notices).
    static let prairieInfoInk = requestSky

    // MARK: - Skyline chrome (guide §4)

    /// Selected-but-unfocused tab/pill capsule fill — warm ink @ 14%
    static let prairieChromeSelectedFill = Color.prairieOnSurface.opacity(0.14)

    /// Inner border of the selected capsule
    static let prairieChromeSelectedBorder = Color.prairieOnSurface.opacity(0.10)

    /// Resting pill/chip fill
    static let prairieChromeRestingFill = Color.prairieOnSurface.opacity(0.07)

    /// Hairline border on resting pills/chips
    static let prairieChromeRestingBorder = Color.prairieOnSurface.opacity(0.09)

    /// Anchored dropdown panel fill
    static let prairieGlassStrong = Color(hex: "#1C222C").opacity(0.92)

    /// Shelf/base dropdown fill
    static let prairieGlassRegular = Color(hex: "#141820").opacity(0.72)

    /// Page scrim behind anchored dropdowns
    static let prairieDropdownScrim = Color(hex: "#141820").opacity(0.72)

    // MARK: - Request status dots

    /// Pending — amber.
    static let requestAmber = Color(hex: "#F59E0B")

    /// Approved / queued / downloading — sky.
    static let requestSky = Color(hex: "#38BDF8")

    /// Completed / in library — emerald.
    static let requestEmerald = Color(hex: "#34D399")

    /// Declined / failed — rose.
    static let requestRose = Color(hex: "#FB7185")

    // MARK: - Semantic Aliases

    /// Outline/border color
    static let prairieOutline = Color.prairieOnSurface.opacity(0.12)

    /// Overlay for sheets and modals
    static let prairieOverlay = Color(hex: "#141820").opacity(0.72)

    /// Divider/separator line color
    static let prairieDivider = Color.prairieOnSurface.opacity(0.12)

    static let prairieDisabled = Color(hex: "#4B5563")

    // MARK: - First-run status

    /// Error text and outlines on first-run surfaces.
    static let prairieErrorInk = Color(hex: "#FF6961")

    /// Attention status (unreachable server, setup needs a look).
    static let prairieStatusWarning = Color(hex: "#F4C869")

    /// Live/OK status; the same green as `prairieSwitchOn`.
    static let prairieStatusLive = prairieSwitchOn

    /// Text-field caret tint.
    static let prairieFieldTint = Color(hex: "#0A84FF")

    // MARK: - Personal rating

    /// The viewer's own rating: filled stars, the nudge outline and the
    /// Undo button. The one accent the title page allows.
    static let prairieRatingStar = Color(hex: "#F5C24B")

    /// Unfilled stars in a rating track.
    static let prairieRatingStarOutline = Color(hex: "#8B8F99")

    /// Dark glyph ink placed over bright pills (rating Done, focused buttons).
    static let prairieDarkInk = Color(hex: "#0B0D12")

    /// Fallback hero backdrop tint when artwork has not loaded yet.
    static let prairieDefaultHeroTint = Color(red: 0.04, green: 0.12, blue: 0.14)

    /// Base dark charcoal behind missing-artwork placeholders.
    static let prairieArtworkPlaceholder = Color(hex: "#16171C")

    #if os(macOS)
    /// Mac page canvas: one flat charcoal behind every signed-in page.
    static let prairiePageCanvas = Color(hex: "#1A1A1C")
    #else
    /// Signed-in iOS page canvas behind `PrairiePageBackdrop`'s washes.
    static let prairiePageCanvas = Color(hex: "#111111")
    #endif
}
