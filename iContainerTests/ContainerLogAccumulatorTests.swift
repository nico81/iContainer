import XCTest
@testable import iContainer

final class ContainerLogAccumulatorTests: XCTestCase {
    func testFirstSnapshotIsDisplayedInsteadOfOnlyStoredAsBaseline() {
        var accumulator = ContainerLogAccumulator()

        accumulator.ingest("""
        2026-06-25T09:00:00Z first
        2026-06-25T09:00:01Z second
        """)

        XCTAssertEqual(
            accumulator.text,
            "2026-06-25T09:00:00Z first\n2026-06-25T09:00:01Z second"
        )
    }

    func testSubsequentSnapshotAppendsOnlyNewLines() {
        var accumulator = ContainerLogAccumulator()
        accumulator.ingest("""
        2026-06-25T09:00:00Z first
        2026-06-25T09:00:01Z second
        """)

        accumulator.ingest("""
        2026-06-25T09:00:00Z first
        2026-06-25T09:00:01Z second
        2026-06-25T09:00:02Z third
        """)

        XCTAssertEqual(
            accumulator.text,
            "2026-06-25T09:00:00Z first\n2026-06-25T09:00:01Z second\n2026-06-25T09:00:02Z third"
        )
    }

    func testClearDropsOlderTimestampedLinesButKeepsNewUntimestampedLines() throws {
        var accumulator = ContainerLogAccumulator()
        accumulator.ingest("2026-06-25T09:00:00Z before")
        let clearDate = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-06-25T09:00:01Z"))

        accumulator.clear(at: clearDate)
        accumulator.ingest("""
        2026-06-25T09:00:00Z before
        2026-06-25T09:00:02Z after
        untimestamped after clear
        """)

        XCTAssertEqual(
            accumulator.text,
            "2026-06-25T09:00:02Z after\nuntimestamped after clear"
        )
    }

    // nginx-style lines (no RFC 3339 timestamp): Clear used to bring the
    // whole tail back on the next poll.
    func testClearWithUntimestampedLinesShowsOnlyNewOnes() {
        var accumulator = ContainerLogAccumulator()
        accumulator.ingest("2026/12/08 17:37:13 [notice] start\n2026/12/08 17:37:14 [notice] ready")
        accumulator.clear(at: Date())
        accumulator.ingest("2026/12/08 17:37:13 [notice] start\n2026/12/08 17:37:14 [notice] ready")
        XCTAssertEqual(accumulator.text, "")
        accumulator.ingest("2026/12/08 17:37:13 [notice] start\n2026/12/08 17:37:14 [notice] ready\nGET / 200")
        XCTAssertEqual(accumulator.text, "GET / 200")
    }

    // A full tail window slides once the log grows past it.
    func testSlidingTailWindowAppendsOnlyNewLines() {
        var accumulator = ContainerLogAccumulator()
        accumulator.ingest("a\nb\nc\nd")
        accumulator.ingest("c\nd\ne\nf")
        XCTAssertEqual(accumulator.text, "a\nb\nc\nd\ne\nf")
        accumulator.ingest("c\nd\ne\nf")
        XCTAssertEqual(accumulator.text, "a\nb\nc\nd\ne\nf", "unchanged tail adds nothing")
    }

    func testRepeatedLinesUseTheLongestOverlap() {
        var accumulator = ContainerLogAccumulator()
        accumulator.ingest("ping\nping")
        accumulator.ingest("ping\nping\nping")
        XCTAssertEqual(accumulator.text, "ping\nping\nping")
    }
}
