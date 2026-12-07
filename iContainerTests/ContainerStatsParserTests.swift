import XCTest
@testable import iContainer

/// Tests for the `container stats` parsers, using output captured from
/// CLI 1.7.1 (nginx with one core busy).
final class ContainerStatsParserTests: XCTestCase {
    private let json = #"[{"blockReadBytes":14360576,"blockWriteBytes":4096,"cpuUsageUsec":7314105,"cpuUtilization":0.9841781201669147,"id":"nginx","memoryLimitBytes":536870912,"memoryUsageBytes":18677760,"networkRxBytes":25540,"networkTxBytes":602,"numProcesses":5}]"#

    func testJSONUsesCpuUtilizationAsPerCorePercent() throws {
        let stats = try XCTUnwrap(parseContainerStats(json))
        XCTAssertEqual(try XCTUnwrap(stats.cpuPercentValue), 98.4178, accuracy: 0.001)
        XCTAssertEqual(stats.cpuPercent, "98.42%")
        XCTAssertEqual(stats.memoryUsageBytes, 18_677_760)
        XCTAssertEqual(stats.netRxBytes, 25_540)
        XCTAssertEqual(stats.netTxBytes, 602)
        XCTAssertEqual(stats.pids, "5")
    }

    func testJSONWithoutCpuFigureHasNoCpuValue() throws {
        let stats = try XCTUnwrap(parseContainerStats(#"[{"id":"x","memoryUsageBytes":1}]"#))
        XCTAssertNil(stats.cpuPercentValue)
        XCTAssertEqual(stats.cpuPercent, "-")
    }

    func testTableStillParses() throws {
        let table = """
        Container ID  Cpu %    Memory Usage            Net Rx/Tx             Block I/O             Pids
        nginx         100.01%  17.81 MiB / 512.00 MiB  24.94 KiB / 0.59 KiB  13.70 MiB / 4.00 KiB  5
        """
        let stats = try XCTUnwrap(parseContainerStats(table))
        XCTAssertEqual(try XCTUnwrap(stats.cpuPercentValue), 100.01, accuracy: 0.001)
        XCTAssertEqual(stats.pids, "5")
    }

    func testServiceJSONSumsEveryContainer() throws {
        let rows = #"""
        [{"blockReadBytes":100,"blockWriteBytes":10,"cpuUtilization":1.5,"id":"a","memoryLimitBytes":1000,"memoryUsageBytes":200,"networkRxBytes":5,"networkTxBytes":1,"numProcesses":3},
         {"blockReadBytes":50,"blockWriteBytes":0,"cpuUtilization":0.25,"id":"b","memoryLimitBytes":500,"memoryUsageBytes":100,"networkRxBytes":7,"networkTxBytes":2,"numProcesses":1}]
        """#
        let stats = try XCTUnwrap(parseServiceStats(rows))
        XCTAssertEqual(stats.runningContainerCount, 2)
        XCTAssertEqual(stats.cpuPercentValue, 175, accuracy: 0.0001)
        XCTAssertEqual(stats.memoryUsageBytes, 300)
        XCTAssertEqual(stats.memoryLimitBytes, 1500)
        XCTAssertEqual(stats.netRxBytes, 12)
        XCTAssertEqual(stats.netTxBytes, 3)
        XCTAssertEqual(stats.blockReadBytes, 150)
        XCTAssertEqual(stats.blockWriteBytes, 10)
    }

    func testServiceEmptyJSONIsNil() {
        XCTAssertNil(parseServiceStats("[]"))
    }
}
