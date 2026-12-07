import Foundation

/// The quit-time undo commit (`PopoverStore.closed(commitSynchronously:)`): pending
/// `.run` argvs that must reach the CLI before the process exits (F1). They spawn
/// directly, in order, never through `MutationQueue`: queueing them would chain them
/// behind an in-flight verb (a gated `add --access` can wait on the server for
/// minutes), and the caller's whole-quit bound would drop them silently, leaving links
/// the user removed still live on relaunch.
public enum QuitCommit {
    /// Per-verb bound, under the caller's whole-quit bound, so one hung verb cannot eat
    /// the rest of the window.
    public static let perVerbTimeout: TimeInterval = 8

    /// Runs each argv once, in order. Results are ignored: the process is leaving and
    /// there is no one left to tell.
    public static func run(_ argvs: [[String]]) async {
        for argv in argvs {
            _ = await CLI.run(argv, timeout: perVerbTimeout)
        }
    }
}
