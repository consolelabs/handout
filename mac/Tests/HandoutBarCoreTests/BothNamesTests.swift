import XCTest
@testable import HandoutBarCore

/// The app sends `ERROR_JSON`, `PROGRESS`, `CLIPBOARD` and `MINTER_TOKEN` under both the
/// handout and the share name, so a new app works with an older CLI, and a stray empty
/// `HANDOUT_X` in the app's own environment cannot hide a `SHARE_X` the app set.
final class BothNamesTests: XCTestCase {
    func testAShareNameGainsItsHandoutTwin() {
        let sent = CLI.bothNames(["SHARE_ERROR_JSON": "1", "SHARE_PROGRESS": "1"])
        XCTAssertEqual(sent["HANDOUT_ERROR_JSON"], "1")
        XCTAssertEqual(sent["HANDOUT_PROGRESS"], "1")
        XCTAssertEqual(sent["SHARE_ERROR_JSON"], "1")
        XCTAssertEqual(sent["SHARE_PROGRESS"], "1")
    }

    func testAHandoutNameGainsItsShareTwin() {
        let sent = CLI.bothNames(["HANDOUT_MINTER_TOKEN": "tok"])
        XCTAssertEqual(sent["SHARE_MINTER_TOKEN"], "tok")
        XCTAssertEqual(sent["HANDOUT_MINTER_TOKEN"], "tok")
    }

    func testTheHandoutValueWinsWhenBothAreGiven() {
        let sent = CLI.bothNames(["HANDOUT_PROGRESS": "1", "SHARE_PROGRESS": "0"])
        XCTAssertEqual(sent["HANDOUT_PROGRESS"], "1")
        XCTAssertEqual(sent["SHARE_PROGRESS"], "1")
    }

    func testOtherVariablesPassUntouched() {
        let sent = CLI.bothNames(["CLOUDFLARE_API_TOKEN": "x", "HANDOUT_ROOT": "/r"])
        XCTAssertEqual(sent, ["CLOUDFLARE_API_TOKEN": "x", "HANDOUT_ROOT": "/r"])
    }

    func testASpawnedVerbSeesBothNamesEvenOverAnEmptyInheritedOne() async throws {
        let script = "#!/bin/sh\nprintf '%s|%s|%s|%s' \"${HANDOUT_ERROR_JSON-unset}\" \"${SHARE_ERROR_JSON-unset}\" \"${HANDOUT_PROGRESS-unset}\" \"${SHARE_PROGRESS-unset}\"\n"
        setenv("SHARE_BIN", try writeStubScript(script), 1)
        unsetenv("HANDOUT_BIN")
        setenv("HANDOUT_PROGRESS", "", 1)
        defer { unsetenv("SHARE_BIN"); unsetenv("HANDOUT_PROGRESS") }
        let job = CLI.spawnCancellable(["x"], environment: ["SHARE_ERROR_JSON": "1", "SHARE_PROGRESS": "1"]) { _ in }
        let result = await job.result
        XCTAssertEqual(result.stdout, "1|1|1|1")
    }
}
