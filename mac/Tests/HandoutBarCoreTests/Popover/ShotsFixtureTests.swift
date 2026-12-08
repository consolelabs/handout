import XCTest
@testable import HandoutBarCore

/// The screenshot step files drive a live desktop, so `swift test` cannot run them. This reads them
/// as text and checks every control they click or find against the identifiers the app declares, and
/// every in-app hook step against `ShotsHooks`, so a renamed or removed control fails here, not in a
/// capture run.
final class ShotsFixtureTests: XCTestCase {
    private let mac = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private var fixtures: URL { mac.appendingPathComponent("Tests/fixtures") }

    /// Step files that click a Mine/Team switch the calm popover no longer has: another member's
    /// link is not reachable in it. They are retired surface, not stale ids to fix.
    private let retired: Set<String> = ["admin-mine-team", "copy-warning", "row-menu-other"]

    // MARK: reading

    private func read(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }

    private func files(_ folder: String, ext: String) throws -> [URL] {
        let dir = fixtures.appendingPathComponent(folder)
        return try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == ext }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    private func lines(_ text: String) -> [String] {
        text.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty && !$0.hasPrefix("#") }
    }

    /// Every string literal of the app's sources, as a regex where each `\(...)` matches anything.
    private func identifierPatterns() throws -> [NSRegularExpression] {
        let root = mac.appendingPathComponent("Sources/HandoutBar")
        var patterns: [NSRegularExpression] = []
        let walker = try XCTUnwrap(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
        for case let url as URL in walker where url.pathExtension == "swift" {
            let chars = Array(try read(url))
            var i = 0
            while i < chars.count {
                guard chars[i] == "\"" else { i += 1; continue }
                var pattern = "^"
                var literal = ""
                i += 1
                while i < chars.count, chars[i] != "\"", chars[i] != "\n" {
                    if chars[i] == "\\", i + 1 < chars.count, chars[i + 1] == "(" {
                        pattern += NSRegularExpression.escapedPattern(for: literal) + ".+"
                        literal = ""
                        var depth = 0
                        i += 1
                        repeat {
                            if chars[i] == "(" { depth += 1 } else if chars[i] == ")" { depth -= 1 }
                            i += 1
                        } while depth > 0 && i < chars.count
                    } else if chars[i] == "\\", i + 1 < chars.count {
                        literal.append(chars[i + 1])
                        i += 2
                    } else {
                        literal.append(chars[i])
                        i += 1
                    }
                }
                pattern += NSRegularExpression.escapedPattern(for: literal) + "$"
                // An identifier starts with literal text; a string that opens with an interpolation matches anything.
                if !pattern.hasPrefix("^.+"), let regex = try? NSRegularExpression(pattern: pattern) { patterns.append(regex) }
                i += 1
            }
        }
        return patterns
    }

    private func declared(_ id: String, in patterns: [NSRegularExpression]) -> Bool {
        let range = NSRange(id.startIndex..., in: id)
        return patterns.contains { $0.firstMatch(in: id, range: range) != nil }
    }

    /// The control names a popover step file clicks or looks for.
    private func controls(_ url: URL) throws -> [String] {
        try lines(read(url)).compactMap { line in
            for verb in ["click-once ", "click ", "find "] where line.hasPrefix(verb) { return String(line.dropFirst(verb.count)) }
            return nil
        }.filter { $0 != "status-item" }
    }

    // MARK: popover step files

    func testEveryControlOfALivePopoverStepFileExistsInTheApp() throws {
        let patterns = try identifierPatterns()
        let all = try files("popover/steps", ext: "steps") + files("steps", ext: "steps")
        var checked = 0
        for url in all {
            let name = url.deletingPathExtension().lastPathComponent
            let text = try read(url)
            if retired.contains(name) || lines(text).contains("negative") { continue }
            for control in try controls(url) {
                XCTAssertTrue(declared(control, in: patterns), "\(name).steps: no control `\(control)` in mac/Sources/HandoutBar")
                checked += 1
            }
        }
        XCTAssertGreaterThan(checked, 30, "the scan found the step files")
    }

    func testTheRetiredStepFilesAreExactlyTheOnesNeedingTheMineTeamSwitch() throws {
        let patterns = try identifierPatterns()
        XCTAssertFalse(declared("scope-team", in: patterns), "the calm popover has no Mine/Team switch")
        XCTAssertFalse(declared("scope-mine", in: patterns))
        var found: Set<String> = []
        for url in try files("popover/steps", ext: "steps") {
            if try controls(url).contains(where: { $0.hasPrefix("scope-") }) { found.insert(url.deletingPathExtension().lastPathComponent) }
        }
        XCTAssertEqual(found, retired, "a step file that needs scope-* is retired; one that no longer does leaves this list")
    }

    func testThePopoverFilesNoLongerLookForTheOldSearchAndShowAll() throws {
        for name in ["calm-popover", "search", "row-menu-own"] {
            let controls = try controls(fixtures.appendingPathComponent("popover/steps/\(name).steps"))
            XCTAssertFalse(controls.contains("search") || controls.contains("show-all") || controls.contains("click search"), name)
        }
    }

    // MARK: in-app hook scripts

    func testEveryHookStepOfAShotFileIsKnownToShotsHooks() throws {
        let hooks = try read(mac.appendingPathComponent("Sources/HandoutBar/Settings/ShotsHooks.swift"))
        let known = try NSRegularExpression(pattern: "case ((?:\"[^\"]+\"(?:,\\s*)?)+):")
        var names: Set<String> = []
        for match in known.matches(in: hooks, range: NSRange(hooks.startIndex..., in: hooks)) {
            let group = String(hooks[Range(match.range(at: 1), in: hooks)!])
            for token in group.split(separator: ",") { names.insert(token.trimmingCharacters(in: CharacterSet(charactersIn: " \""))) }
        }
        XCTAssertTrue(names.isSuperset(of: ["links", "lmode", "diag", "tab", "mload"]))
        for url in try files("settings/steps", ext: "shot") {
            let script = lines(try read(url)).first { $0.hasPrefix("script ") }.map { String($0.dropFirst("script ".count)) } ?? ""
            for step in script.split(separator: ",") {
                let name = step.prefix { $0 != ":" && $0 != "=" }
                XCTAssertTrue(names.contains(String(name)), "\(url.lastPathComponent): ShotsHooks has no step `\(name)`")
            }
        }
    }

    // MARK: the seven capture targets

    func testTheSevenCaptureTargetsExistAndDriveTheNewSurfaces() throws {
        func shots(_ url: URL) throws -> [String] {
            try lines(read(url)).compactMap { $0.hasPrefix("shot ") ? String($0.dropFirst(5)) : nil }
        }
        func label(_ name: String) throws -> String? {
            try lines(read(fixtures.appendingPathComponent("settings/steps/\(name).shot"))).first { $0.hasPrefix("label ") }.map { String($0.dropFirst(6)) }
        }
        func script(_ name: String) throws -> String {
            try lines(read(fixtures.appendingPathComponent("settings/steps/\(name).shot"))).first { $0.hasPrefix("script ") } ?? ""
        }
        XCTAssertTrue(try shots(fixtures.appendingPathComponent("popover/steps/calm-popover.steps")).contains("popover-calm"))
        XCTAssertTrue(try shots(fixtures.appendingPathComponent("popover/steps/row-menu-own.steps")).contains("popover-row-menu"))
        for target in ["all-links-cards", "all-links-table", "settings-general", "settings-members", "settings-diagnostics"] {
            XCTAssertEqual(try label(target), target)
        }
        XCTAssertTrue(try script("all-links-cards").contains("lmode:cards"))
        XCTAssertTrue(try script("all-links-table").contains("lmode:table"))
        XCTAssertTrue(try script("settings-general").contains("tab:general"))
        XCTAssertTrue(try script("settings-members").contains("tab:members"))
        XCTAssertTrue(try script("settings-diagnostics").contains("diag:tenant-status"))
        let runner = try read(mac.appendingPathComponent("shots.sh"))
        for step in ["calm-popover", "row-menu-own", "all-links-cards", "all-links-table", "settings-general", "settings-members", "settings-diagnostics"] {
            XCTAssertTrue(runner.contains(step), "shots.sh targets runs \(step)")
        }
    }

    // MARK: the rewritten search flow, on the admin scenario

    func testTheAdminScenarioSearchFlowFindsOneRowThenNone() throws {
        let profiles = try JSONDecoder().decode(ProfilesSnapshot.self, from: Data(contentsOf: fixtures.appendingPathComponent("scenarios/admin/profiles.json")))
        let entry = try XCTUnwrap(profiles.profiles.first { $0.name == "console" })
        let now = Date()
        XCTAssertTrue(AllLinksModel(entry: entry, state: AllLinksState(), now: now).rows.map(\.id).contains("9d10aa"), "the window lists the row")
        let match = AllLinksModel(entry: entry, state: AllLinksState(query: "design"), now: now)
        XCTAssertEqual(match.rows.map(\.id), ["9d10aa"], "`type design` leaves the one row the step file looks for")
        let none = AllLinksModel(entry: entry, state: AllLinksState(query: "zz"), now: now)
        XCTAssertTrue(none.rows.isEmpty)
        XCTAssertEqual(none.emptyText, "No links match.", "the `links-empty` view")
    }
}
