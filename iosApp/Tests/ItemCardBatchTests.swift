import Foundation
import XCTest
@testable import Prairie

/// The batch card read behind lists that hold only item IDs.
final class ItemCardBatchTests: XCTestCase {
    private static let path = "/api/v2/catalog/items/batch"

    private func client(stub: APIv2TestStub) async throws -> PrairieAPI {
        let name = "ItemCardBatchTests.\(UUID().uuidString)"
        let suite = try XCTUnwrap(UserDefaults(suiteName: name))
        addTeardownBlock { UserDefaults().removePersistentDomain(forName: name) }
        let tokens = TokenStore(keychain: SharedKeychain(service: name, accessGroup: nil),
            defaults: SharedDefaults(suite: suite, standard: suite))
        await tokens.switchActiveServer(serverId: "cards-test")
        await tokens.setServerUrl("https://cards.example")
        await tokens.setProfileId("profile-one")
        let http = HTTPClient(session: stub.makeSession(), tokenStore: tokens)
        return PrairieAPI(http: http, tokenStore: tokens)
    }

    func testSeveralItemsTakeOneRequest() async throws {
        let stub = APIv2TestStub()
        stub.reply(path: Self.path, 200, #"""
        {"items":[
          {"content_id":"series:a","type":"series","title":"Alpha","poster_url":"https://cards.example/a.jpg","poster_thumbhash":"hash"},
          {"content_id":"series:b","type":"series","title":"Beta"}
        ],"missing_ids":["series:gone"]}
        """#)
        let ids = ["series:a", "series:b", "series:gone"]

        let answer = try await client(stub: stub).itemCards(contentIds: ids)
        let cards = try XCTUnwrap(answer)

        XCTAssertEqual(cards.map(\.contentId), ["series:a", "series:b"])
        XCTAssertEqual(cards.map(\.title), ["Alpha", "Beta"])
        XCTAssertEqual(cards[0].posterThumbhash, "hash")
        XCTAssertNotNil(cards[0].posterUrl)
        XCTAssertNil(cards[1].posterUrl)
        let sent = stub.requests.filter { $0.path.hasPrefix("/api/v2/catalog/items") }
        XCTAssertEqual(sent.count, 1)
        XCTAssertEqual(sent.first?.method, "POST")
        let body = try XCTUnwrap(sent.first?.body)
        XCTAssertEqual(try JSONDecoder().decode([String: [String]].self, from: body), ["ids": ids])
    }

    func testAServerWithoutTheRouteAnswersNil() async throws {
        for status in [404, 405, 501] {
            let stub = APIv2TestStub()
            stub.reply(path: Self.path, status, #"{"type":"about:blank","title":"No route","status":\#(status)}"#)
            let cards = try await client(stub: stub).itemCards(contentIds: ["series:a"])
            XCTAssertNil(cards, "\(status)")
        }
    }

    func testOtherFailuresThrow() async throws {
        let stub = APIv2TestStub()
        stub.reply(path: Self.path, 500, #"{"type":"about:blank","title":"Broken","status":500}"#)
        let api = try await client(stub: stub)
        do {
            _ = try await api.itemCards(contentIds: ["series:a"])
            XCTFail("a server error must not look like a missing route")
        } catch {}
    }

    /// The read only looks items up, so an expired session refreshes and
    /// sends it again.
    func testTheBatchReadIsSafeToSendAgain() {
        XCTAssertEqual(
            APIv2MutationCatalog.operation(method: "POST", path: Self.path)?.retrySafety,
            .naturalIdempotent
        )
    }
}
