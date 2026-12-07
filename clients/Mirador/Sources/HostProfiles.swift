import Combine
import Foundation

/// Non-secret connection metadata. Credentials are deliberately kept out of this Codable value.
struct HostProfile: Codable, Equatable, Identifiable {
    let id: UUID
    var name: String
    var host: String
    var port: Int

    init(id: UUID = UUID(), name: String, host: String, port: Int) {
        self.id = id
        self.name = name
        self.host = host
        self.port = port
    }

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        (1...65_535).contains(port)
    }
}

protocol ProfileCredentialStoring {
    func token(for profileID: UUID) throws -> String?
    func save(token: String, for profileID: UUID) throws
    func removeToken(for profileID: UUID) throws
}

struct LegacyConnection {
    let profile: HostProfile
    let token: String
}

/// Owns only non-secret profile metadata in UserDefaults. Tokens are requested from an injected
/// credential store, which is Keychain-backed in the application and fake-backed in tests.
@MainActor
final class ProfileStore: ObservableObject {
    @Published private(set) var profiles: [HostProfile]
    @Published private(set) var selectedID: UUID?
    @Published private(set) var migrationError: String?
    @Published private(set) var legacyRecovery: LegacyConnection?

    private let defaults: UserDefaults
    private let credentials: ProfileCredentialStoring
    private let profilesKey = "mirador.profiles.v1"
    private let selectedKey = "mirador.selected-profile.v1"
    private let legacyHostKey = "mirador.host"
    private let legacyPortKey = "mirador.port"
    private let legacyTokenKey = "mirador.token"

    init(defaults: UserDefaults = .standard, credentials: ProfileCredentialStoring) {
        self.defaults = defaults
        self.credentials = credentials
        profiles = Self.loadProfiles(defaults: defaults, key: profilesKey)
        selectedID = defaults.string(forKey: selectedKey).flatMap(UUID.init(uuidString:))
        if selectedID == nil || !profiles.contains(where: { $0.id == selectedID }) {
            selectedID = profiles.first?.id
        }
        migrateLegacyIfNeeded()
    }

    var selectedProfile: HostProfile? {
        profiles.first { $0.id == selectedID }
    }

    func select(_ id: UUID) {
        guard profiles.contains(where: { $0.id == id }) else { return }
        selectedID = id
        defaults.set(id.uuidString, forKey: selectedKey)
    }

    func token(for profile: HostProfile) throws -> String {
        try credentials.token(for: profile.id) ?? ""
    }

    @discardableResult
    func save(profile: HostProfile, token: String) throws -> HostProfile {
        guard profile.isValid else { throw ProfileStoreError.invalidProfile }
        // Persist the credential first: metadata without a requested token is harmless, while a
        // token in UserDefaults would not be.
        try credentials.save(token: token, for: profile.id)
        if let index = profiles.firstIndex(where: { $0.id == profile.id }) {
            profiles[index] = profile
        } else {
            profiles.append(profile)
        }
        select(profile.id)
        persistMetadata()
        return profile
    }

    func delete(_ profile: HostProfile) throws {
        try credentials.removeToken(for: profile.id)
        profiles.removeAll { $0.id == profile.id }
        if selectedID == profile.id {
            selectedID = profiles.first?.id
        }
        persistMetadata()
    }

    /// Retry only the old singleton migration; the old values stay intact until this succeeds.
    func retryLegacyMigration() {
        migrationError = nil
        legacyRecovery = nil
        migrateLegacyIfNeeded()
    }

    private func persistMetadata() {
        let data = try? JSONEncoder().encode(profiles)
        defaults.set(data, forKey: profilesKey)
        if let selectedID {
            defaults.set(selectedID.uuidString, forKey: selectedKey)
        } else {
            defaults.removeObject(forKey: selectedKey)
        }
    }

    private static func loadProfiles(defaults: UserDefaults, key: String) -> [HostProfile] {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode([HostProfile].self, from: data)
        else { return [] }
        return decoded
    }

    private func migrateLegacyIfNeeded() {
        // Never overwrite an already-established profile collection.
        guard profiles.isEmpty,
              defaults.object(forKey: legacyHostKey) != nil || defaults.object(forKey: legacyPortKey) != nil ||
                defaults.object(forKey: legacyTokenKey) != nil
        else { return }

        let host = (defaults.string(forKey: legacyHostKey) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let portText = (defaults.string(forKey: legacyPortKey) ?? "8787").trimmingCharacters(in: .whitespacesAndNewlines)
        let token = defaults.string(forKey: legacyTokenKey) ?? ""
        guard let port = Int(portText), !host.isEmpty else {
            migrationError = "Your previous Mac settings are unchanged. Add a Mac with its host and a port from 1 to 65535 to recover the connection."
            return
        }
        let profile = HostProfile(name: "Studio", host: host, port: port)
        guard profile.isValid else {
            migrationError = "Your previous Mac settings have an invalid port. Enter a port from 1 to 65535 to recover them."
            return
        }
        do {
            try credentials.save(token: token, for: profile.id)
            profiles = [profile]
            select(profile.id)
            persistMetadata()
            // The secret is removed only after Keychain persistence and metadata persistence.
            defaults.removeObject(forKey: legacyTokenKey)
            defaults.removeObject(forKey: legacyHostKey)
            defaults.removeObject(forKey: legacyPortKey)
        } catch {
            legacyRecovery = LegacyConnection(profile: profile, token: token)
            migrationError = "Mirador could not secure your existing token. Your previous connection is unchanged; unlock Keychain and try again."
        }
    }
}

enum ProfileStoreError: LocalizedError {
    case invalidProfile

    var errorDescription: String? {
        switch self {
        case .invalidProfile: return "Enter a Mac name, host, and a port from 1 to 65535."
        }
    }
}
