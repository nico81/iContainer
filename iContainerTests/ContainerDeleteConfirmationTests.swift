import XCTest
@testable import iContainer

@MainActor
final class ContainerDeleteConfirmationTests: XCTestCase {
    private func volume(_ name: String, anonymous: Bool, used: Int64? = nil) -> ContainerVolume {
        var v = ContainerVolume(id: name, name: name, driver: "local", format: "ext4", creationDate: nil,
                                labels: anonymous ? ["com.apple.container.resource.anonymous": ""] : [:],
                                capacityBytes: 549_755_813_888, source: nil)
        v.allocatedBytes = used
        return v
    }

    func testMessageWithoutAnonymousVolumesIsThePlainOne() {
        let container = Container(id: "web", name: "web", status: .stopped, image: nil, ipAddress: nil)
        XCTAssertEqual(ContainerDeleteConfirmation.message(for: container, anonymous: []),
                       "Are you sure you want to delete the container \"web\"? This action cannot be undone.")
    }

    func testMessageListsAnonymousVolumesWithMountAndSize() {
        let uuid = "324da06b-a0b1-460b-9e1b-f927349728e5"
        let container = Container(id: "db", name: "db", status: .stopped, image: nil, ipAddress: nil,
                                  volumeNames: [uuid], volumeMounts: [VolumeMount(name: uuid, destination: "/data")])
        let text = ContainerDeleteConfirmation.message(for: container, anonymous: [volume(uuid, anonymous: true, used: 1_500_000)])
        XCTAssertTrue(text.contains("an anonymous volume"), text)
        XCTAssertTrue(text.contains("324da06b… at /data (1,5 MB)") || text.contains("324da06b… at /data (1.5 MB)"), text)
        XCTAssertTrue(text.contains("If you keep it, it stays on disk"), text)
    }
}
