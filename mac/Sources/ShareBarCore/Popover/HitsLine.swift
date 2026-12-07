import Foundation

/// The row menu's visits line: `handout hits <id>` for an own machine link (#92), the
/// same answer the classic menu's hits item gave. Member links stay out (SPEC-009
/// DEC-5), a cloud link already carries `views` in `state` (`LinkView` renders it), and
/// a link whose file is not on this Mac has no access log to read.
public enum HitsLine {
    /// Whether the row menu offers the visits line for this row.
    public static func offered(for row: RowModel) -> Bool {
        row.own && row.servesHere && row.storage != "cloud" && row.state != .revoked
    }

    /// Shown while the `hits` call runs.
    public static let loading = "Counting visits…"

    /// The finished line: `hitsText` covers exit 0 (the CLI's `N hits, N visitors`
    /// sentence) and a refusal (the CLI's sentence, never a raw code).
    public static func text(for result: CLIResult) -> String {
        result.hitsText
    }
}
