import XCTest

@MainActor
final class ProfileStoreTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var credentials: FakeCredentials!

    override func setUp() {
        super.setUp()
        suiteName = "ProfileStoreTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
        credentials = FakeCredentials()
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testMigratesLegacyTokenIntoCredentialStoreBeforeRemovingLegacyKeys() throws {
        defaults.set("studio.local", forKey: "mirador.host")
        defaults.set("8787", forKey: "mirador.port")
        defaults.set("legacy-token", forKey: "mirador.token")

        let store = ProfileStore(defaults: defaults, credentials: credentials)

        let profile = try XCTUnwrap(store.selectedProfile)
        XCTAssertEqual(profile.name, "Studio")
        XCTAssertEqual(profile.host, "studio.local")
        XCTAssertEqual(profile.port, 8787)
        XCTAssertEqual(try credentials.token(for: profile.id), "legacy-token")
        XCTAssertNil(defaults.object(forKey: "mirador.token"))
        XCTAssertNil(defaults.object(forKey: "mirador.host"))
        XCTAssertNil(defaults.object(forKey: "mirador.port"))
        XCTAssertNil(store.migrationError)
    }

    func testFailedMigrationRetainsWorkingLegacyValuesAndOffersRecovery() throws {
        defaults.set("studio.local", forKey: "mirador.host")
        defaults.set("8787", forKey: "mirador.port")
        defaults.set("legacy-token", forKey: "mirador.token")
        credentials.shouldFailSaves = true

        let store = ProfileStore(defaults: defaults, credentials: credentials)

        XCTAssertTrue(store.profiles.isEmpty)
        XCTAssertEqual(defaults.string(forKey: "mirador.token"), "legacy-token")
        XCTAssertEqual(store.legacyRecovery?.profile.host, "studio.local")
        XCTAssertEqual(store.legacyRecovery?.token, "legacy-token")
        XCTAssertNotNil(store.migrationError)
    }

    func testProfilesKeepIndependentCredentialsAndDeleteOnlyRequestedProfile() throws {
        let store = ProfileStore(defaults: defaults, credentials: credentials)
        let studio = HostProfile(name: "Studio", host: "studio.local", port: 8787)
        let work = HostProfile(name: "Work Mac", host: "work.local", port: 8788)
        try store.save(profile: studio, token: "studio-secret")
        try store.save(profile: work, token: "work-secret")

        XCTAssertEqual(try store.token(for: studio), "studio-secret")
        XCTAssertEqual(try store.token(for: work), "work-secret")
        try store.delete(work)

        XCTAssertEqual(try store.token(for: studio), "studio-secret")
        XCTAssertNil(try credentials.token(for: work.id))
        XCTAssertEqual(store.profiles, [studio])
        XCTAssertEqual(store.selectedID, studio.id)
        let metadata = try XCTUnwrap(defaults.data(forKey: "mirador.profiles.v1"))
        XCTAssertFalse(String(decoding: metadata, as: UTF8.self).contains("secret"))
    }

    func testRejectsInvalidPortWithoutPersistingAnything() {
        let store = ProfileStore(defaults: defaults, credentials: credentials)
        XCTAssertThrowsError(try store.save(profile: HostProfile(name: "Studio", host: "host", port: 0), token: "x"))
        XCTAssertTrue(store.profiles.isEmpty)
        XCTAssertTrue(credentials.tokens.isEmpty)
    }
}

@MainActor
final class SessionSwitchCoordinatorTests: XCTestCase {
    func testActivatingSecondSessionStopsFirstBeforeItCanRemainActive() {
        let coordinator = SessionSwitchCoordinator<FakeSession>()
        let studio = FakeSession()
        let work = FakeSession()

        coordinator.activate(studio)
        coordinator.activate(work)

        XCTAssertEqual(studio.stopCount, 1)
        XCTAssertEqual(work.stopCount, 0)
        XCTAssertTrue(coordinator.active === work)
    }

    func testLeavingSessionStopsTheOnlyActiveSession() {
        let coordinator = SessionSwitchCoordinator<FakeSession>()
        let session = FakeSession()
        coordinator.activate(session)

        coordinator.leaveActiveSession()

        XCTAssertEqual(session.stopCount, 1)
        XCTAssertNil(coordinator.active)
    }
}

private final class FakeCredentials: ProfileCredentialStoring {
    enum Failure: Error { case unavailable }
    var tokens: [UUID: String] = [:]
    var shouldFailSaves = false

    func token(for profileID: UUID) throws -> String? { tokens[profileID] }
    func save(token: String, for profileID: UUID) throws {
        if shouldFailSaves { throw Failure.unavailable }
        tokens[profileID] = token
    }
    func removeToken(for profileID: UUID) throws { tokens.removeValue(forKey: profileID) }
}

@MainActor
private final class FakeSession: StoppableSession {
    private(set) var stopCount = 0
    func stop() { stopCount += 1 }
}
