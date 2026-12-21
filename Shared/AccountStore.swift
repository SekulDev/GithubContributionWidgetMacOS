import CryptoKit
import Foundation
import Security

nonisolated struct GitHubAccount: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let login: String
    let name: String?
    let avatarURL: URL?
    var needsReauthorization = false
}

nonisolated enum AccountStoreError: LocalizedError, Equatable {
    case secureEnclaveUnavailable
    case accountNotFound
    case reauthorizationRequired
    case lockTimeout

    var errorDescription: String? {
        switch self {
        case .secureEnclaveUnavailable:
            "This Mac has no Secure Enclave, which is required to store GitHub tokens."
        case .accountNotFound:
            "This account is no longer signed in."
        case .reauthorizationRequired:
            "This account has to be connected again."
        case .lockTimeout:
            "The account storage is busy. Please try again."
        }
    }
}

nonisolated struct AccountStore: Sendable {
    static let shared = AccountStore(
        directory: unsandboxedHomeDirectory.appending(
            path: "Library/Application Support/\(Config.storageDirectoryName)",
            directoryHint: .isDirectory
        )
    )

    let directory: URL

    private struct Record: Codable {
        var account: GitHubAccount
        var tokens: GitHubTokens
    }

    func accounts() throws -> [GitHubAccount] {
        try load().map(\.account)
    }

    func save(_ account: GitHubAccount, tokens: GitHubTokens) async throws {
        try await withLock {
            var records = (try? load()) ?? []
            let record = Record(account: account, tokens: tokens)
            if let index = records.firstIndex(where: {
                $0.account.id == account.id
            }) {
                records[index] = record
            } else {
                records.append(record)
            }
            try write(records)
        }
    }

    func remove(id: String) async throws {
        try await withLock {
            try write(load().filter { $0.account.id != id })
        }
    }

    func accessToken(for id: String, rejected: String? = nil) async throws
        -> String
    {
        if let token = try usableToken(in: load(), id: id, rejected: rejected) {
            return token
        }

        let uncancellableRefresh = Task {
            let activity = ProcessInfo.processInfo.beginActivity(
                options: .userInitiated,
                reason: "Refreshing GitHub token"
            )
            defer { ProcessInfo.processInfo.endActivity(activity) }

            return try await withLock {
                try await refreshToken(for: id, rejected: rejected)
            }
        }
        return try await uncancellableRefresh.value
    }

    func renewIdleTokens() async {
        let threshold = Date(timeIntervalSinceNow: 150 * 24 * 60 * 60)
        let idle = ((try? load()) ?? []).filter {
            guard let expiry = $0.tokens.refreshTokenExpiresAt else {
                return false
            }
            return !$0.account.needsReauthorization && expiry < threshold
        }
        for record in idle {
            _ = try? await accessToken(for: record.account.id)
        }
    }

    private func refreshToken(for id: String, rejected: String?) async throws
        -> String
    {
        var records = try load()
        if let token = try usableToken(
            in: records,
            id: id,
            rejected: rejected
        ) {
            return token
        }
        guard let index = records.firstIndex(where: { $0.account.id == id })
        else { throw AccountStoreError.accountNotFound }

        do {
            guard let refreshToken = records[index].tokens.refreshToken else {
                throw GitHubAuthError.badRefreshToken
            }
            records[index].tokens = try await GitHubAuth.refresh(refreshToken)
            try write(records)
            return records[index].tokens.accessToken
        } catch GitHubAuthError.badRefreshToken {
            records[index].account.needsReauthorization = true
            try write(records)
            throw AccountStoreError.reauthorizationRequired
        }
    }

    private func usableToken(
        in records: [Record],
        id: String,
        rejected: String?
    ) throws -> String? {
        guard let record = records.first(where: { $0.account.id == id }) else {
            throw AccountStoreError.accountNotFound
        }
        guard !record.account.needsReauthorization else {
            throw AccountStoreError.reauthorizationRequired
        }
        let expiry = record.tokens.accessTokenExpiresAt ?? .distantFuture
        guard record.tokens.accessToken != rejected,
            expiry.timeIntervalSinceNow > 5 * 60
        else { return nil }
        return record.tokens.accessToken
    }

    private struct SealedFile: Codable {
        let key: Data
        let encapsulatedKey: Data
        let ciphertext: Data
    }

    private static let cipherSuite = HPKE.Ciphersuite
        .P256_SHA256_AES_GCM_256
    private static let hpkeInfo = Data("GithubContributionWidget.accounts".utf8)

    private var fileURL: URL { directory.appending(path: "accounts.sealed") }

    private func load() throws -> [Record] {
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch CocoaError.fileReadNoSuchFile {
            return []
        }
        let sealed = try JSONDecoder().decode(SealedFile.self, from: data)
        var recipient = try HPKE.Recipient(
            privateKey: SecureEnclave.P256.KeyAgreement.PrivateKey(
                dataRepresentation: sealed.key
            ),
            ciphersuite: Self.cipherSuite,
            info: Self.hpkeInfo,
            encapsulatedKey: sealed.encapsulatedKey
        )
        return try JSONDecoder().decode(
            [Record].self,
            from: recipient.open(sealed.ciphertext)
        )
    }

    private func write(_ records: [Record]) throws {
        guard SecureEnclave.isAvailable else {
            throw AccountStoreError.secureEnclaveUnavailable
        }
        var error: Unmanaged<CFError>?
        guard
            let access = SecAccessControlCreateWithFlags(
                nil,
                kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
                .privateKeyUsage,
                &error
            )
        else { throw error!.takeRetainedValue() }

        let key = try SecureEnclave.P256.KeyAgreement.PrivateKey(
            accessControl: access
        )
        var sender = try HPKE.Sender(
            recipientKey: key.publicKey,
            ciphersuite: Self.cipherSuite,
            info: Self.hpkeInfo
        )
        let sealed = SealedFile(
            key: key.dataRepresentation,
            encapsulatedKey: sender.encapsulatedKey,
            ciphertext: try sender.seal(JSONEncoder().encode(records))
        )
        try JSONEncoder().encode(sealed).write(to: fileURL, options: .atomic)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o600],
            ofItemAtPath: fileURL.path
        )
    }

    private func withLock<T>(_ body: () async throws -> T) async throws -> T {
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        let descriptor = open(
            directory.appending(path: "lock").path,
            O_CREAT | O_RDWR | O_CLOEXEC,
            0o600
        )
        guard descriptor >= 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        defer { close(descriptor) }

        let deadline = Date(timeIntervalSinceNow: 45)
        while flock(descriptor, LOCK_EX | LOCK_NB) != 0 {
            guard Date() < deadline else { throw AccountStoreError.lockTimeout }
            try await Task.sleep(for: .milliseconds(100))
        }
        return try await body()
    }

    private static var unsandboxedHomeDirectory: URL {
        guard let home = getpwuid(getuid())?.pointee.pw_dir else {
            return .homeDirectory
        }
        return URL(filePath: String(cString: home), directoryHint: .isDirectory)
    }
}
