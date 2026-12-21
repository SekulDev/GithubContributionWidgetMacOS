import Foundation

extension URL {
    static let selfHosted = URL(string: "https://gitlab.example.com")!
}

extension Account {
    static let github = Account(
        id: "1",
        provider: .github,
        login: "octocat",
        name: "The Octocat",
        avatarURL: nil
    )

    static let gitlab = Account(
        id: "gitlab:https://gitlab.example.com:1",
        provider: .gitlab(instance: .selfHosted, clientID: "app-id"),
        login: "tanuki",
        name: nil,
        avatarURL: nil
    )
}

extension OAuthTokens {
    static func fixture(
        access: String = "access",
        expiresIn: TimeInterval? = 60 * 60,
        refresh: String? = "refresh",
        refreshExpiresIn: TimeInterval? = nil
    ) -> OAuthTokens {
        OAuthTokens(
            accessToken: access,
            accessTokenExpiresAt: expiresIn.map(
                Date.init(timeIntervalSinceNow:)),
            refreshToken: refresh,
            refreshTokenExpiresAt: refreshExpiresIn.map(
                Date.init(timeIntervalSinceNow:)
            )
        )
    }
}

extension DeviceCode {
    static func fixture(expiresIn: Int = 60, interval: Int = 0) -> DeviceCode {
        DeviceCode(
            deviceCode: "device",
            userCode: "ABCD-1234",
            verificationUri: .selfHosted,
            verificationUriComplete: nil,
            expiresIn: expiresIn,
            interval: interval
        )
    }
}

@discardableResult
func withTemporaryStore<T>(
    isolation: isolated (any Actor)? = #isolation,
    _ operation: (AccountStore) async throws -> T
) async throws -> T {
    let directory = URL.temporaryDirectory.appending(
        path: "AccountStoreTests-\(UUID().uuidString)",
        directoryHint: .isDirectory
    )
    defer { try? FileManager.default.removeItem(at: directory) }
    return try await operation(AccountStore(directory: directory))
}
