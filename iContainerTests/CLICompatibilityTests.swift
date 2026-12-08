import XCTest
@testable import iContainer

final class CLICompatibilityTests: XCTestCase {
    func testNewerThanTestedComparesNumericallyNotAsStrings() {
        XCTAssertTrue(CLICompatibility.isNewerThanTested("1.7.2", maxTested: "1.7.1"))
        XCTAssertTrue(CLICompatibility.isNewerThanTested("1.8.0", maxTested: "1.7.1"))
        XCTAssertTrue(CLICompatibility.isNewerThanTested("1.10.0", maxTested: "1.9.0"), "string compare would say 1.10 < 1.9")
        XCTAssertTrue(CLICompatibility.isNewerThanTested("2.0", maxTested: "1.7.1"))
        XCTAssertFalse(CLICompatibility.isNewerThanTested("1.7.1", maxTested: "1.7.1"))
        XCTAssertFalse(CLICompatibility.isNewerThanTested("1.7.1.0", maxTested: "1.7.1"), "missing trailing parts count as 0")
        XCTAssertFalse(CLICompatibility.isNewerThanTested("1.6.1", maxTested: "1.7.1"))
    }

    func testAcceptsVersionTextAndRejectsUnknown() {
        XCTAssertTrue(CLICompatibility.isNewerThanTested("v1.8.0", maxTested: "1.7.1"))
        XCTAssertTrue(CLICompatibility.isNewerThanTested("container CLI version 1.8.0 (build: release, commit: abc1234)", maxTested: "1.7.1"))
        XCTAssertFalse(CLICompatibility.isNewerThanTested(nil))
        XCTAssertFalse(CLICompatibility.isNewerThanTested("unknown"))
    }

    func testDismissRemembersTheVersionUntilANewerCLI() {
        XCTAssertTrue(CLICompatibility.shouldWarn(installed: "1.8.0", dismissedVersion: nil, maxTested: "1.7.1"))
        XCTAssertFalse(CLICompatibility.shouldWarn(installed: "1.8.0", dismissedVersion: "1.8.0", maxTested: "1.7.1"))
        XCTAssertTrue(CLICompatibility.shouldWarn(installed: "1.8.1", dismissedVersion: "1.8.0", maxTested: "1.7.1"))
        XCTAssertFalse(CLICompatibility.shouldWarn(installed: "1.7.1", dismissedVersion: nil, maxTested: "1.7.1"))
    }

    func testShippedConstantIsTheVerifiedRelease() {
        XCTAssertEqual(CLICompatibility.maxTestedCLIVersion, "1.7.1")
        XCTAssertFalse(CLICompatibility.isNewerThanTested("1.7.1"))
    }
}
