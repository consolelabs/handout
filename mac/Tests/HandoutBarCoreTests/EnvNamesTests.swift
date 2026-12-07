import XCTest
@testable import HandoutBarCore

/// The app's own debug and shots variables take the handout name first and the share name
/// second; a set handout name wins even when empty, the same rule the CLI follows.
final class EnvNamesTests: XCTestCase {
    func testTheHandoutNameWinsOverTheShareName() {
        let env = ["HANDOUT_FAKE_DIR": "/new", "SHARE_FAKE_DIR": "/old"]
        XCTAssertEqual(EnvNames.value("HANDOUT_FAKE_DIR", fallback: "SHARE_FAKE_DIR", in: env), "/new")
    }

    func testTheShareNameIsTheFallback() {
        XCTAssertEqual(EnvNames.value("HANDOUT_FAKE_DIR", fallback: "SHARE_FAKE_DIR", in: ["SHARE_FAKE_DIR": "/old"]), "/old")
    }

    func testASetButEmptyHandoutNameStillWins() {
        let env = ["HANDOUT_FAKE_DIR": "", "SHARE_FAKE_DIR": "/old"]
        XCTAssertEqual(EnvNames.value("HANDOUT_FAKE_DIR", fallback: "SHARE_FAKE_DIR", in: env), "")
    }

    func testNilWhenNeitherIsSet() {
        XCTAssertNil(EnvNames.value("HANDOUT_FAKE_DIR", fallback: "SHARE_FAKE_DIR", in: [:]))
    }
}
