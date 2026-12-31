import Foundation

/// The fields a list row needs from an item's card: its title and poster.
struct APIv2ItemCard: Decodable, Hashable {
    let contentId: String
    let title: String
    @ArtworkURL var posterUrl: String? = nil
    let posterThumbhash: String?
}

/// The cards of a batch read. IDs the server has no visible item for are in
/// `missingIds` instead.
struct APIv2ItemCardBatch: Decodable {
    let items: [APIv2ItemCard]
    let missingIds: [String]
}

extension APIv2Client {
    /// The most IDs the server takes in one batch.
    static let itemCardBatchLimit = 100

    /// Cards for up to `itemCardBatchLimit` distinct items in one request, for
    /// lists that hold only IDs.
    func itemCards(ids: [String], artwork: [String: String],
                   auth: CapturedOrdinaryRequestAuth) async throws -> APIv2ItemCardBatch {
        struct Body: Encodable { let ids: [String] }
        try await gate()
        let identity = try await checkedProfileIdentity(auth)
        let raw = try await sendProfileRequest("POST", path: "/api/v2/catalog/items/batch", query: artwork,
            body: Self.snakeCaseEncoder.encode(Body(ids: ids)), identity: identity, auth: auth)
        guard raw.statusCode == 200 else { throw APIv2Error.httpStatus(raw.statusCode) }
        return try HTTPClient.makeJSONDecoder(artworkServerURL: raw.url).decode(APIv2ItemCardBatch.self, from: raw.data)
    }
}
