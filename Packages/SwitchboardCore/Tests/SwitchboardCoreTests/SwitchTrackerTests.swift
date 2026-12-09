import Foundation
import Testing
@testable import SwitchboardCore

@Suite struct SwitchTrackerTests {
    let a = UUID(), b = UUID()

    @Test func singleSwitchSuspendsAndResumes() {
        var tracker = SwitchTracker()
        let ticket = tracker.begin(a)
        #expect(ticket.suspendsObserver)
        #expect(tracker.isPending && tracker.target == a)
        let resumes = tracker.end(ticket)
        #expect(resumes)
        #expect(!tracker.isPending && tracker.target == nil)
    }

    @Test func overlappingSwitchKeepsObserverSuspendedUntilTheLastEnds() {
        var tracker = SwitchTracker()
        let first = tracker.begin(a)
        let second = tracker.begin(b)
        #expect(first.suspendsObserver)
        #expect(!second.suspendsObserver)

        let resumesAfterFirst = tracker.end(first)
        #expect(!resumesAfterFirst)           // B still running: don't resume
        #expect(tracker.isPending)
        #expect(tracker.target == b)          // still shows the newer target

        let resumesAfterSecond = tracker.end(second)
        #expect(resumesAfterSecond)
        #expect(!tracker.isPending && tracker.target == nil)
    }

    @Test func sameModeRequestedAgainKeepsTargetUntilNewestEnds() {
        var tracker = SwitchTracker()
        let first = tracker.begin(a)
        let middle = tracker.begin(b)
        let last = tracker.begin(a)
        _ = tracker.end(first)
        #expect(tracker.target == a)
        _ = tracker.end(middle)
        #expect(tracker.target == a && tracker.isPending)
        let resumes = tracker.end(last)
        #expect(resumes)
        #expect(tracker.target == nil)
    }
}
