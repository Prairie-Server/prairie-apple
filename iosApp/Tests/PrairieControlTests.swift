import Network
import XCTest
@testable import Prairie

final class PrairieControlTests: XCTestCase {
    func testGenericAppleTVUsesBonjourNameAndTracksRenames() throws {
        let type = PrairieControlProtocol.serviceType
        func target(_ instance: String) throws -> PrairieControlTarget {
            try XCTUnwrap(PrairieControlBrowser.makeTarget(
                txt: ["id": "tv", "name": "Apple TV", "server": "home"],
                endpoint: .service(name: instance, type: type, domain: "local.", interface: nil),
                serviceType: type
            ))
        }
        let den = try target("Den")
        XCTAssertEqual(den.name, "Apple TV")
        XCTAssertEqual(den.pickerTitle, "Den")
        XCTAssertEqual(den.deviceLabel, "Apple TV")
        let renamed = try target("Bedroom")
        XCTAssertEqual(den.id, renamed.id)
        XCTAssertNotEqual(den, renamed)
        let generic = try target("Apple TV")
        XCTAssertEqual(generic.name, "Apple TV")
        XCTAssertNil(generic.deviceLabel)
    }

    func testDuplicateTVNamesGetDistinctShortSuffixes() {
        let targets = ["a1234", "b1234", "c5678"].map {
            PrairieControlTarget(id: $0, name: "Den", endpoint: .hostPort(host: "localhost", port: 1234),
                              serverId: "home", serverName: nil, protocolVersion: 2)
        }
        XCTAssertNil(targets[0].distinguishingSuffix(in: [targets[0]]))
        XCTAssertEqual(targets.compactMap { $0.distinguishingSuffix(in: targets) }, ["a1234", "b1234", "5678"])
    }

    func testNamedTVKeepsFriendlyNameOverOpaqueServiceInstance() throws {
        let type = PrairieControlProtocol.serviceType
        let target = try XCTUnwrap(PrairieControlBrowser.makeTarget(
            txt: ["name": "Den TV", "server": "home"],
            endpoint: .service(name: "PrairieCast-12345678", type: type, domain: "local.", interface: nil),
            serviceType: type
        ))
        XCTAssertEqual(target.pickerTitle, "Den TV")
        XCTAssertNil(target.deviceLabel)
    }

    private func roundTrip(_ message: PrairieControlMessage) throws -> PrairieControlMessage {
        let data = try JSONEncoder().encode(message)
        return try JSONDecoder().decode(PrairieControlMessage.self, from: data)
    }

    func testPingPongRoundTrip() throws {
        XCTAssertEqual(try roundTrip(.ping), .ping)
        XCTAssertEqual(try roundTrip(.pong), .pong)
    }

    func testProtocolNegotiatesHighestCommonVersion() {
        XCTAssertEqual(PrairieControlProtocol.negotiatedVersion(with: [1]), 1)
        XCTAssertEqual(PrairieControlProtocol.negotiatedVersion(with: [1, 2]), 2)
        XCTAssertNil(PrairieControlProtocol.negotiatedVersion(with: [3]))
    }

    /// The phone approves only the request the TV challenged with: same
    /// match code, opened for remote playback, ending in a temporary session.
    /// A full device sign-in with the same code is never approved here.
    @MainActor func testHandoffApprovesOnlyATemporaryRemotePlaybackRequest() {
        let challenge = PrairieControlHandoffChallenge(requestId: "request-1", userCode: "ABCD-1234",
            matchCode: "42", expiresAt: "2026-01-02T03:14:05Z")
        func lookup(match: String = "42", purpose: String = "remote_playback", temporary: Bool = true) -> DeviceLookupResponse {
            DeviceLookupResponse(matchCode: match, deviceName: "TV", devicePlatform: "tvos", status: "pending",
                clientPurpose: purpose, temporary: temporary)
        }
        XCTAssertTrue(PrairieControlClient.isRemotePlaybackHandoff(lookup(), answering: challenge))
        XCTAssertFalse(PrairieControlClient.isRemotePlaybackHandoff(lookup(match: "43"), answering: challenge))
        XCTAssertFalse(PrairieControlClient.isRemotePlaybackHandoff(lookup(purpose: "device_login"), answering: challenge))
        XCTAssertFalse(PrairieControlClient.isRemotePlaybackHandoff(lookup(temporary: false), answering: challenge))
    }

    func testHandoffOfferDecodesWithoutDisplayMetadata() throws {
        let data = Data(
            #"{"type":"handoff_offer","v":2,"handoffOffer":{"requestId":"request-1","serverId":"server-1","serverURL":"https://prairie.example","profileId":"profile-1"}}"#
                .utf8
        )
        guard case .handoffOffer(let offer) = try JSONDecoder().decode(PrairieControlMessage.self, from: data) else {
            return XCTFail("Expected a handoff offer")
        }
        XCTAssertNil(offer.serverName)
        XCTAssertNil(offer.profileName)
    }

    func testHandoffOfferCarriesIdentityAndEndpointsOptionally() throws {
        let offer = PrairieControlHandoffOffer(
            requestId: "request-1",
            serverId: "server-1",
            serverURL: "https://prairie.overlay.example",
            serverName: "Home",
            profileId: "profile-1",
            profileName: "Alex",
            serverIdentity: "96c1bd08-b839-4d47-980e-57d4e7a44cfa",
            serverEndpoints: [
                ServerEndpoint(url: "https://prairie.example", kind: .public),
                ServerEndpoint(url: "https://prairie.overlay.example", kind: .provider, provider: "tailscale", displayName: "Tailscale"),
            ]
        )
        XCTAssertEqual(try roundTrip(.handoffOffer(offer)), .handoffOffer(offer))

        let hello = PrairieControlHello(
            role: .tv, deviceName: "TV", deviceId: "tv-1", serverId: "server-1", serverName: "Home",
            supportedVersions: [1, 2], serverIdentity: "96c1bd08-b839-4d47-980e-57d4e7a44cfa"
        )
        XCTAssertEqual(try roundTrip(.hello(hello)), .hello(hello))

        // The keys stay off the wire when unset, so a v2 peer that predates
        // them never sees an unexpected value.
        let legacyOffer = PrairieControlHandoffOffer(
            requestId: "r", serverId: "s", serverURL: "https://prairie.example",
            serverName: nil, profileId: "p", profileName: nil
        )
        let data = try JSONEncoder().encode(PrairieControlMessage.handoffOffer(legacyOffer))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let body = try XCTUnwrap(json["handoffOffer"] as? [String: Any])
        XCTAssertNil(body["serverIdentity"])
        XCTAssertNil(body["serverEndpoints"])
    }

    func testServerIdentityMatchesURLCapitalizationAcrossDevices() {
        let phone = ServerRegistry.serverId(for: "https://Media.Example.test")
        let tv = ServerRegistry.serverId(for: "HTTPS://media.example.test/")

        XCTAssertNotEqual(phone, tv, "persisted registry keys remain unchanged")
        XCTAssertTrue(ServerRegistry.serverIdsMatch(phone, tv))
    }

    func testServerIdentityMatchesDefaultPortsButNotDifferentOrigins() {
        let canonical = ServerRegistry.serverId(for: "https://media.example.test/library")
        let explicitDefault = ServerRegistry.serverId(for: "https://MEDIA.example.test:443/library/")
        let otherPort = ServerRegistry.serverId(for: "https://media.example.test:8443/library")
        let otherScheme = ServerRegistry.serverId(for: "http://media.example.test/library")
        let pathCase = ServerRegistry.serverId(for: "https://media.example.test/Library")

        XCTAssertTrue(ServerRegistry.serverIdsMatch(canonical, explicitDefault))
        XCTAssertFalse(ServerRegistry.serverIdsMatch(canonical, otherPort))
        XCTAssertFalse(ServerRegistry.serverIdsMatch(canonical, otherScheme))
        XCTAssertFalse(ServerRegistry.serverIdsMatch(canonical, pathCase))
    }

    func testServerIdentityDecoderRequiresAValidRoundTrippingHTTPURL() {
        let original = "https://Média.example.test:443/prairie?mode=A#top"
        let serverId = ServerRegistry.serverId(for: original)

        XCTAssertEqual(ServerRegistry.url(forServerId: serverId), original)
        XCTAssertNil(ServerRegistry.url(forServerId: "not-a-registry-id"))
        XCTAssertNil(ServerRegistry.url(forServerId: ServerRegistry.serverId(for: "file:///tmp/prairie")))
        XCTAssertFalse(ServerRegistry.serverIdsMatch(nil, serverId))
        XCTAssertTrue(ServerRegistry.serverIdsMatch("future-format", "future-format"))
        XCTAssertFalse(ServerRegistry.serverIdsMatch("future-format-a", "future-format-b"))
    }
}

extension PrairieControlTests {
    @MainActor func testSeekAndPauseDoNotFollowTheNextTitleOrReload() {
        let clock = RemotePlaybackClock()
        let start = Date(timeIntervalSince1970: 1000)
        clock.ingest(.fixture(currentTime: 15, duration: 1800, sessionId: "first"), asOf: start)
        for (content, session) in [("next", "second"), ("next", "reload")] {
            clock.setOptimisticTime(900, asOf: start)
            clock.setOptimisticPlaying(false, asOf: start)
            let received = start.addingTimeInterval(0.07)
            clock.ingest(.fixture(currentTime: 1, duration: 1800, contentId: content, sessionId: session), asOf: received)
            XCTAssertEqual(clock.displayTime(asOf: received), 1)
            XCTAssertTrue(clock.isPlaying(asOf: received))
        }
    }

    @MainActor func testRejectedPauseAndSeekRestoreTheTVClockAtItsPlaybackSpeed() {
        let clock = RemotePlaybackClock()
        let start = Date(timeIntervalSince1970: 1000)
        clock.ingest(.fixture(currentTime: 10, playbackSpeed: 1.5), asOf: start)
        clock.setOptimisticPlaying(false, asOf: start.addingTimeInterval(1))
        let rejected = start.addingTimeInterval(3)
        clock.reject(.pause, asOf: rejected)
        XCTAssertEqual(clock.displayTime(asOf: rejected), 14.5)
        clock.setOptimisticTime(70, asOf: rejected)
        clock.ingest(.fixture(isPlaying: false, currentTime: 19), asOf: start.addingTimeInterval(4))
        let later = start.addingTimeInterval(6)
        clock.reject(.seek, asOf: later)
        XCTAssertEqual(clock.displayTime(asOf: later), 19)
    }

    @MainActor func testClockInterpolatesWhilePlaying() {
        let clock = RemotePlaybackClock()
        let t0 = Date(timeIntervalSince1970: 1000)
        clock.ingest(.fixture(), asOf: t0)
        XCTAssertEqual(clock.displayTime(asOf: t0.addingTimeInterval(3)), 3, accuracy: 0.01)
    }

    @MainActor func testClockClampsToDuration() {
        let clock = RemotePlaybackClock()
        let t0 = Date(timeIntervalSince1970: 1000)
        clock.ingest(.fixture(), asOf: t0)
        XCTAssertEqual(clock.displayTime(asOf: t0.addingTimeInterval(999)), 100, accuracy: 0.01)
    }

    @MainActor func testOptimisticPlayingWinsUntilConfirmed() {
        let clock = RemotePlaybackClock()
        let t0 = Date(timeIntervalSince1970: 1000)
        clock.ingest(.fixture(isPlaying: false), asOf: t0)
        clock.setOptimisticPlaying(true, asOf: t0)
        // Optimistic override wins within the window (evaluated against the
        // injected clock, not the wall clock).
        XCTAssertTrue(clock.isPlaying(asOf: t0))
        clock.ingest(.fixture(isPlaying: true), asOf: t0.addingTimeInterval(0.5))
        XCTAssertTrue(clock.isPlaying(asOf: t0.addingTimeInterval(0.5)))
    }

    @MainActor func testOptimisticSeekHoldsUntilSnapshotCatchesUp() {
        let clock = RemotePlaybackClock()
        let t0 = Date(timeIntervalSince1970: 1000)
        clock.ingest(.fixture(isPlaying: false, currentTime: 10), asOf: t0)
        // Scrub to 1200s; a stale snapshot still reporting ~10s must not snap
        // the scrubber back.
        clock.setOptimisticTime(1200, asOf: t0)
        clock.ingest(.fixture(isPlaying: false, currentTime: 10, duration: 3000),
                     asOf: t0.addingTimeInterval(0.5))
        XCTAssertEqual(clock.displayTime(asOf: t0.addingTimeInterval(0.5)), 1200, accuracy: 0.01)
        // Once the TV confirms the seek, the clock tracks it again.
        clock.ingest(.fixture(isPlaying: false, currentTime: 1200, duration: 3000),
                     asOf: t0.addingTimeInterval(1.0))
        XCTAssertEqual(clock.displayTime(asOf: t0.addingTimeInterval(1.0)), 1200, accuracy: 0.01)
    }
}

extension PrairieControlTests {
    func testHeldVolumeSurvivesAStaleReplyMidBurst() {
        var reconciler = RemoteVolumeReconciler()
        let t0 = Date(timeIntervalSince1970: 1000)
        // Two hardware steps before the TV answers either one.
        reconciler.requested(0.5625, at: t0)
        reconciler.requested(0.625, at: t0.addingTimeInterval(0.1))
        // The reply to the first step must not rewind the level, or the next
        // step would recompute 0.625 and the second press would be lost.
        XCTAssertEqual(reconciler.reconcile(inbound: 0.5625, at: t0.addingTimeInterval(0.2)),
                       0.625, accuracy: 0.0001)
        // Once the TV catches up, its value is authoritative again.
        XCTAssertEqual(reconciler.reconcile(inbound: 0.625, at: t0.addingTimeInterval(0.3)),
                       0.625, accuracy: 0.0001)
        XCTAssertEqual(reconciler.reconcile(inbound: 0.2, at: t0.addingTimeInterval(0.4)),
                       0.2, accuracy: 0.0001)
    }

    func testHeldVolumeIsReleasedWhenTheWindowLapses() {
        var reconciler = RemoteVolumeReconciler()
        let t0 = Date(timeIntervalSince1970: 1000)
        reconciler.requested(0.9, at: t0)
        // A dropped command, or a change made on the TV itself, must not leave
        // the remote showing a level the TV does not have.
        let lapsed = t0.addingTimeInterval(RemoteVolumeReconciler.window + 0.1)
        XCTAssertEqual(reconciler.reconcile(inbound: 0.3, at: lapsed), 0.3, accuracy: 0.0001)
    }

    func testMuteClearsTheHeldVolume() {
        var reconciler = RemoteVolumeReconciler()
        let t0 = Date(timeIntervalSince1970: 1000)
        reconciler.requested(0.9, at: t0)
        reconciler.clear()
        XCTAssertEqual(reconciler.reconcile(inbound: 0.3, at: t0.addingTimeInterval(0.1)),
                       0.3, accuracy: 0.0001)
    }
}

private extension PrairieControlPlaybackState {
    static func fixture(isPlaying: Bool = true, currentTime: Double = 0, duration: Double = 100,
                        playbackSpeed: Double = 1.0, contentId: String = "c", sessionId: String? = nil) -> PrairieControlPlaybackState {
        PrairieControlPlaybackState(
            contentId: contentId, sessionId: sessionId, title: "T", subtitle: nil,
            isPlaying: isPlaying, isLoading: false, isBuffering: false,
            currentTime: currentTime, duration: duration,
            audioTracks: [], subtitleTracks: [],
            selectedAudioTrackId: nil, selectedSubtitleTrackId: nil,
            qualityOptions: [], activeQualityId: "auto", isQualitySwitching: false,
            playbackSpeed: playbackSpeed, videoGravity: "fit", hdrEnabled: false,
            supportsVideoGravity: false,
            volume: 1.0, isMuted: false, hasNextEpisode: false, nextEpisodeTitle: nil,
            error: nil)
    }
}

// MARK: - Several controllers on one TV (phone side)

final class PrairieControlPhoneMultiControllerTests: XCTestCase {
    func testOlderTVsCloseOnlyForATakeoverOrDisconnectSoThePhoneForgetsThem() {
        for reason in [nil, PrairieControlCloseReason.timeout, PrairieControlCloseReason.replaced] {
            XCTAssertEqual(
                PrairieControlClosePolicy.response(reason: reason, tvKeepsOtherControllers: false),
                .letGo(forgetTarget: true)
            )
        }
    }

    func testMultiControllerTVsSayWhyTheyClosed() {
        func response(_ reason: String?) -> PrairieControlCloseResponse {
            PrairieControlClosePolicy.response(reason: reason, tvKeepsOtherControllers: true)
        }
        XCTAssertEqual(response(PrairieControlCloseReason.timeout), .reconnect)
        XCTAssertEqual(response(PrairieControlCloseReason.tvDisconnected), .letGo(forgetTarget: true))
        XCTAssertEqual(response(nil), .letGo(forgetTarget: true))
        XCTAssertEqual(response(PrairieControlCloseReason.replaced), .letGo(forgetTarget: false))
        XCTAssertEqual(response(PrairieControlCloseReason.tooManyControllers), .letGo(forgetTarget: false))
        XCTAssertEqual(response("from_a_newer_tv"), .letGo(forgetTarget: false))
    }

    func testReplacePromptNamesWhoIsWatchingWhat() {
        let pending = PrairieControlPendingReplace(
            request: Self.request,
            nowPlaying: PrairieControlNowPlayingSummary(
                contentId: "e1", title: "Pilot", subtitle: "Severance · S1E1",
                profileName: "Alex", controllerName: nil
            ),
            tvName: "Living Room",
            fallbackMessage: "unused"
        )
        XCTAssertEqual(pending.message, "Alex is watching Severance · S1E1 · Pilot on Living Room. Play yours instead?")
    }

    func testReplacePromptFallsBackToTheTVsWording() {
        let pending = PrairieControlPendingReplace(
            request: Self.request, nowPlaying: nil, tvName: "Living Room",
            fallbackMessage: "Someone is watching a title on this TV."
        )
        XCTAssertEqual(pending.message, "Someone is watching a title on this TV.")
    }

    func testResumeTokenIsOfferedOnlyForTheSameTVServerAndProfile() {
        var tokens = PrairieControlResumeTokens()
        tokens.store("tok", tvId: "tv1", serverId: "srv", profileId: "alex")
        XCTAssertEqual(tokens.token(tvId: "tv1", serverId: "srv", profileId: "alex"), "tok")
        XCTAssertNil(tokens.token(tvId: "tv2", serverId: "srv", profileId: "alex"))
        XCTAssertNil(tokens.token(tvId: "tv1", serverId: "srv", profileId: "sam"))
        XCTAssertNil(tokens.token(tvId: "tv1", serverId: "other", profileId: "alex"))
    }

    /// A ready from an older TV carries no token and must not erase one.
    func testAMissingTokenKeepsTheStoredOne() {
        var tokens = PrairieControlResumeTokens()
        tokens.store("tok", tvId: "tv1", serverId: "srv", profileId: "alex")
        tokens.store(nil, tvId: "tv1", serverId: "srv", profileId: "alex")
        XCTAssertEqual(tokens.token(tvId: "tv1", serverId: "srv", profileId: "alex"), "tok")
    }

    /// The same words prairie-android's phone sends, so either TV shows the same "Starting" line.
    func testOfferTitleNamesAnEpisodeBySeriesAndNumber() {
        XCTAssertEqual(
            PrairieControlOfferTitle.make(type: "episode", title: "Pilot", seriesTitle: "Severance", seasonNumber: 1, episodeNumber: 2),
            "Severance · S1 · E2"
        )
        XCTAssertEqual(
            PrairieControlOfferTitle.make(type: "Episodes", title: "Pilot", seriesTitle: "Severance", seasonNumber: 1, episodeNumber: 2),
            "Severance · S1 · E2"
        )
        XCTAssertEqual(
            PrairieControlOfferTitle.make(type: "episode", title: "Pilot", seriesTitle: " ", seasonNumber: 1, episodeNumber: 2),
            "Pilot"
        )
        XCTAssertEqual(
            PrairieControlOfferTitle.make(type: "movie", title: "Oak Street", seriesTitle: "Ignored", seasonNumber: nil, episodeNumber: nil),
            "Oak Street"
        )
        XCTAssertNil(PrairieControlOfferTitle.make(type: "movie", title: "  ", seriesTitle: nil, seasonNumber: nil, episodeNumber: nil))
    }

    func testOfferTitleTravelsOnTheWireOnlyWhenSet() throws {
        let offer = PrairieControlHandoffOffer(
            requestId: "r", serverId: "s", serverURL: "https://prairie.example",
            serverName: nil, profileId: "p", profileName: nil, title: "Oak Street"
        )
        let data = try JSONEncoder().encode(PrairieControlMessage.handoffOffer(offer))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual((json["handoffOffer"] as? [String: Any])?["title"] as? String, "Oak Street")

        var untitled = offer
        untitled.title = nil
        let bare = try JSONEncoder().encode(PrairieControlMessage.handoffOffer(untitled))
        let bareJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: bare) as? [String: Any])
        XCTAssertNil((bareJSON["handoffOffer"] as? [String: Any])?["title"])
    }

    @MainActor func testHandshakeRecordsTheTVsFeatures() {
        let handshake = PrairieControlHandshake()
        XCTAssertFalse(handshake.tvSupports(PrairieControlFeature.presence))
        handshake.receive(.hello(PrairieControlHello(
            role: .tv, deviceName: "Living Room", deviceId: "tv1", serverId: "srv", serverName: nil,
            supportedVersions: [2], features: [PrairieControlFeature.presence]
        )))
        XCTAssertTrue(handshake.tvSupports(PrairieControlFeature.presence))
        XCTAssertFalse(handshake.tvSupports(PrairieControlFeature.multiController))
    }

    @MainActor func testReplaceRefusalSurfacesWhatIsPlaying() async {
        let handshake = PrairieControlHandshake()
        let nowPlaying = PrairieControlNowPlayingSummary(
            contentId: "c1", title: "Dune", subtitle: nil, profileName: "Alex", controllerName: nil
        )
        handshake.beginHandoff(requestId: "r1")
        handshake.receive(.handoffCancel(PrairieControlHandoffCancel(
            requestId: "r1",
            reason: PrairieControlHandoffCancelReason.replaceConfirmationRequired,
            message: "Alex is watching Dune on this TV.",
            nowPlaying: nowPlaying
        )))
        do {
            _ = try await handshake.firstReply(to: "r1", within: .seconds(1))
            XCTFail("expected a replace refusal")
        } catch {
            XCTAssertEqual(
                error as? PrairieControlHandoffError,
                .replaceConfirmationRequired(nowPlaying, message: "Alex is watching Dune on this TV.")
            )
        }
    }

    @MainActor func testEndedHandoffRejectsALateReadyWithoutWaitingForTimeout() async {
        let handshake = PrairieControlHandshake()
        handshake.beginHandoff(requestId: "old")
        handshake.endHandoff()
        handshake.receive(.handoffReady(PrairieControlHandoffReady(
            requestId: "old", serverId: "s", profileId: "p", sessionExpiresAt: "later", reused: true
        )))
        do {
            _ = try await handshake.ready(for: "old", within: .zero)
            XCTFail("a stopped offer cannot become ready")
        } catch {
            XCTAssertTrue(error is CancellationError)
        }
    }

    @MainActor func testEmptyRefusalUsesLocalizedCancellation() async {
        let handshake = PrairieControlHandshake()
        handshake.beginHandoff(requestId: "offer")
        handshake.receive(.handoffCancel(.init(requestId: "offer", reason: "declined", message: "  ")))
        do {
            _ = try await handshake.firstReply(to: "offer", within: .zero)
            XCTFail("expected a cancellation")
        } catch {
            XCTAssertEqual(error as? PrairieControlHandoffError,
                           .cancelled(AppLanguage.string(.castRemoteErrorSetupCancelled)))
        }
    }

    @MainActor func testOtherRefusalsStayPlainCancellations() async {
        let handshake = PrairieControlHandshake()
        handshake.beginHandoff(requestId: "r1")
        handshake.receive(.handoffCancel(PrairieControlHandoffCancel(
            requestId: "r1", reason: PrairieControlHandoffCancelReason.superseded, message: "Sam started playing."
        )))
        do {
            _ = try await handshake.firstReply(to: "r1", within: .seconds(1))
            XCTFail("expected a cancellation")
        } catch {
            XCTAssertEqual(error as? PrairieControlHandoffError, .cancelled("Sam started playing."))
        }
    }

    private static let request = PrairieControlPlaybackRequest(
        contentId: "c2", fileId: nil, audioTrackIndex: nil, subtitleTrackIndex: nil,
        startFromBeginning: false, resumePosition: nil
    )

    // MARK: - Pending launch transition reconciliation

    func testSameTitleRestartCanCompleteOnNewSessionBeforeLoadingTick() {
        var launch = PrairieControlPendingLaunch(contentId: "c", isSwitching: true,
                                              replacingContentId: "c", phase: .starting)
        launch.replacingSessionId = "outgoing"
        XCTAssertNotNil(PrairieControlLaunchTransition.reconcile(launch, with: .fixture(sessionId: "outgoing")))
        XCTAssertNil(PrairieControlLaunchTransition.reconcile(launch, with: .fixture(sessionId: "replacement")))
    }

    func testLateReceiptsAndOldRevisionsCannotUndoNewerInput() throws {
        var tracker = PrairieControlCommandTracker()
        var play = PrairieControlCommand.play
        var pause = PrairieControlCommand.pause
        tracker.tag(&play, session: "first")
        tracker.tag(&pause, session: "first")
        XCTAssertNil(tracker.take(try XCTUnwrap(play.commandId)))
        XCTAssertEqual(tracker.take(try XCTUnwrap(pause.commandId))?.name, .pause)
        XCTAssertNil(tracker.take(try XCTUnwrap(pause.commandId)))
        XCTAssertTrue(tracker.accept(revision: 8))
        XCTAssertFalse(tracker.accept(revision: 7))
        tracker.resetPlayback()
        XCTAssertFalse(tracker.accept(revision: 8))
        XCTAssertTrue(tracker.accept(revision: 9))
        XCTAssertTrue(tracker.accept(revision: nil))
    }

    func testContextReceiptsRemainIndependentWhileNextStarts() throws {
        var tracker = PrairieControlCommandTracker()
        var skip = PrairieControlCommand(name: .contextAction, value: "intro")
        var keep = PrairieControlCommand(name: .contextAction, value: "keep")
        var next = PrairieControlCommand.playNext
        let offers = [PrairieControlContextAction(id: "intro", name: "skip_intro"),
                      PrairieControlContextAction(id: "keep", name: "keep_watching")]
        _ = tracker.reconcile(offers)
        XCTAssertTrue(tracker.consume(action: "intro"))
        tracker.tag(&skip, session: "s")
        XCTAssertTrue(tracker.consume(action: "keep"))
        tracker.tag(&keep, session: "s")
        let launch = UUID()
        tracker.tag(&next, session: "s", launchId: launch)
        let rejected = try XCTUnwrap(tracker.take(try XCTUnwrap(skip.commandId), accepted: false))
        XCTAssertNil(rejected.launchId)
        XCTAssertEqual(tracker.availableActions, [offers[0]])
        XCTAssertEqual(tracker.take(try XCTUnwrap(keep.commandId))?.name, .contextAction)
        XCTAssertEqual(tracker.take(try XCTUnwrap(next.commandId))?.launchId, launch)
    }

    /// The remote draws a button for each, whatever a TV sends.
    func testAStateWithAThousandActionsLeavesOneOfEachKnownAction() {
        var tracker = PrairieControlCommandTracker()
        let real = [PrairieControlContextAction(id: "next", name: "play_next", remainingSeconds: 9),
                    PrairieControlContextAction(id: "keep", name: "keep_watching")]
        XCTAssertEqual(tracker.reconcile(real), real)
        let known = ["skip_intro", "skip_recap", "skip_credits", "keep_watching", "play_next"]
        let flood = (0..<1_000).map { PrairieControlContextAction(id: String($0), name: (known + ["unknown"])[$0 % 6]) }
        XCTAssertEqual(tracker.reconcile(flood)?.map(\.name), known)
        let sameId = known.map { PrairieControlContextAction(id: "same", name: $0) }
        XCTAssertEqual(tracker.reconcile(sameId), [sameId[0]])
    }

    func testConsumedPillStaysHiddenThroughQueuedCountdownTicks() {
        var tracker = PrairieControlCommandTracker()
        XCTAssertTrue(tracker.consume(action: "skip"))
        XCTAssertFalse(tracker.consume(action: "skip"))
        let tick = [PrairieControlContextAction(id: "skip", name: "skip_intro", remainingSeconds: 3)]
        XCTAssertEqual(tracker.reconcile(tick), [])
        let next = [PrairieControlContextAction(id: "next", name: "play_next")]
        XCTAssertEqual(tracker.reconcile(next), next)
    }

    func testLaunchTransitionHoldsBeforeStartingAndIgnoresOutgoingTitleFrames() {
        let stateA = PrairieControlPlaybackState(
            contentId: "item-a", sessionId: "s-a", title: "Movie A", subtitle: nil,
            isPlaying: true, isLoading: false, isBuffering: false,
            currentTime: 120, duration: 3600,
            audioTracks: [], subtitleTracks: [],
            selectedAudioTrackId: nil, selectedSubtitleTrackId: nil,
            qualityOptions: [], activeQualityId: "auto", isQualitySwitching: false,
            playbackSpeed: 1.0, videoGravity: "fit", hdrEnabled: false,
            supportsVideoGravity: true, volume: 1.0, isMuted: false,
            hasNextEpisode: false, nextEpisodeTitle: nil, error: nil
        )
        let preparing = PrairieControlPendingLaunch(
            contentId: "item-b", title: "Movie B", isSwitching: true,
            replacingContentId: "item-a", phase: .preparing
        )
        XCTAssertEqual(PrairieControlLaunchTransition.reconcile(preparing, with: stateA), preparing)

        var starting = preparing
        starting.phase = .starting
        // Stale frame from Item A must not dismiss Item B's switching state.
        XCTAssertEqual(PrairieControlLaunchTransition.reconcile(starting, with: stateA), starting)

        // Item B loading frame keeps the switching state active and adopts real metadata.
        let loadingB = PrairieControlPlaybackState(
            contentId: "item-b", sessionId: "s-b", title: "Movie B Extended", subtitle: "2026",
            isPlaying: false, isLoading: true, isBuffering: false,
            currentTime: 0, duration: 5400,
            audioTracks: [], subtitleTracks: [],
            selectedAudioTrackId: nil, selectedSubtitleTrackId: nil,
            qualityOptions: [], activeQualityId: "auto", isQualitySwitching: false,
            playbackSpeed: 1.0, videoGravity: "fit", hdrEnabled: false,
            supportsVideoGravity: true, volume: 1.0, isMuted: false,
            hasNextEpisode: false, nextEpisodeTitle: nil, error: nil
        )
        let afterLoading = PrairieControlLaunchTransition.reconcile(starting, with: loadingB)
        XCTAssertEqual(afterLoading?.hasSeenTargetLoading, true)
        XCTAssertEqual(afterLoading?.title, "Movie B Extended")
        XCTAssertEqual(afterLoading?.subtitle, "2026")

        // First playing frame for Item B completes the transition.
        let playingB = PrairieControlPlaybackState(
            contentId: "item-b", sessionId: "s-b", title: "Movie B Extended", subtitle: "2026",
            isPlaying: true, isLoading: false, isBuffering: false,
            currentTime: 0.2, duration: 5400,
            audioTracks: [], subtitleTracks: [],
            selectedAudioTrackId: nil, selectedSubtitleTrackId: nil,
            qualityOptions: [], activeQualityId: "auto", isQualitySwitching: false,
            playbackSpeed: 1.0, videoGravity: "fit", hdrEnabled: false,
            supportsVideoGravity: true, volume: 1.0, isMuted: false,
            hasNextEpisode: false, nextEpisodeTitle: nil, error: nil
        )
        XCTAssertNil(PrairieControlLaunchTransition.reconcile(afterLoading!, with: playingB))
    }

    func testLaunchTransitionSameItemReloadWaitsForLoadingAckAndClearsOnError() {
        let playingA = PrairieControlPlaybackState(
            contentId: "item-a", sessionId: "s-a", title: "Movie A", subtitle: nil,
            isPlaying: true, isLoading: false, isBuffering: false,
            currentTime: 600, duration: 3600,
            audioTracks: [], subtitleTracks: [],
            selectedAudioTrackId: nil, selectedSubtitleTrackId: nil,
            qualityOptions: [], activeQualityId: "auto", isQualitySwitching: false,
            playbackSpeed: 1.0, videoGravity: "fit", hdrEnabled: false,
            supportsVideoGravity: true, volume: 1.0, isMuted: false,
            hasNextEpisode: false, nextEpisodeTitle: nil, error: nil
        )
        let reload = PrairieControlPendingLaunch(
            contentId: "item-a", title: "Movie A", isSwitching: true,
            replacingContentId: "item-a", phase: .starting
        )
        // Stale pre-reload frame before TV flips `isLoading` keeps the pending state.
        let stillWaiting = PrairieControlLaunchTransition.reconcile(reload, with: playingA)
        XCTAssertNotNil(stillWaiting)
        XCTAssertEqual(stillWaiting?.hasSeenTargetLoading, false)

        let erroredA = PrairieControlPlaybackState(
            contentId: "item-a", sessionId: nil, title: "Movie A", subtitle: nil,
            isPlaying: false, isLoading: false, isBuffering: false,
            currentTime: 0, duration: 0,
            audioTracks: [], subtitleTracks: [],
            selectedAudioTrackId: nil, selectedSubtitleTrackId: nil,
            qualityOptions: [], activeQualityId: "auto", isQualitySwitching: false,
            playbackSpeed: 1.0, videoGravity: "fit", hdrEnabled: false,
            supportsVideoGravity: true, volume: 1.0, isMuted: false,
            hasNextEpisode: false, nextEpisodeTitle: nil, error: "Stream failed"
        )
        XCTAssertNil(PrairieControlLaunchTransition.reconcile(reload, with: erroredA))
    }

    func testLaunchTransitionPlayNextAdoptsIncomingEpisodeId() {
        let playNext = PrairieControlPendingLaunch(
            contentId: nil, title: "Episode 2", isSwitching: true,
            replacingContentId: "ep-1", phase: .starting
        )
        let ep1Playing = PrairieControlPlaybackState(
            contentId: "ep-1", sessionId: "s1", title: "Episode 1", subtitle: nil,
            isPlaying: true, isLoading: false, isBuffering: false,
            currentTime: 1800, duration: 2400,
            audioTracks: [], subtitleTracks: [],
            selectedAudioTrackId: nil, selectedSubtitleTrackId: nil,
            qualityOptions: [], activeQualityId: "auto", isQualitySwitching: false,
            playbackSpeed: 1.0, videoGravity: "fit", hdrEnabled: false,
            supportsVideoGravity: true, volume: 1.0, isMuted: false,
            hasNextEpisode: true, nextEpisodeTitle: "Episode 2", error: nil
        )
        XCTAssertEqual(PrairieControlLaunchTransition.reconcile(playNext, with: ep1Playing), playNext)

        let ep2Loading = PrairieControlPlaybackState(
            contentId: "ep-2", sessionId: nil, title: "Loading", subtitle: nil,
            isPlaying: false, isLoading: true, isBuffering: false,
            currentTime: 0, duration: 0,
            audioTracks: [], subtitleTracks: [],
            selectedAudioTrackId: nil, selectedSubtitleTrackId: nil,
            qualityOptions: [], activeQualityId: "auto", isQualitySwitching: false,
            playbackSpeed: 1.0, videoGravity: "fit", hdrEnabled: false,
            supportsVideoGravity: true, volume: 1.0, isMuted: false,
            hasNextEpisode: false, nextEpisodeTitle: nil, error: nil
        )
        let adopted = PrairieControlLaunchTransition.reconcile(playNext, with: ep2Loading)
        XCTAssertEqual(adopted?.contentId, "ep-2")
        // Placeholder "Loading" must not overwrite the known next episode title.
        XCTAssertEqual(adopted?.title, "Episode 2")
        XCTAssertEqual(adopted?.hasSeenTargetLoading, true)
    }

    func testMetadataSeedPreservesEpisodeSpoilerProvenancePerSlot() throws {
        let hideSpoilers = EpisodeSpoilerSettings(hidesImages: true, hidesOverviews: false)
        let decoder = HTTPClient.makeJSONDecoder()
        let episodeJSON = #"""
            {
                "content_id": "ep-42",
                "type": "episode",
                "title": "The Reveal",
                "status": "available",
                "genres": [],
                "keywords": [],
                "cast": [],
                "crew": [],
                "versions": [],
                "subtitles": [],
                "series_title": "Mystery Show",
                "season_number": 2,
                "episode_number": 5,
                "poster_url": "https://img.example/ep42-still.jpg",
                "poster_is_episode_still": true,
                "backdrop_url": "https://img.example/ep42-backdrop.jpg",
                "backdrop_is_episode_still": false,
                "series_poster_url": "https://img.example/series-poster.jpg"
            }
            """#
        let wire = try decoder.decode(APIv2CatalogRead.CatalogItemDetail.self, from: Data(episodeJSON.utf8))
        let unwatchedEpisode = try ItemDetail(catalog: wire)
        let seed = PrairieControlPendingLaunch.MetadataSeed.from(unwatchedEpisode)

        XCTAssertEqual(seed.posterSlot?.hidesSpoiler(with: hideSpoilers), true)
        XCTAssertEqual(seed.posterSlot?.hidesSpoiler(with: .off), false)
        // Backdrop explicitly marked non-still and series poster tile stay visible.
        XCTAssertEqual(seed.backdropSlot?.hidesSpoiler(with: hideSpoilers), false)
        XCTAssertEqual(seed.tilePosterSlot?.url, "https://img.example/series-poster.jpg")
        XCTAssertEqual(seed.tilePosterSlot?.hidesSpoiler(with: hideSpoilers), false)

        // A watched episode still is never hidden.
        let watchedSlot = PrairieControlArtworkSlot(
            url: "https://img.example/ep42-still.jpg",
            isEpisode: true,
            watchState: EpisodeWatchState(played: true),
            isEpisodeStill: true
        )
        XCTAssertFalse(watchedSlot.hidesSpoiler(with: hideSpoilers))

        // Movie artwork is never hidden.
        let movieSlot = PrairieControlArtworkSlot(
            url: "https://img.example/movie.jpg",
            isEpisode: false,
            watchState: nil,
            isEpisodeStill: false
        )
        XCTAssertFalse(movieSlot.hidesSpoiler(with: hideSpoilers))
    }

    private func remoteSelection(
        _ seed: PrairieControlPendingLaunch.MetadataSeed
    ) -> PrairieControlRemoteArtworkSelection {
        .resolve(
            pending: nil,
            resolvedPoster: seed.posterSlot,
            resolvedBackdrop: seed.backdropSlot,
            resolvedTilePoster: seed.tilePosterSlot,
            resolvedAspectRatio: seed.posterAspectRatio,
            resolvedMatchesContent: true
        )
    }

    func testRemoteForegroundPrefersSeriesPosterForEpisodesAndPosterForMovies() throws {
        let hideSpoilers = EpisodeSpoilerSettings(hidesImages: true, hidesOverviews: false)
        let decoder = HTTPClient.makeJSONDecoder()

        let episodeWithBackdropJSON = #"""
            {
                "content_id": "ep-10",
                "type": "episode",
                "title": "My Wonderful Life",
                "status": "available",
                "genres": [],
                "keywords": [],
                "cast": [],
                "crew": [],
                "versions": [],
                "subtitles": [],
                "series_title": "Scrubs (2026)",
                "season_number": 2,
                "episode_number": 10,
                "poster_url": "https://img.example/ep10-still.jpg",
                "poster_is_episode_still": true,
                "backdrop_url": "https://img.example/scrubs-backdrop.jpg",
                "backdrop_is_episode_still": false,
                "series_poster_url": "https://img.example/scrubs-poster.jpg"
            }
            """#
        let episodeDetail = try ItemDetail(
            catalog: try decoder.decode(APIv2CatalogRead.CatalogItemDetail.self, from: Data(episodeWithBackdropJSON.utf8))
        )
        let episodeSeed = PrairieControlPendingLaunch.MetadataSeed.from(episodeDetail)
        let episodeForeground = remoteSelection(episodeSeed).foreground
        XCTAssertEqual(episodeForeground?.url, "https://img.example/scrubs-poster.jpg")
        XCTAssertEqual(episodeForeground?.hidesSpoiler(with: hideSpoilers), false)
        XCTAssertEqual(remoteSelection(episodeSeed).foregroundAspectRatio, 2.0 / 3.0, accuracy: 0.001)
        XCTAssertEqual(remoteSelection(episodeSeed).background?.url, "https://img.example/scrubs-backdrop.jpg")

        // When an episode has no backdrop anywhere, fall back to its still with spoiler protection.
        let stillOnlyJSON = #"""
            {
                "content_id": "ep-11",
                "type": "episode",
                "title": "Still Only",
                "status": "available",
                "genres": [],
                "keywords": [],
                "cast": [],
                "crew": [],
                "versions": [],
                "subtitles": [],
                "poster_url": "https://img.example/ep11-still.jpg",
                "poster_is_episode_still": true
            }
            """#
        let stillOnlyDetail = try ItemDetail(
            catalog: try decoder.decode(APIv2CatalogRead.CatalogItemDetail.self, from: Data(stillOnlyJSON.utf8))
        )
        let stillOnlySeed = PrairieControlPendingLaunch.MetadataSeed.from(stillOnlyDetail)
        let stillOnlyForeground = remoteSelection(stillOnlySeed).foreground
        XCTAssertEqual(stillOnlyForeground?.url, "https://img.example/ep11-still.jpg")
        XCTAssertEqual(stillOnlyForeground?.hidesSpoiler(with: hideSpoilers), true)

        // When `backdrop_url` is itself an episode still, prefer `series_backdrop_url` (or parent series backdrop).
        let stillBackdropJSON = #"""
            {
                "content_id": "ep-12",
                "type": "episode",
                "title": "Legacy Still Backdrop",
                "status": "available",
                "genres": [],
                "keywords": [],
                "cast": [],
                "crew": [],
                "versions": [],
                "subtitles": [],
                "poster_url": "https://img.example/ep12-still.jpg",
                "poster_is_episode_still": true,
                "backdrop_url": "https://img.example/ep12-still.jpg",
                "backdrop_is_episode_still": true,
                "series_backdrop_url": "https://img.example/series-backdrop.jpg"
            }
            """#
        let stillBackdropDetail = try ItemDetail(
            catalog: try decoder.decode(APIv2CatalogRead.CatalogItemDetail.self, from: Data(stillBackdropJSON.utf8))
        )
        let stillBackdropSeed = PrairieControlPendingLaunch.MetadataSeed.from(stillBackdropDetail)
        XCTAssertEqual(stillBackdropSeed.backdropSlot?.url, "https://img.example/series-backdrop.jpg")
        XCTAssertEqual(stillBackdropSeed.backdropSlot?.hidesSpoiler(with: hideSpoilers), false)

        // A parent series backdrop supplied out-of-band also promotes an episode's backdrop and 16:9 ratio.
        let parentFallbackJSON = #"""
            {
                "content_id": "ep-13",
                "type": "episode",
                "title": "Parent Backdrop Only",
                "status": "available",
                "genres": [],
                "keywords": [],
                "cast": [],
                "crew": [],
                "versions": [],
                "subtitles": []
            }
            """#
        let parentFallbackDetail = try ItemDetail(
            catalog: try decoder.decode(APIv2CatalogRead.CatalogItemDetail.self, from: Data(parentFallbackJSON.utf8))
        )
        let parentFallbackSeed = PrairieControlPendingLaunch.MetadataSeed.from(
            parentFallbackDetail,
            seriesBackdropURL: "https://img.example/parent-series-backdrop.jpg"
        )
        XCTAssertEqual(parentFallbackSeed.backdropSlot?.url, "https://img.example/parent-series-backdrop.jpg")
        XCTAssertEqual(parentFallbackSeed.posterAspectRatio, 16.0 / 9.0, accuracy: 0.001)
        XCTAssertEqual(
            remoteSelection(parentFallbackSeed).foreground?.url,
            "https://img.example/parent-series-backdrop.jpg"
        )

        // Movies keep their 2:3 poster in the foreground and fall back to backdrop only when poster is absent.
        let movieJSON = #"""
            {
                "content_id": "mov-1",
                "type": "movie",
                "title": "The Movie",
                "status": "available",
                "genres": [],
                "keywords": [],
                "cast": [],
                "crew": [],
                "versions": [],
                "subtitles": [],
                "poster_url": "https://img.example/movie-poster.jpg",
                "backdrop_url": "https://img.example/movie-backdrop.jpg"
            }
            """#
        let movieDetail = try ItemDetail(
            catalog: try decoder.decode(APIv2CatalogRead.CatalogItemDetail.self, from: Data(movieJSON.utf8))
        )
        let movieSeed = PrairieControlPendingLaunch.MetadataSeed.from(movieDetail)
        XCTAssertEqual(
            remoteSelection(movieSeed).foreground?.url,
            "https://img.example/movie-poster.jpg"
        )
        XCTAssertEqual(movieSeed.posterAspectRatio, 2.0 / 3.0, accuracy: 0.001)
        XCTAssertEqual(
            PrairieControlRemoteArtworkSelection.resolve(
                pending: nil, resolvedPoster: nil, resolvedBackdrop: movieSeed.backdropSlot,
                resolvedTilePoster: nil, resolvedAspectRatio: 16.0 / 9.0, resolvedMatchesContent: true
            ).foreground?.url,
            "https://img.example/movie-backdrop.jpg"
        )
    }

    /// When a pending launch has no artwork of its own (defaulting to a 2:3
    /// ratio) and the artwork resolver asynchronously loads a 16:9 parent
    /// series backdrop, the foreground aspect ratio must come from the resolver
    /// that supplied the selected image rather than the stale pending fallback.
    func testRemoteArtworkSelectionUsesAspectRatioFromWinningSource() {
        let pendingEpisodeWithoutArt = PrairieControlPendingLaunch(
            contentId: "ep-no-art",
            posterSlot: nil,
            backdropSlot: nil,
            posterAspectRatio: 2.0 / 3.0,
            isSwitching: false,
            replacingContentId: nil,
            phase: .starting
        )
        let seriesBackdrop = PrairieControlArtworkSlot(
            url: "https://img.example/series-backdrop.jpg",
            isEpisode: true,
            watchState: nil,
            isEpisodeStill: false
        )
        let upgradedEpisode = PrairieControlRemoteArtworkSelection.resolve(
            pending: pendingEpisodeWithoutArt,
            resolvedPoster: nil,
            resolvedBackdrop: seriesBackdrop,
            resolvedTilePoster: nil,
            resolvedAspectRatio: 16.0 / 9.0,
            resolvedMatchesContent: true
        )
        XCTAssertEqual(upgradedEpisode.foreground?.url, seriesBackdrop.url)
        XCTAssertEqual(upgradedEpisode.foregroundAspectRatio, 16.0 / 9.0, accuracy: 0.001)

        // When a pending episode only carries an episode still and the resolver
        // finishes fetching the series backdrop for the same content, prefer the
        // series backdrop immediately instead of letting the still mask it.
        let episodeStill = PrairieControlArtworkSlot(
            url: "https://img.example/episode-still.jpg",
            isEpisode: true,
            watchState: nil,
            isEpisodeStill: true
        )
        let pendingEpisodeWithStill = PrairieControlPendingLaunch(
            contentId: "ep-still",
            posterSlot: episodeStill,
            backdropSlot: episodeStill,
            posterAspectRatio: 16.0 / 9.0,
            isSwitching: false,
            replacingContentId: nil,
            phase: .starting
        )
        let upgradedStillEpisode = PrairieControlRemoteArtworkSelection.resolve(
            pending: pendingEpisodeWithStill,
            resolvedPoster: episodeStill,
            resolvedBackdrop: seriesBackdrop,
            resolvedTilePoster: nil,
            resolvedAspectRatio: 16.0 / 9.0,
            resolvedMatchesContent: true
        )
        XCTAssertEqual(upgradedStillEpisode.foreground?.url, seriesBackdrop.url)
        XCTAssertEqual(upgradedStillEpisode.background?.url, seriesBackdrop.url)
        XCTAssertEqual(upgradedStillEpisode.foreground?.isEpisodeStill, false)
        XCTAssertEqual(upgradedStillEpisode.foregroundAspectRatio, 16.0 / 9.0, accuracy: 0.001)

        // The series poster replaces the pending still once it resolves, but
        // only for the title on screen.
        let seriesPoster = PrairieControlArtworkSlot(
            url: "https://img.example/series-poster.jpg",
            isEpisode: true,
            watchState: nil,
            isEpisodeStill: false
        )
        for matches in [true, false] {
            let selection = PrairieControlRemoteArtworkSelection.resolve(
                pending: pendingEpisodeWithStill,
                resolvedPoster: episodeStill,
                resolvedBackdrop: seriesBackdrop,
                resolvedTilePoster: seriesPoster,
                resolvedAspectRatio: 16.0 / 9.0,
                resolvedMatchesContent: matches
            )
            XCTAssertEqual(selection.foreground?.url, matches ? seriesPoster.url : episodeStill.url)
            XCTAssertEqual(selection.foregroundAspectRatio, matches ? 2.0 / 3.0 : 16.0 / 9.0, accuracy: 0.001)
        }

        // Unknown provenance (isEpisodeStill == nil) on a pending episode
        // backdrop also upgrades once a non-still series backdrop resolves.
        let unknownProvenanceEpisode = PrairieControlArtworkSlot(
            url: "https://img.example/episode-unknown.jpg",
            isEpisode: true,
            watchState: nil,
            isEpisodeStill: nil
        )
        let pendingUnknownEpisode = PrairieControlPendingLaunch(
            contentId: "ep-unknown",
            posterSlot: unknownProvenanceEpisode,
            backdropSlot: unknownProvenanceEpisode,
            posterAspectRatio: 16.0 / 9.0,
            isSwitching: false,
            replacingContentId: nil,
            phase: .starting
        )
        let upgradedUnknownEpisode = PrairieControlRemoteArtworkSelection.resolve(
            pending: pendingUnknownEpisode,
            resolvedPoster: unknownProvenanceEpisode,
            resolvedBackdrop: seriesBackdrop,
            resolvedTilePoster: nil,
            resolvedAspectRatio: 16.0 / 9.0,
            resolvedMatchesContent: true
        )
        XCTAssertEqual(upgradedUnknownEpisode.foreground?.url, seriesBackdrop.url)
        XCTAssertEqual(upgradedUnknownEpisode.background?.url, seriesBackdrop.url)
        XCTAssertEqual(upgradedUnknownEpisode.foreground?.isEpisodeStill, false)

        // When a pending movie only has a 16:9 backdrop and the resolver supplies
        // the 2:3 movie poster, the poster wins and uses the resolver's 2:3 ratio.
        let movieBackdrop = PrairieControlArtworkSlot(
            url: "https://img.example/movie-backdrop.jpg",
            isEpisode: false,
            watchState: nil,
            isEpisodeStill: false
        )
        let moviePoster = PrairieControlArtworkSlot(
            url: "https://img.example/movie-poster.jpg",
            isEpisode: false,
            watchState: nil,
            isEpisodeStill: false
        )
        let pendingMovieBackdropOnly = PrairieControlPendingLaunch(
            contentId: "mov-backdrop",
            posterSlot: nil,
            backdropSlot: movieBackdrop,
            posterAspectRatio: 16.0 / 9.0,
            isSwitching: false,
            replacingContentId: nil,
            phase: .starting
        )
        let upgradedMovie = PrairieControlRemoteArtworkSelection.resolve(
            pending: pendingMovieBackdropOnly,
            resolvedPoster: moviePoster,
            resolvedBackdrop: movieBackdrop,
            resolvedTilePoster: nil,
            resolvedAspectRatio: 2.0 / 3.0,
            resolvedMatchesContent: true
        )
        XCTAssertEqual(upgradedMovie.foreground?.url, moviePoster.url)
        XCTAssertEqual(upgradedMovie.foregroundAspectRatio, 2.0 / 3.0, accuracy: 0.001)

        // When pending itself supplies a 1:1 audiobook cover while the resolver
        // hasn't caught up, keep pending's 1:1 ratio.
        let audiobookCover = PrairieControlArtworkSlot(
            url: "https://img.example/book-cover.jpg",
            isEpisode: false,
            watchState: nil,
            isEpisodeStill: false
        )
        let pendingBook = PrairieControlPendingLaunch(
            contentId: "book-1",
            posterSlot: audiobookCover,
            backdropSlot: nil,
            posterAspectRatio: 1.0,
            isSwitching: false,
            replacingContentId: nil,
            phase: .preparing
        )
        let selectedBook = PrairieControlRemoteArtworkSelection.resolve(
            pending: pendingBook,
            resolvedPoster: nil,
            resolvedBackdrop: nil,
            resolvedTilePoster: nil,
            resolvedAspectRatio: 2.0 / 3.0,
            resolvedMatchesContent: false
        )
        XCTAssertEqual(selectedBook.foreground?.url, audiobookCover.url)
        XCTAssertEqual(selectedBook.foregroundAspectRatio, 1.0, accuracy: 0.001)
    }
}

/// Finding and dialing a Roku (prairie-roku `docs/prairiecontrol.md` sections 4.4,
/// 5.1 and 5.3).
final class PrairieControlRokuTargetTests: XCTestCase {
    private let endpoint = NWEndpoint.hostPort(host: "192.168.1.20", port: 52817)

    private func rokuTXT(_ extra: [String: String] = [:]) -> [String: String] {
        ["v": "2", "name": "Den Roku", "id": "roku-1", "server": "c2VydmVy", "serverName": "Home", "playing": "0"]
            .merging(extra) { $1 }
    }

    func testARokuIsDialedAsItsTXTSays() throws {
        let plain = try XCTUnwrap(PrairieControlBrowser.makeTarget(txt: rokuTXT(), endpoint: endpoint,
            serviceType: PrairieControlProtocol.rokuServiceType))
        XCTAssertEqual(plain.transport, .plain)
        XCTAssertEqual(plain.name, "Den Roku")
        XCTAssertNil(plain.keyId)

        let sealed = try XCTUnwrap(PrairieControlBrowser.makeTarget(txt: rokuTXT(["sec": "sealed", "kid": "BE45CB26"]),
            endpoint: endpoint, serviceType: PrairieControlProtocol.rokuServiceType))
        XCTAssertEqual(sealed.transport, .sealed)
        XCTAssertEqual(sealed.keyId, "be45cb26")

        XCTAssertNil(PrairieControlBrowser.makeTarget(txt: rokuTXT(["sec": "sealed"]), endpoint: endpoint,
            serviceType: PrairieControlProtocol.rokuServiceType), "sealed without a key ID")
        XCTAssertNil(PrairieControlBrowser.makeTarget(txt: rokuTXT(["sec": "quantum"]), endpoint: endpoint,
            serviceType: PrairieControlProtocol.rokuServiceType), "a level this build can't speak")
    }

    /// Nothing in a `_prairiecast._tcp` TXT record moves a TV off TLS.
    func testATLSTVStaysOnTLSWhateverItsTXTSays() throws {
        let target = try XCTUnwrap(PrairieControlBrowser.makeTarget(txt: rokuTXT(["sec": "plain"]), endpoint: endpoint,
            serviceType: PrairieControlProtocol.serviceType))
        XCTAssertEqual(target.transport, .tls)
    }

    func testRokusAndOtherTVsShareOneListByName() {
        func target(_ id: String, _ name: String, _ transport: PrairieControlTransport) -> PrairieControlTarget {
            PrairieControlTarget(id: id, name: name, endpoint: endpoint, serverId: "s", serverName: nil,
                protocolVersion: 2, transport: transport)
        }
        let merged = PrairieControlBrowser.merged([
            PrairieControlProtocol.serviceType: [target("a", "Living Room", .tls)],
            PrairieControlProtocol.rokuServiceType: [target("b", "Bedroom", .plain), target("a", "Living Room", .plain)],
        ])
        XCTAssertEqual(merged.map(\.id), ["b", "a"])
        XCTAssertEqual(merged.last?.transport, .tls, "a device listed under both types keeps TLS")
    }

    func testTheRemoteFollowsAMoveOnlyToTheOneTVThatCanBeItsDestination() {
        func target(_ id: String, _ name: String = "Apple TV", playing: Bool = true,
                    _ transport: PrairieControlTransport = .tls) -> PrairieControlTarget {
            PrairieControlTarget(id: id, name: name, endpoint: endpoint, serverId: "s", serverName: nil,
                protocolVersion: 2, isPlaying: playing, transport: transport)
        }
        func moved(_ name: String = "Apple TV", platform: String = "tvos") -> PrairieRemoteDevice {
            PrairieRemoteDevice(id: "opaque", name: name, platform: platform, sessionId: "new", contentId: "movie", fileId: "42",
                             position: 0, paused: false, groupId: nil, leader: nil)
        }
        func match(_ device: PrairieRemoteDevice, _ targets: PrairieControlTarget...) -> String? {
            PrairieControlBrowser.match(device, in: targets, leaving: "source")?.id
        }
        // Three TVs share the name every Apple TV reports. Only one plays.
        XCTAssertEqual(match(moved(), target("source"), target("b"), target("c", playing: false)), "b")
        XCTAssertNil(match(moved(), target("source"), target("b"), target("c")), "either could be it")
        XCTAssertNil(match(moved(), target("source"), target("c", playing: false)), "the destination is not listed yet")
        XCTAssertNil(match(moved("Den"), target("b")))
        XCTAssertNil(match(moved("Den", platform: "roku"), target("b", "Den")))
        XCTAssertEqual(match(moved("Den", platform: "roku"), target("b", "Den"), target("r", "Den", .plain)), "r")
    }

    func testReadsAPlainPairingLink() throws {
        let link = try XCTUnwrap(PrairieControlPairingLink(url: URL(string:
            "prairie://cast?v=2&host=192.168.1.20&port=52817&id=roku-1&name=Den%20Roku&server=c2VydmVy&security=plain&future=1")!))
        XCTAssertEqual(link.transport, .plain)
        XCTAssertNil(link.key)
        let target = link.target
        XCTAssertEqual(target.id, "roku-1")
        XCTAssertEqual(target.name, "Den Roku")
        XCTAssertEqual(target.serverId, "c2VydmVy")
        XCTAssertEqual(target.endpoint, .hostPort(host: .ipv4(IPv4Address("192.168.1.20")!), port: 52817))
        XCTAssertEqual(target.transport, .plain)
    }

    func testReadsASealedPairingLinksKey() throws {
        let link = try XCTUnwrap(PrairieControlPairingLink(url: URL(string:
            "prairie://cast?v=2&host=10.0.0.5&port=52818&id=roku-1&name=Den&server=c2VydmVy&security=sealed&key=AAAQEAYEAUDAOCAJBIFQYDIOB4")!))
        XCTAssertEqual(link.transport, .sealed)
        XCTAssertEqual(link.key?.count, 16)
        XCTAssertEqual(link.target.keyId, "be45cb26")
    }

    func testRefusesLinksARokuNeverShows() {
        func link(_ query: String) -> PrairieControlPairingLink? {
            PrairieControlPairingLink(url: URL(string: "prairie://cast?v=2&id=roku-1&server=s&\(query)")!)
        }
        XCTAssertNotNil(link("host=172.16.0.9&port=52817"))
        XCTAssertNotNil(link("host=169.254.3.4&port=52817"))
        XCTAssertNil(link("host=8.8.8.8&port=52817"), "a public address")
        XCTAssertNil(link("host=roku.example&port=52817"), "a host name")
        XCTAssertNil(link("host=172.32.0.1&port=52817"), "outside 172.16/12")
        XCTAssertNil(link("host=192.168.1.20&port=0"))
        XCTAssertNil(link("host=192.168.1.20&port=52817&security=sealed"), "sealed without a key")
        XCTAssertNil(link("host=192.168.1.20&port=52817&security=sealed&key=AAAA"), "a short key")
        XCTAssertNil(PrairieControlPairingLink(url: URL(string: "prairie://item/abc?host=192.168.1.20&port=1&id=r&server=s")!))
    }

    /// A Roku takes the server's combined subtitle ordinal (external tracks
    /// first); the phone picks by FFmpeg stream index.
    func testARokuLaunchCarriesTheServersSubtitleOrdinal() throws {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let version = try decoder.decode(FileVersion.self, from: Data("""
        {
          "file_id": 7,
          "audio_tracks": [{ "index": 1, "codec": "aac" }, { "index": 2, "codec": "ac3" }],
          "subtitle_tracks": [
            { "index": 3, "codec": "subrip", "language": "eng" },
            { "index": 6, "codec": "srt", "language": "fra", "external": true, "external_path": "movie.fr.srt" },
            { "index": 5, "codec": "ass", "language": "spa" }
          ]
        }
        """.utf8))
        func launch(subtitle: Int?, audio: Int? = 1) -> PrairieControlPlaybackRequest {
            PrairieControlPlaybackRequest(contentId: "c", fileId: 7, audioTrackIndex: audio, subtitleTrackIndex: subtitle,
                startFromBeginning: false, resumePosition: 42, pinsVersion: true)
        }

        let converted = PrairieControlRokuLaunch.playback(launch(subtitle: 5), version: version)
        XCTAssertEqual(converted.subtitleTrackIndex, 2, "after one external and one earlier embedded track")
        XCTAssertEqual(converted.audioTrackIndex, 1, "the audio position is already the server's ordinal")
        XCTAssertEqual(converted.resumePosition, 42)
        XCTAssertEqual(converted.pinsVersion, true)
        XCTAssertEqual(PrairieControlRokuLaunch.playback(launch(subtitle: 3), version: version).subtitleTrackIndex, 1)
        XCTAssertEqual(PrairieControlRokuLaunch.playback(launch(subtitle: 6), version: version).subtitleTrackIndex, 0, "an external one")
        XCTAssertEqual(PrairieControlRokuLaunch.playback(launch(subtitle: -1), version: version).subtitleTrackIndex, -1, "off")
        XCTAssertNil(PrairieControlRokuLaunch.playback(launch(subtitle: nil), version: version).subtitleTrackIndex)
        XCTAssertNil(PrairieControlRokuLaunch.playback(launch(subtitle: 9), version: version).subtitleTrackIndex,
            "a stream the version doesn't list")
        XCTAssertNil(PrairieControlRokuLaunch.playback(launch(subtitle: 5), version: nil).subtitleTrackIndex,
            "no track list to convert against")
    }

    /// A plain advertisement with a paired Roku's ID can't move it to plain
    /// TCP; only a new pairing link drops the key. Never a TLS TV.
    func testAPairedRokuStaysSealedWhenAdvertisedPlain() {
        func target(_ transport: PrairieControlTransport) -> PrairieControlTarget {
            PrairieControlTarget(id: "roku-1", name: "Den Roku", endpoint: endpoint, serverId: "s", serverName: nil,
                protocolVersion: 2, transport: transport)
        }
        let key = Data(repeating: 7, count: PrairieControlSealed.keyBytes)

        let pinned = PrairieControlPairingKeys.pinned(target(.plain), key: key)
        XCTAssertEqual(pinned.transport, .sealed)
        XCTAssertEqual(pinned.keyId, PrairieControlSealed.keyId(key))
        XCTAssertEqual(PrairieControlPairingKeys.pinned(target(.plain), key: nil), target(.plain), "never paired")
        XCTAssertEqual(PrairieControlPairingKeys.pinned(target(.tls), key: key), target(.tls))
    }

    /// The track list read for a Roku subtitle pick belongs to the server
    /// and profile the launch started under; a launch whose scope changed
    /// during the read stops instead of using it.
    @MainActor
    func testARokuLaunchStopsWhenTheScopeChangesDuringItsDetailRead() async throws {
        let request = PrairieControlPlaybackRequest(contentId: "roku-scope-\(UUID().uuidString)", fileId: 7,
            audioTrackIndex: 1, subtitleTrackIndex: 5, startFromBeginning: false, resumePosition: nil,
            pinsVersion: true)
        var scopeChanged = false
        var reads = 0
        let fetch: (String) async -> ItemDetail? = { _ in
            reads += 1
            scopeChanged = true
            return nil
        }
        do {
            _ = try await PrairieControlClient.rokuPlayback(request, fetchDetail: fetch, ensureIdentity: {
                if scopeChanged { throw PrairieControlHandoffError.identityChanged }
            })
            XCTFail("a launch whose scope changed mid-read must not continue")
        } catch PrairieControlHandoffError.identityChanged {
        }
        XCTAssertEqual(reads, 1)

        let unchanged = try await PrairieControlClient.rokuPlayback(request, fetchDetail: { _ in nil }, ensureIdentity: {})
        XCTAssertNil(unchanged.subtitleTrackIndex, "no track list to convert against")
    }

    func testOnlyARokuAsksToHavePrairieOpened() {
        let roku = PrairieControlTarget(id: "r", name: "Den Roku", endpoint: endpoint, serverId: "s", serverName: nil,
            protocolVersion: 2, transport: .plain)
        let appleTV = PrairieControlTarget(id: "a", name: "Living Room", endpoint: endpoint, serverId: "s",
            serverName: nil, protocolVersion: 2)
        XCTAssertEqual(PrairieControlClient.unreachableMessage(for: roku), "Couldn't reach Den Roku. Open Prairie on your Roku.")
        XCTAssertEqual(PrairieControlClient.unreachableMessage(for: appleTV), "Couldn't reach Living Room.")
    }
}
