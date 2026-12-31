import Foundation

/// Settings-contract tracing normally shares the app's session coordinator.
/// The FFmpeg-free networking host only needs the trace hook.
@MainActor
final class SessionConfiguration {
    static let shared = SessionConfiguration()
    var generation: UInt64 = 0
    var owner: HTTPRequestIdentity?

    struct Layout {
        var requests: Bool?
        var shuffle: [String]?
        var metadataSettings: Bool?
        var collectionGroups: Bool?
        var ratings: Set<String>?
        var downloads: DownloadCapability.Access?
        var subtitleSearch: Bool?
        var themeSettings: Bool?
        var watchParty: Bool?
        var advisorySettings: Bool?
    }
    var layout = Layout()

    func record(_ change: (inout Layout) -> Void) { change(&layout) }
    func seed() {}

    nonisolated static func trace(_ event: String) { _ = event }

    func invalidateSettings(
        keys: Set<SettingKey> = [],
        afterGap: Bool = false,
        accessChanged: Bool = false
    ) {
        _ = (keys, afterGap, accessChanged)
    }
}

/// The networking host excludes the SwiftUI preset catalog. API tests still
/// need PrairieAPI's fallback symbol when the server catalog is unavailable.
extension ProfileAvatarCatalog {
    static var legacyCategories: [Category] { [] }
}

extension Notification.Name {
    static let prairieSessionExpired = Notification.Name("prairieSessionExpired")
    static let prairieProfileVerificationRequired = Notification.Name("prairieProfileVerificationRequired")
    static let temporaryRemoteAuthExpired = Notification.Name("temporaryRemoteAuthExpired")
}

/// Minimal stand-ins for app types that gated Networking code references but
/// that would otherwise pull PrairieAPI / Diagnostics / player UI into the
/// FFmpeg-free CI host. Full Prairie.app keeps the real implementations.

final class AuthService: @unchecked Sendable {
    static let shared = AuthService()

    enum SignOutAuthorization: Equatable, Sendable {
        case allowed(account: RefreshAccountIdentity?)
        case refused
    }

    var isLoggedIn: Bool = false
    var profileId: String? { nil }

    func clearCachesForServerChange() async {}

    func getProfiles() async throws -> [UserProfile] { [] }

    /// `DirectConnections.Environment.live` learns a missing server or account
    /// ID through these. The host's tests inject their own environment.
    func refreshVerifiedServerId(for server: ServerEntry) async {}
    func currentAccount() async throws -> APIv2Account { throw CancellationError() }

    func resolveActiveProfileForSession(
        holding transitionLease: HTTPIdentityTransitionLease
    ) async -> Bool { false }

    static func signOutAuthorization(
        activeServerId: String?,
        capturedAuth: CapturedOrdinaryRequestAuth?
    ) -> SignOutAuthorization {
        if capturedAuth?.credentialOwner == .temporary {
            return .refused
        }
        guard let activeServerId, !activeServerId.isEmpty else {
            return .allowed(account: capturedAuth?.account)
        }
        guard let capturedAuth else {
            return .allowed(account: nil)
        }
        guard capturedAuth.credentialOwner == .persistentServer(
            serverId: activeServerId
        ), capturedAuth.account.serverId == activeServerId else {
            return .refused
        }
        return .allowed(account: capturedAuth.account)
    }
}

actor DiagnosticsCoordinator {
    static let shared = DiagnosticsCoordinator()

    nonisolated static func activeProfileWillChange() {}
    nonisolated static func activeProfileDidChange() {}

    @discardableResult
    func purgeDiagnosticsForCurrentBinding() async -> Bool { false }

    func purgeDiagnosticsForServerRegistryID(_ serverId: String) async {}

    // Test hooks ServerIdentityMatchingTests drives. The stand-in never
    // evaluates the capture gate, so the evaluation count stays 0.
    nonisolated(unsafe) private static var breadcrumbDecisionInEffect = false

    nonisolated static func installBreadcrumbDecisionInEffectForTests(_ inEffect: Bool) {
        breadcrumbDecisionInEffect = inEffect
    }

    nonisolated static var breadcrumbDecisionInEffectForTests: Bool { breadcrumbDecisionInEffect }

    nonisolated static var captureGateAuthoritativeEvaluationCountForTests: Int { 0 }

    nonisolated static func resetCaptureGateCacheForTests() {}
}

@MainActor
final class AICapabilities {
    static let shared = AICapabilities()
    func reset() {}
}

/// PrairieAPI-backed probe; real type is excluded from the FFmpeg-free host
/// the same way ``AICapabilities`` is. ServerRegistry / PrairieAPI only need
/// reset/refresh/requestQuery.
final class ImageSizeCapability: @unchecked Sendable {
    static let shared = ImageSizeCapability()
    var requestQuery: [String: String] { [:] }
    func requestQueryForImageRequest(_ surface: ArtworkSurface, slotWidthsOnly: Bool = false) async -> [String: String] { [:] }
    func reset() {}
    func refresh(retryFailed: Bool = true) async {}
}

/// The API v2 sync removed SubtitleProvidersStatus; nothing in the host calls
/// PrairieAI any more, so the stand-in only has to exist.
actor PrairieAI {
    static let shared = PrairieAI()
}

/// Feature-store refresher; excluded from the host like ``RequestsFeatureStore``.
@MainActor
@Observable
final class SubtitleProvidersStore {
    static let shared = SubtitleProvidersStore()
    private(set) var isAvailable = true
    func reset() { isAvailable = true }
    func refresh() async {}
}

@MainActor
final class RequestsFeatureStore {
    static let shared = RequestsFeatureStore()
    var allowRequests = true
    func permits(_ request: HTTPRequestIdentity) -> Bool {
        _ = request
        return allowRequests
    }
    func reset() { allowRequests = true }
    func refresh() async {}
}

@MainActor
final class PrairieLiveTVFeatureStore {
    static let shared = PrairieLiveTVFeatureStore()
    func reset() {}
    func refresh() async {}
}

@MainActor
final class RequestsEventBus {
    static let shared = RequestsEventBus()
    func reset() {}
}

enum DiagLog {
    static func registerSensitiveHost(_ host: String) {}
}

@MainActor
@Observable
final class ConnectionMonitor {
    static let shared = ConnectionMonitor()

    enum ServerStatus {
        case unknown
        case reachable
        case unreachable
    }

    private(set) var isDeviceOnline = true
    private(set) var serverStatus: ServerStatus = .unknown

    var isServerReachable: Bool { isDeviceOnline && serverStatus != .unreachable }
    var isOffline: Bool { !isDeviceOnline || serverStatus == .unreachable }

    /// CI stand-in: the update-required verdict never fires in Networking tests.
    nonisolated static func readServerUpdateRequired() async -> Bool { false }

    func noteServerResponded() {
        serverStatus = .reachable
    }

    func noteServerUnreachable() {
        serverStatus = .unreachable
    }

    /// The real monitor asks the server's health route before it decides; the
    /// host never probes, so a failed request changes nothing.
    func noteRequestFailed() async {}

    /// Same route as the real monitor; HTTPClient treats it as unauthenticated.
    nonisolated static let healthPath = "/api/v1/health"

    /// API v2 contract gate. The host never probes, so no server is flagged.
    var isServerUpdateRequired: Bool { false }

    func noteContractProbe(_ result: APIv2ProbeResult, serverId: String) {}
}

/// Referenced by AIModels helpers; real type lives under player subtitles.
struct SidecarSubtitleDescriptor: Hashable {
    var index: Int
    var language: String?
    var codec: String?
    var label: String?
    var source: String
    var forced: Bool
    var url: URL
}

enum SubtitleAIController {
    static func trackKey(for jobId: String) -> String { "ai-\(jobId)" }
}

enum LiveTVChannelListViewModel {
    /// Copied from the production ViewModel helper so LiveTV model tests keep
    /// exercising program schedule math without pulling SwiftUI list code.
    /// Uses the top-level `LiveTVNowNext` from `LiveTVModels.swift`.
    nonisolated static func nowNextMap(
        programs: [PrairieLiveTVProgram],
        at now: Date
    ) -> [String: LiveTVNowNext] {
        var grouped: [String: [PrairieLiveTVProgram]] = [:]
        for program in programs {
            grouped[program.channelId, default: []].append(program)
        }
        var result: [String: LiveTVNowNext] = [:]
        for (channelId, list) in grouped {
            let sorted = list.sorted { $0.start < $1.start }
            let current = sorted.first { $0.start <= now && now < $0.stop }
            let upcoming: PrairieLiveTVProgram?
            if let current {
                upcoming = sorted.first { $0.start >= current.stop }
            } else {
                upcoming = sorted.first { $0.start > now }
            }
            result[channelId] = LiveTVNowNext(now: current, next: upcoming)
        }
        return result
    }

    /// Guide rows omit programmes that have already ended (`stop <= date`).
    nonisolated static func activeOrUpcomingPrograms(
        _ programs: [PrairieLiveTVProgram],
        channelId: String,
        at date: Date
    ) -> [PrairieLiveTVProgram] {
        programs
            .filter { $0.channelId == channelId && $0.stop > date }
            .sorted { $0.start < $1.start }
    }
}


/// ServerRegistry leaves the active watch party on a server switch; the real
/// session pulls sockets and the player adapter.
@MainActor
final class WatchPartySession {
    static let shared = WatchPartySession()
    func leave(forgetRecent: Bool) {}
    func refreshCapabilities() async {}
}

/// Mirrors the real type in PlaybackSessionBridge.swift, which pulls the
/// player stack. APIv2PlaybackModels maps terminal server failures onto it.
struct PlaybackV3TerminalFailure: LocalizedError, Equatable {
    let reason: String
    let message: String
    let retryable: Bool
    var displayMessage: String? = nil

    var errorDescription: String? { displayMessage ?? message }
}

/// Only the destination CalendarModels builds; the full Route enum pulls
/// browse filters and player seeds into the host.
enum Route: Hashable {
    case itemDetail(contentId: String, seriesContext: SeriesDetailContext? = nil)
}

/// ServerRegistry resets the on-view card translations on a server switch; the
/// real store drives the AI coordinator from the Home UI.
@MainActor
final class CardDescriptionTranslation {
    static let shared = CardDescriptionTranslation()
    func reset() {}
}

/// DownloadModels matches legacy transfers by this key. The real delegate owns
/// the background URLSession; the key derivation is copied verbatim.
final class DownloadSessionDelegate {
    static func legacyTransferKey(_ url: URL?) -> String? {
        guard APIv2Client.isDownloadFileURL(url), let url,
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let scheme = parts.scheme?.lowercased(), let host = parts.host?.lowercased() else { return nil }
        let port = parts.port ?? (scheme == "https" ? 443 : 80)
        return "\(scheme)://\(host):\(port)\(parts.percentEncodedPath)"
    }
}

/// HiddenLibraryPreference defaults its request identity to the seek-interval
/// store's; the real store is player UI state. The host has no signed-in
/// profile (`AuthService.profileId` is nil), so there is no active identity.
@MainActor
final class SeekIntervalPreferences {
    static func activeRequestIdentity() -> HTTPRequestIdentity? { nil }

    /// Same prefix as the real store; AccountLocalData adopts and purges it.
    nonisolated static let cachePrefix = "prairie.seekIntervals"
}

/// The real enum (Screens/Auth/NetworkSignIn.swift) also drives the sign-in
/// UI; the v2 client and models only need the API path, copied verbatim.
enum NetworkSignIn {
    static func apiPath(of provider: APIv2AuthProvider) -> String? {
        guard provider.isNetwork else { return nil }
        return ServerAuthPath.relative(provider.networkSignInPath, suffix: ServerAuthPath.networkSignIn,
                                       allowsQuery: false)?.apiPath
    }
}

/// WatchPartySocket joins the server's deployment path with this; the real
/// policy (WatchParty/WatchPartyLobbyState.swift) pulls episode spoiler UI.
enum WatchPartyLobbyPolicy {
    static func basePath(_ percentEncodedPath: String) -> String {
        percentEncodedPath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            .split(separator: "/").reduce("") { $0 + "/" + $1 }
    }
}

/// The real type pulls AVFoundation, PlayerSettings and HDR probing; the host
/// only compiles `SubtitleAutoResolver.needsBurnIn`, which needs these two.
enum ApplePlaybackV3Capabilities {
    static func normalizedSubtitleCodec(_ codec: String) -> String { codec.lowercased() }
    static func nativeEmbeddedSubtitleCapabilities(containers: [String]) -> [PlaybackV3NativeEmbeddedSubtitleCapability] { [] }
}

/// LocalRouteController tells the speed scheduler when the route changes; the
/// real scheduler (Screens/Player/BandwidthProbeScheduler.swift) pulls the
/// network-quality monitor and player settings into the host.
@MainActor
final class BandwidthProbeScheduler {
    static let shared = BandwidthProbeScheduler()
    let network = BandwidthProbeNetwork.offline
    func localRouteChanged() {}
}

/// Direct connections file what they learn under this key; the real type also
/// describes the interface and its metering.
struct BandwidthProbeNetwork: Equatable, Sendable {
    let key: String

    static let offline = BandwidthProbeNetwork(key: "none")
}

/// `APIv2CatalogQuery.sectionItems` reads a section page's target; the real
/// type sits beside the full Route enum (Navigation/Route.swift), which this
/// host stubs above.
struct SectionCatalogTarget: Hashable {
    enum Scope: Hashable {
        case home
        case library(Int)
    }

    let scope: Scope
    let sectionId: String
    let title: String
}

/// ServerRegistry activates the per-account download scope and
/// TrackSelectionPersistence records offline track-pref writes; the real
/// manager (Downloads/DownloadManager.swift) pulls AVFoundation and the
/// download session into the host.
@MainActor
final class DownloadManager {
    static let shared = DownloadManager()

    @discardableResult
    func activateScopeIfNeeded() async -> Bool { false }

    func noteTrackPrefWrite<Body: TrackPrefBody>(
        _ body: Body?,
        key: String,
        in ledger: WritableKeyPath<TrackPrefsStore, TrackPrefLedger<Body>>,
        auth: CapturedOrdinaryRequestAuth,
        sentAt: Date,
        stored: Bool,
        serverDate: Date?
    ) {}
}

/// ServerMerge folds duplicate servers' download folders together; the real
/// store lives in Downloads/DownloadStore.swift. Like the real merge, a scope
/// whose source or target has no store merges its files as they are. Scopes
/// where both have a store need the real record merge, which the host leaves
/// out, so they report failure and stay in place, as an unreadable store does.
actor DownloadStore {
    nonisolated static func mergeScopes(_ scopes: [URL], into destination: URL) -> Bool {
        let fm = FileManager.default
        var complete = true
        for scope in scopes {
            let target = destination.appendingPathComponent(scope.lastPathComponent, isDirectory: true)
            let sourceStore = scope.appendingPathComponent(DownloadFilePaths.storeFileName, isDirectory: false)
            let targetStore = target.appendingPathComponent(DownloadFilePaths.storeFileName, isDirectory: false)
            if fm.fileExists(atPath: sourceStore.path), fm.fileExists(atPath: targetStore.path) {
                complete = false
            } else if !DownloadFilePaths.merge(scope, into: target) {
                complete = false
            }
        }
        return complete
    }
}

/// AccountLocalData and ServerMerge clear or move per-account player
/// settings; the real class (Screens/Player/PlayerSettings.swift) is SwiftUI
/// and AVFoundation.
final class PlayerSettings {
    static func purgeLocalData(
        localAccountId: String,
        serverId: String,
        includingLegacy: Bool,
        defaults: UserDefaults = .standard
    ) {}

    static func moveLocalData(
        fromServerURL: String,
        toServerURL: String,
        accounts: Set<String>,
        legacyTarget: String?,
        defaults: UserDefaults = .standard
    ) {}
}

/// CurrentProfileStore checks the decoded-image cache before refetching an
/// avatar; the real cache (Components/Images) needs the platform image stack.
enum PosterImageCache {
    static func cachedVariant(of url: URL, for pixelSize: CGSize) -> (image: AnyObject, isSufficient: Bool)? { nil }
}

/// CurrentProfileStore resolves the avatar URL; copied from
/// Screens/Profiles/ProfileTile.swift, whose views stay out of the host.
enum ProfileAvatarResolver {
    static func serverResolvedImageURL(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return nil
        }

        let lowercased = trimmed.lowercased()

        // The Nuke pipeline registers no SVG decoder. Legacy presets use an
        // `.svg` extension, while DiceBear uses an `/svg` format path.
        // Decline both and let the caller's raw-ref fallback build a PNG URL.
        // Uploaded avatars are WebP and continue through this path.
        let pathOnly = lowercased.split(separator: "?", maxSplits: 1)[0]
        if pathOnly.hasSuffix(".svg") || pathOnly.hasSuffix("/svg") { return nil }

        if lowercased.hasPrefix("http://")
            || lowercased.hasPrefix("https://")
            || lowercased.hasPrefix("data:image/")
            || lowercased.hasPrefix("file://") {
            return trimmed
        }

        guard trimmed.hasPrefix("/") else { return nil }
        let serverURL = ServerRegistry.shared.activeServerUrl
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !serverURL.isEmpty else { return nil }
        return serverURL + trimmed
    }
}

/// ArtworkSurface sizes the macOS hero; the real theme is SwiftUI.
enum PrairieTheme {
    static let macSidebarMinWidth: CGFloat = 240
    static func macHeroHeight(forWindowHeight windowHeight: CGFloat) -> CGFloat {
        min(760, max(380, windowHeight * 0.66))
    }
}

/// The Live TV stores drive the player and guide UI; HomeWatchStateRealtime
/// and ServerRegistry only need these two calls.
@MainActor
final class LiveTVFeatureStore {
    static let shared = LiveTVFeatureStore()
    func refresh() async {}
}

enum LiveTVStore {
    static func retiringStream<Result: Sendable>(
        of tokenStore: TokenStore, before change: @Sendable () async throws -> Result
    ) async rethrows -> Result {
        try await change()
    }
}

// Copied from Screens/Detail/EpisodeGaps.swift and SeasonGaps.swift, whose
// stores pull in the Requests screens. PrairieAPI and APIv2Client return
// these values.

/// What the server offers of upcoming and missing episodes and seasons.
struct UnavailableEpisodesSupport: Equatable {
    /// It lists a season's fileless episodes and answers season request states.
    var episodes: Bool
    /// It also lists a series' fileless seasons.
    var seasons: Bool

    static let unavailable = Self(episodes: false, seasons: false)
    static let episodesOnly = Self(episodes: true, seasons: false)
    static let all = Self(episodes: true, seasons: true)
}

/// A season's request state and the owner it was read for. Its offer is
/// sent for that owner only.
struct EpisodeGapSeasonRead {
    let answer: EpisodeGapSeasonRequest
    let receivedAt = ContinuousClock.now
    let owner: CapturedOrdinaryRequestAuth
    /// The season response has no request ID. Never attribute a recovered
    /// follow to a title request that appeared after this read started.
    var cachedRequestId: String? = nil
}

/// A season's request state as the server reads it: what its missing
/// cards offer, and the createRequest body that requests exactly it.
struct EpisodeGapSeasonRequest: Decodable, Equatable {
    enum State: String, FallbackDecodable {
        case requestable
        case requested
        case none

        static var fallback: Self { .none }
    }

    let state: State
    let seasonNumber: Int
    /// Present only when `state` is requestable.
    let request: CreateRequestInput?
    /// Set when `state` is requested. Older servers leave them out.
    var requestedByViewer: Bool? = nil
    var following: Bool? = nil
    var tmdbId: Int? = nil

    /// The title to follow when someone else requested the season. An
    /// answer that does not say who requested it reads as the viewer's own.
    var followableTmdbId: Int? {
        state == .requested && requestedByViewer == false ? tmdbId : nil
    }
}

/// A season of the series that no library has a file for.
struct UnavailableSeason: Decodable, Hashable, Identifiable {
    enum State: String, FallbackDecodable {
        /// At least one episode aired before today.
        case missing
        /// Every dated episode airs today or later.
        case upcoming
        case unknown

        static var fallback: Self { .unknown }
    }

    let contentId: String
    let seasonNumber: Int
    var title: String? = nil
    @ArtworkURL var posterUrl: String? = nil
    var posterThumbhash: String? = nil
    let state: State
    /// `YYYY-MM-DD`, the first of its dated episodes.
    var firstAirDate: String? = nil
    var airedEpisodeCount = 0

    var id: String { contentId }

    private enum CodingKeys: String, CodingKey {
        case contentId, seasonNumber, title, posterUrl, posterThumbhash, state, firstAirDate, airedEpisodeCount
    }
}
