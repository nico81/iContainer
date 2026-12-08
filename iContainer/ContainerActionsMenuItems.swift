import SwiftUI

struct ContainerActionsMenuItems: View {
    let container: Container
    let onNavigateToTab: (Int) -> Void
    let onEditSettings: () -> Void
    let onRequestStop: () -> Void
    let onDelete: () -> Void

    @EnvironmentObject private var containerManager: ContainerizationWrapper

    var body: some View {
        if container.status == .running {
            Button(role: .destructive) {
                onRequestStop()
            } label: {
                Label("Stop", systemImage: "stop.fill")
            }

            Button {
                Task {
                    await containerManager.stopContainer(containerId: container.id)
                    await containerManager.startContainer(containerId: container.id)
                }
            } label: {
                Label("Restart", systemImage: "arrow.clockwise")
            }
        } else {
            Button {
                Task {
                    await containerManager.startContainer(containerId: container.id)
                }
            } label: {
                Label("Start", systemImage: "play.fill")
            }
        }

        Divider()

        Button {
            onNavigateToTab(0)
        } label: {
            Label("Info", systemImage: "info.circle")
        }

        Button {
            onNavigateToTab(1)
        } label: {
            Label("Stats", systemImage: "chart.xyaxis.line")
        }

        Button {
            onNavigateToTab(2)
        } label: {
            Label("Shell", systemImage: "terminal")
        }

        Button {
            onNavigateToTab(3)
        } label: {
            Label("Logs", systemImage: "doc.plaintext")
        }

        Divider()

        Button {
            onEditSettings()
        } label: {
            Label("Edit", systemImage: "slider.horizontal.3")
        }

        Divider()

        Button(role: .destructive) {
            onDelete()
        } label: {
            Label("Delete", systemImage: "trash")
        }
        .tint(.red)
    }
}

/// The "Delete Container?" confirmation used by the sidebar and the
/// container commands. When the container owns anonymous volumes the
/// default button deletes them too (the CLI would leave them orphaned);
/// "Delete Container Only" keeps them. Named volumes are never touched.
struct ContainerDeleteConfirmation: ViewModifier {
    @Binding var target: Container?
    let onDelete: (_ container: Container, _ volumes: [String]) -> Void
    @EnvironmentObject var containerManager: ContainerizationWrapper

    func body(content: Content) -> some View {
        content.confirmationDialog(
            "Delete Container?",
            isPresented: Binding(get: { target != nil }, set: { if !$0 { target = nil } }),
            titleVisibility: .visible,
            presenting: target
        ) { container in
            let anonymous = containerManager.anonymousVolumes(ownedBy: container)
            if anonymous.isEmpty {
                Button("Delete", role: .destructive) { onDelete(container, []) }
            } else {
                Button(anonymous.count == 1 ? "Delete Container and Its Volume" : "Delete Container and Its \(anonymous.count) Volumes",
                       role: .destructive) {
                    onDelete(container, anonymous.map(\.name))
                }
                Button("Delete Container Only") { onDelete(container, []) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { container in
            Text(Self.message(for: container, anonymous: containerManager.anonymousVolumes(ownedBy: container)))
        }
    }

    nonisolated static func message(for container: Container, anonymous: [ContainerVolume]) -> String {
        let base = "Are you sure you want to delete the container \"\(container.name)\"? This action cannot be undone."
        guard !anonymous.isEmpty else { return base }
        let list = anonymous.map { volume -> String in
            var text = volume.displayName
            if let mount = container.volumeMounts.first(where: { $0.name == volume.name }), !mount.destination.isEmpty {
                text += " at \(mount.destination)"
            }
            if let used = volume.allocatedBytes {
                text += " (\(ByteCountFormatter.string(fromByteCount: used, countStyle: .file)))"
            }
            return text
        }.joined(separator: ", ")
        let what = anonymous.count == 1 ? "an anonymous volume" : "\(anonymous.count) anonymous volumes"
        return base + "\n\nIt also has \(what) that no other container uses: \(list). If you keep \(anonymous.count == 1 ? "it" : "them"), \(anonymous.count == 1 ? "it stays" : "they stay") on disk without a name to reattach by."
    }
}

extension View {
    func containerDeleteConfirmation(target: Binding<Container?>, onDelete: @escaping (_ container: Container, _ volumes: [String]) -> Void) -> some View {
        modifier(ContainerDeleteConfirmation(target: target, onDelete: onDelete))
    }
}
