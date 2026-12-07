import Foundation

/// Which share a finished `add` created, and how long to wait for the re-read that
/// brings it (F4). The poll must cover the `profiles` call's 20 s timeout: the `fresh`
/// post-add refresh can hold the read that long, and a 3 s window gave up first and
/// copied nothing.
public enum PostAddMatch {
    /// 88 x 250 ms = 22 s: the 20 s `profiles` timeout plus grace.
    public static let pollAttempts = 88
    public static let pollIntervalNanos: UInt64 = 250_000_000

    /// The added row whose name is the file's title, preferring the viewer's own row
    /// when a member published the same name in the same window. Never a bare
    /// `added.first`: on a multi-member tenant that can be another member's link, and
    /// copying it hands out a URL the user never asked for.
    public static func pick(before: Set<String>, after: [Share], title: String, state: Snapshot?, role: Role) -> Share? {
        let added = after.filter { !before.contains($0.id) }
        return added.first(where: { $0.name == title && PopoverViewModel.isOwn($0, state: state, role: role) })
            ?? added.first { $0.name == title }
    }
}
