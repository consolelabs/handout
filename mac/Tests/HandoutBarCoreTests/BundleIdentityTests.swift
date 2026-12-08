import XCTest
@testable import HandoutBarCore

/// The app keeps its bundle id across the module rename: macOS keys file permissions, the
/// `UserDefaults` domain, open at login and notifications on it, and the cask quits the old
/// app by it. The executable name is free to change; the id is not.
final class BundleIdentityTests: XCTestCase {
    private func infoPlist() throws -> [String: Any] {
        // .../mac/Tests/HandoutBarCoreTests/<this file> -> .../mac/Info.plist
        let plist = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Info.plist")
        let data = try Data(contentsOf: plist)
        return try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
    }

    func testTheBundleIdentifierIsTheShareEraOneInPlistAndConstant() throws {
        let info = try infoPlist()
        XCTAssertEqual(info["CFBundleIdentifier"] as? String, "foundation.d.share.bar")
        XCTAssertEqual(HandoutBarIdentity.bundleID, "foundation.d.share.bar")
    }

    func testTheExecutableIsRenamed() throws {
        XCTAssertEqual(try infoPlist()["CFBundleExecutable"] as? String, "HandoutBar")
    }

    func testTheAppIsNamedHandoutWithoutBar() throws {
        let info = try infoPlist()
        XCTAssertEqual(info["CFBundleName"] as? String, "Handout")
        XCTAssertEqual(info["CFBundleDisplayName"] as? String, "Handout")
    }

    func testNoPlistStringSaysHandoutBar() throws {
        for (key, value) in try infoPlist() {
            if let text = value as? String {
                XCTAssertFalse(text.contains("Handout Bar"), "\(key) still says Handout Bar")
            }
        }
    }
}
