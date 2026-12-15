import Foundation

/// Narrow host stub for session stores whose production refresh work belongs
/// to the app's startup coordinator and is outside the networking test host.
@MainActor
enum StartupContentPrefetcher {
    struct ForegroundProfiles {
        func values() async throws -> [UserProfile] { [] }
    }

    static func fetchProfiles() async throws -> [UserProfile] { [] }
    static func invalidateLibraries(keepSnapshot: Bool = false) {}
    static func invalidateProfiles() {}
    static func fetchUserLibraries(reusingRecent: Bool = false) async throws {}
}
