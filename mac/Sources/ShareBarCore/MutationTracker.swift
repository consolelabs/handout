import Foundation

/// The Working header and Stop Waiting state shared by overlapping `performMutation`
/// calls (F3). One flight per in-flight mutation: the indicator clears only when the
/// last one ends, and Stop Waiting's confirm names the verb the queue is running now,
/// not whichever mutation was begun last.
public struct MutationTracker: Sendable, Equatable {
    /// One in-flight mutation. `awaitingRun` is true until its `MutationQueue.run`
    /// returns: the post-read that follows is not the queue's running job.
    public struct Flight: Sendable, Equatable {
        public let id: Int
        public let isAdd: Bool
        public let gated: Bool
        public var awaitingRun: Bool
    }

    public private(set) var flights: [Flight] = []
    private var nextID = 0

    public init() {}

    /// True while any mutation is queued or running.
    public var inFlight: Bool { !flights.isEmpty }

    /// What the menu header shows while any mutation runs: the gated line beats plain.
    public var working: Working? {
        guard inFlight else { return nil }
        return flights.contains { $0.gated } ? .gatedAdd : .plain
    }

    /// The `isAdd` of the verb Stop Waiting would stop: the oldest flight still awaiting
    /// its `run` result, matching `MutationQueue`'s FIFO running job.
    public var runningIsAdd: Bool {
        (flights.first { $0.awaitingRun } ?? flights.last)?.isAdd ?? false
    }

    /// Begins a mutation; the returned id ends it and marks its `run` return.
    public mutating func begin(isAdd: Bool, gated: Bool) -> Int {
        nextID += 1
        flights.append(Flight(id: nextID, isAdd: isAdd, gated: gated, awaitingRun: true))
        return nextID
    }

    /// `MutationQueue.run` returned for this flight: the queue's running job is now the
    /// next still-awaited flight.
    public mutating func runReturned(_ id: Int) {
        guard let index = flights.firstIndex(where: { $0.id == id }) else { return }
        flights[index].awaitingRun = false
    }

    /// Ends this flight only: an overlapping mutation's Working and Stop Waiting state
    /// is untouched.
    public mutating func end(_ id: Int) {
        flights.removeAll { $0.id == id }
    }
}
