import Foundation

/// A monotonic run counter for windows whose async job results can land after a cancel
/// or a rerun (F2, `SetupWindowModel`). `begin` mints the ticket the new run's
/// completion must present; `abandon` retires the live run so a killed job's late
/// result is dropped; `current` answers whether a completion may still write state.
public struct RunCounter: Sendable, Equatable {
    private var latest = 0

    public init() {}

    /// Starts a run and returns its ticket: only completions carrying it may apply.
    public mutating func begin() -> Int {
        latest += 1
        return latest
    }

    /// Retires the live run (cancel, window close, app quit): its late result is stale
    /// even before the next run starts.
    public mutating func abandon() {
        latest += 1
    }

    /// True only for the live run's ticket.
    public func current(_ ticket: Int) -> Bool {
        ticket == latest
    }
}
