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

    func testClearHidesTimestampedLinesAndKeepsNewOnes() {
        var accumulator = ContainerLogAccumulator()
        accumulator.ingest("2026-06-25T09:00:00Z before")

        accumulator.clear()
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

    // `logs --boot`: timestamped vminitd lines mixed with bare kernel lines.
    func testClearOnMixedBootLogStaysEmpty() {
        let boot = """
        2026-12-07T21:35:21.051Z warning vminitd: memory threshold exceeded
        [  313.476012] EXT4-fs (vdb): unmounting filesystem.
        2026-12-07T21:35:21.063Z info vminitd: id: nginx started managed process
        [  314.000001] random: crng init done
        """
        var accumulator = ContainerLogAccumulator()
        accumulator.ingest(boot)
        accumulator.clear()
        accumulator.ingest(boot)
        XCTAssertEqual(accumulator.text, "")
        accumulator.ingest(boot + "\n[  320.5] new kernel line")
        XCTAssertEqual(accumulator.text, "[  320.5] new kernel line")
    }

    // nginx-style lines (no RFC 3339 timestamp): Clear used to bring the
    // whole tail back on the next poll.
    func testClearWithUntimestampedLinesShowsOnlyNewOnes() {
        var accumulator = ContainerLogAccumulator()
        accumulator.ingest("2026/12/08 17:37:13 [notice] start\n2026/12/08 17:37:14 [notice] ready")
        accumulator.clear()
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
