import Foundation

/// Settings reads always belong to the profile that started the request.
protocol SettingValueReader: AnyObject, Sendable {
    func contractCapabilities(requestIdentity: HTTPRequestIdentity) async -> SettingsCapabilitiesResult
    func effectiveValues(
        keys: [SettingKey],
        requestIdentity: HTTPRequestIdentity
    ) async throws -> EffectiveSettingValuesResponse
}

/// Keep stores for profile-only keys from accidentally writing device overrides.
protocol ProfileScopedSettingTransport: SettingValueReader {
    func putProfileValue(
        key: SettingKey,
        value: SettingJSONValue,
        requestIdentity: HTTPRequestIdentity
    ) async throws
}

/// Preferences with device overrides can set or clear a value at a specific scope.
protocol ScopedSettingTransport: SettingValueReader {
    func putValue(
        key: SettingKey,
        scope: SettingScopeIdentity,
        value: SettingJSONValue,
        requestIdentity: HTTPRequestIdentity
    ) async throws
    /// Throws SettingsAPIError.noValueAtScope if nothing was stored.
    func deleteValue(
        key: SettingKey,
        scope: SettingScopeIdentity,
        requestIdentity: HTTPRequestIdentity
    ) async throws
}

final class PrairieSettingTransport: ProfileScopedSettingTransport, ScopedSettingTransport {
    private let api: PrairieAPI

    init(api: PrairieAPI = .shared) {
        self.api = api
    }

    func contractCapabilities(requestIdentity: HTTPRequestIdentity) async -> SettingsCapabilitiesResult {
        await api.getContractCapabilities(requestIdentity: requestIdentity)
    }

    func effectiveValues(
        keys: [SettingKey],
        requestIdentity: HTTPRequestIdentity
    ) async throws -> EffectiveSettingValuesResponse {
        try await api.getEffectiveValues(keys: keys, requestIdentity: requestIdentity)
    }

    func putProfileValue(
        key: SettingKey,
        value: SettingJSONValue,
        requestIdentity: HTTPRequestIdentity
    ) async throws {
        try await putValue(key: key, scope: .profile, value: value, requestIdentity: requestIdentity)
    }

    func putValue(
        key: SettingKey,
        scope: SettingScopeIdentity,
        value: SettingJSONValue,
        requestIdentity: HTTPRequestIdentity
    ) async throws {
        try await api.putValue(key: key, scope: scope, value: value, requestIdentity: requestIdentity)
    }

    func deleteValue(
        key: SettingKey,
        scope: SettingScopeIdentity,
        requestIdentity: HTTPRequestIdentity
    ) async throws {
        try await api.deleteValue(key: key, scope: scope, requestIdentity: requestIdentity)
    }
}

// Compatibility names retained for Prairie's focused transport tests while
// the stores share the common settings transport.
typealias PrairieProfileScopedSettingTransport = PrairieSettingTransport
typealias PrairieTitleArtTransport = PrairieSettingTransport
typealias PrairieAdvisoryAgePreferenceTransport = PrairieSettingTransport
typealias TitleArtTransport = ScopedSettingTransport

extension ProfileScopedSettingTransport {
    func effectiveValue(requestIdentity: HTTPRequestIdentity) async throws -> EffectiveSettingValuesResponse {
        try await effectiveValues(keys: [.catalogShowAdvisoryAge], requestIdentity: requestIdentity)
    }

    func putValue(_ enabled: Bool, requestIdentity: HTTPRequestIdentity) async throws {
        try await putProfileValue(
            key: .catalogShowAdvisoryAge,
            value: .bool(enabled),
            requestIdentity: requestIdentity
        )
    }
}
