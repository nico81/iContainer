import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - Sidebar rows

/// One network in the sidebar. Delete is hidden for the builtin `default`
/// network and disabled while containers are attached (the CLI refuses
/// either way — we just don't offer a button that can only fail).
struct NetworkRowView: View {
    let network: ContainerNetwork
    @EnvironmentObject var containerManager: ContainerizationWrapper
    @EnvironmentObject var appNavigation: AppNavigation
    @State private var showingDeleteConfirmation = false
    @State private var isDeleting = false

    private var attached: [Container] { containerManager.containers(onNetwork: network.name) }
    private var canDelete: Bool { !network.isBuiltin && attached.isEmpty }

    private var attachedText: String {
        switch attached.count {
        case 0: return "no containers"
        case 1: return attached[0].name
        default: return "\(attached.count) containers"
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(network.name)
                        .font(.headline)
                    if network.isBuiltin {
                        Text("builtin")
                            .font(.caption2)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.secondary.opacity(0.12), in: Capsule())
                    }
                }
                // One line, subnet first so it never gets cut.
                Text("\(network.ipv4Subnet ?? "no subnet") · \(attachedText)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())

            HStack(spacing: 12) {
                ZStack {
                    if isDeleting || containerManager.updatingNetworkIDs.contains(network.name) {
                        ProgressView().scaleEffect(0.7).frame(width: 16, height: 16)
                    } else if !network.isBuiltin {
                        Button(role: .destructive) {
                            showingDeleteConfirmation = true
                        } label: {
                            Image(systemName: "trash").frame(width: 16, height: 16).padding(3)
                        }
                        .actionButtonStyle(circular: true)
                        .controlSize(.small)
                        .disabled(!canDelete)
                        .help(canDelete ? "Delete network" : "In use by \(attached.map(\.name).joined(separator: ", "))")
                    }
                }
            }
            .frame(width: 60)
        }
        .padding(.vertical, 4)
        .contextMenu {
            Button {
                appNavigation.requestNewContainer(prefill: NewContainerPrefill(network: network.name))
            } label: {
                Label("Create Container on This Network…", systemImage: "plus")
            }
            Divider()
            if let subnet = network.ipv4Subnet {
                Button("Copy Subnet (\(subnet))") { copyToPasteboard(subnet) }
            }
            if let gateway = network.ipv4Gateway {
                Button("Copy Gateway (\(gateway))") { copyToPasteboard(gateway) }
            }
            Button("Copy Name") { copyToPasteboard(network.name) }
            if !network.isBuiltin {
                Divider()
                Button("Delete Network…", role: .destructive) { showingDeleteConfirmation = true }
                    .disabled(!canDelete)
            }
        }
        .confirmationDialog("Delete Network?", isPresented: $showingDeleteConfirmation, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                isDeleting = true
                Task {
                    await containerManager.deleteNetwork(name: network.name)
                    isDeleting = false
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Delete network \"\(network.name)\"? Containers created later with this network name will fail to start until it is recreated.")
        }
    }
}

/// One volume in the sidebar. Delete is disabled while a container mounts it.
struct VolumeRowView: View {
    let volume: ContainerVolume
    @EnvironmentObject var containerManager: ContainerizationWrapper
    @EnvironmentObject var appNavigation: AppNavigation
    @State private var showingDeleteConfirmation = false
    @State private var isDeleting = false

    private var users: [Container] { containerManager.containers(usingVolume: volume.name) }

    private var usersText: String {
        switch containerManager.volumeUsage(volume) {
        case .mounted(let running):
            return running.count == 1 ? "mounted by \(running[0].name)" : "mounted by \(running.count) containers"
        case .attached(let stopped):
            return stopped.count == 1 ? "attached to \(stopped[0].name) (stopped)" : "attached to \(stopped.count) stopped containers"
        case .unused:
            return volume.isAnonymous ? "orphaned — no container uses it" : "unused"
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(volume.displayName)
                        .font(.headline)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if volume.isAnonymous {
                        Text("anonymous")
                            .font(.caption2)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.secondary.opacity(0.12), in: Capsule())
                            .help("Created automatically by an image VOLUME directive when a container was created; deleting that container does not remove the volume")
                    }
                }
                // The ext4 superblock on the host is only consistent while the
                // volume is unmounted (the guest kernel flushes it lazily), so
                // the content count is shown for idle volumes only.
                Text([volume.displayUsage, users.isEmpty ? volume.displayContents : nil, usersText].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())

            HStack(spacing: 12) {
                ZStack {
                    if isDeleting || containerManager.updatingVolumeIDs.contains(volume.name) {
                        ProgressView().scaleEffect(0.7).frame(width: 16, height: 16)
                    } else {
                        Button(role: .destructive) {
                            showingDeleteConfirmation = true
                        } label: {
                            Image(systemName: "trash").frame(width: 16, height: 16).padding(3)
                        }
                        .actionButtonStyle(circular: true)
                        .controlSize(.small)
                        .disabled(!users.isEmpty)
                        .help(users.isEmpty ? "Delete volume" : "In use by \(users.map(\.name).joined(separator: ", ")) — the CLI locks a volume while any container references it, even a stopped one")
                    }
                }
            }
            .frame(width: 60)
        }
        .padding(.vertical, 4)
        .contextMenu {
            Button {
                appNavigation.requestNewContainer(prefill: NewContainerPrefill(volume: volume.name))
            } label: {
                Label("Create Container with This Volume…", systemImage: "plus")
            }
            if let source = volume.source, FileManager.default.fileExists(atPath: source) {
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: source)])
                } label: {
                    Label("Reveal Backing File in Finder", systemImage: "folder")
                }
            }
            Divider()
            Button("Copy Name") { copyToPasteboard(volume.name) }
            Button("Copy Mount Mapping (\(volume.displayName):/data)") { copyToPasteboard("\(volume.name):/data") }
            Divider()
            Button("Delete Volume…", role: .destructive) { showingDeleteConfirmation = true }
                .disabled(!users.isEmpty)
        }
        .confirmationDialog("Delete Volume?", isPresented: $showingDeleteConfirmation, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                isDeleting = true
                Task {
                    await containerManager.deleteVolume(name: volume.name)
                    isDeleting = false
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Delete volume \"\(volume.name)\"? All data stored in it is lost. This cannot be undone.")
        }
    }
}

private func copyToPasteboard(_ text: String) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
}

// MARK: - Detail views

struct NetworkDetailView: View {
    let networkName: String
    @EnvironmentObject var containerManager: ContainerizationWrapper
    @EnvironmentObject var appNavigation: AppNavigation
    @State private var showingDeleteConfirmation = false

    private var network: ContainerNetwork? { containerManager.networks.first { $0.name == networkName } }
    private var attached: [Container] { containerManager.containers(onNetwork: networkName) }

    var body: some View {
        ScrollView {
            if let network {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(network.name).font(.largeTitle).fontWeight(.bold)
                            Spacer()
                            if network.isBuiltin {
                                StatusBadge(status: "builtin", tint: .secondary)
                            }
                        }
                        Text("Network").font(.caption).foregroundColor(.secondary)
                    }

                    DetailSection(title: "Configuration", icon: "network") {
                        DetailRow(label: "Mode", value: network.mode ?? "-")
                        DetailRow(label: "Plugin", value: network.plugin ?? "-", isMonospaced: true)
                        DetailRow(label: "Created", value: network.creationDate ?? "-")
                        if !network.labels.isEmpty {
                            DetailRow(label: "Labels", value: network.labels.map { "\($0.key)=\($0.value)" }.sorted().joined(separator: "\n"), isMonospaced: true)
                        }
                    }

                    DetailSection(title: "Addressing", icon: "globe") {
                        DetailRow(label: "IPv4 Subnet", value: network.ipv4Subnet ?? "-", isMonospaced: true)
                        DetailRow(label: "IPv4 Gateway", value: network.ipv4Gateway ?? "-", isMonospaced: true)
                        DetailRow(label: "IPv6 Subnet", value: network.ipv6Subnet ?? "-", isMonospaced: true)
                        if let domain = containerManager.systemDNSDomain {
                            Text("Containers on this network resolve each other as <name> or <name>.\(domain).")
                                .font(.caption2).foregroundColor(.secondary)
                        } else {
                            Text("No service DNS domain is configured: containers on this network reach each other by IP only. See the Service page for how to enable it.")
                                .font(.caption2).foregroundColor(.orange)
                        }
                    }

                    attachedContainersSection(attached, emptyText: "No containers are attached to this network.")

                    HStack(spacing: 10) {
                        Button {
                            appNavigation.requestNewContainer(prefill: NewContainerPrefill(network: network.name))
                        } label: {
                            Label("Create Container on This Network", systemImage: "plus")
                        }
                        .actionButtonStyle(prominent: true)
                        if !network.isBuiltin {
                            Button(role: .destructive) { showingDeleteConfirmation = true } label: {
                                Label("Delete Network", systemImage: "trash")
                            }
                            .disabled(!attached.isEmpty || containerManager.updatingNetworkIDs.contains(network.name))
                            .help(attached.isEmpty ? "" : "Detach or delete the attached containers first.")
                        }
                        Spacer()
                    }
                    Text("Containers join a network when they are created (`--network`); an existing container can't be moved to another network.")
                        .font(.caption2).foregroundColor(.secondary)
                }
                .padding()
            } else {
                Text("Network \"\(networkName)\" no longer exists.")
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 50)
            }
        }
        // The large in-content title already names the network.
        .navigationTitle("")
        .confirmationDialog("Delete Network?", isPresented: $showingDeleteConfirmation, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                Task { await containerManager.deleteNetwork(name: networkName) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Delete network \"\(networkName)\"?")
        }
    }

    private func attachedContainersSection(_ containers: [Container], emptyText: String) -> some View {
        DetailSection(title: "Attached Containers", icon: "shippingbox") {
            if containers.isEmpty {
                Text(emptyText).font(.callout).foregroundColor(.secondary)
            } else {
                ForEach(containers) { container in
                    Button {
                        appNavigation.showContainer(id: container.id, tab: 0)
                    } label: {
                        HStack(spacing: 10) {
                            StatusDot(isRunning: container.status == .running)
                            Text(container.name).font(.callout.weight(.medium))
                            if let ip = container.ipAddress {
                                Text(ip).font(.caption.monospaced()).foregroundColor(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption).foregroundColor(.secondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.vertical, 2)
                }
            }
        }
    }
}

struct VolumeDetailView: View {
    let volumeName: String
    @EnvironmentObject var containerManager: ContainerizationWrapper
    @EnvironmentObject var appNavigation: AppNavigation
    @State private var showingDeleteConfirmation = false
    @State private var selectedTab = 0

    private var volume: ContainerVolume? { containerManager.volumes.first { $0.name == volumeName } }
    private var users: [Container] { containerManager.containers(usingVolume: volumeName) }

    var body: some View {
        VStack(spacing: 0) {
            if let volume {
                switch selectedTab {
                case 1: contentsTab(volume)
                default: infoTab(volume)
                }
            } else {
                Text("Volume \"\(volumeName)\" no longer exists.")
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, 50)
            }
        }
        .navigationTitle("")
        .toolbar {
            ToolbarItem(placement: .principal) {
                AccentTabPicker(selection: $selectedTab, labels: ["Info", "Contents"])
                    .frame(width: 200)
            }
        }
        .confirmationDialog("Delete Volume?", isPresented: $showingDeleteConfirmation, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                Task { await containerManager.deleteVolume(name: volumeName) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Delete volume \"\(volumeName)\"? All data stored in it is lost. This cannot be undone.")
        }
    }

    private func header(_ volume: ContainerVolume) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(volume.name).font(.largeTitle).fontWeight(.bold)
                    .lineLimit(1).truncationMode(.middle)
                Spacer()
                if volume.isAnonymous { StatusBadge(status: "anonymous", tint: .secondary) }
                usageBadge
            }
            Text("Volume · \(volume.displayUsage)").font(.caption).foregroundColor(.secondary)
        }
    }

    /// mounted = green (live, like a running container); attached / unused
    /// are neutral — neither is a problem state.
    @ViewBuilder
    private var usageBadge: some View {
        if let volume {
            switch containerManager.volumeUsage(volume) {
            case .mounted: StatusBadge(status: "mounted", tint: .green)
            case .attached: StatusBadge(status: "attached", tint: .secondary)
            case .unused: StatusBadge(status: "unused", tint: .secondary)
            }
        }
    }

    private func infoTab(_ volume: ContainerVolume) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header(volume)

                DetailSection(title: "Configuration", icon: "internaldrive") {
                    DetailRow(label: "Contents", value: contentsSummary(volume))
                    DetailRow(label: "Used on disk", value: volume.displayAllocated ?? "-")
                    DetailRow(label: "Capacity", value: volume.displayCapacity)
                    DetailRow(label: "Driver", value: volume.driver ?? "-")
                    DetailRow(label: "Filesystem", value: volume.format ?? "-")
                    DetailRow(label: "Created", value: volume.creationDate.map(ContainerInfoView.formatDate) ?? "-")
                    if volume.isAnonymous {
                        Text(users.isEmpty
                             ? "Created automatically by an image VOLUME directive when a container was created; that container has since been deleted, so nothing can reach this data any more. Prune Unused Volumes removes it."
                             : "Created automatically by an image VOLUME directive for the container that mounts it.")
                            .font(.caption2).foregroundColor(.secondary)
                    }
                    Text("Capacity is the maximum the sparse backing image can grow to; \"Used on disk\" is what it actually occupies on your Mac.")
                        .font(.caption2).foregroundColor(.secondary)
                }

                DetailSection(title: "Backing File", icon: "doc") {
                    HStack(spacing: 6) {
                        Text(volume.source ?? "-")
                            .font(InfoTextStyle.monospacedValueFont)
                            .textSelection(.enabled)
                            .lineLimit(2)
                            .truncationMode(.middle)
                        if let source = volume.source, FileManager.default.fileExists(atPath: source) {
                            Button {
                                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: source)])
                            } label: { Image(systemName: "folder") }
                            .buttonStyle(.borderless)
                            .help("Reveal in Finder")
                        }
                    }
                }

                DetailSection(title: "Mounted By", icon: "shippingbox") {
                    if users.isEmpty {
                        Text("No container mounts this volume.").font(.callout).foregroundColor(.secondary)
                    } else {
                        ForEach(users) { container in
                            Button {
                                appNavigation.showContainer(id: container.id, tab: 0)
                            } label: {
                                HStack(spacing: 10) {
                                    StatusDot(isRunning: container.status == .running)
                                    Text(container.name).font(.callout.weight(.medium))
                                    if let mount = container.volumeMounts.first(where: { $0.name == volume.name }) {
                                        Text(mount.destination).font(.caption.monospaced()).foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.caption).foregroundColor(.secondary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .padding(.vertical, 2)
                        }
                    }
                }

                HStack(spacing: 10) {
                    Button { selectedTab = 1 } label: {
                        Label("Browse Contents", systemImage: "folder")
                    }
                    .actionButtonStyle(prominent: true)
                    Button {
                        appNavigation.requestNewContainer(prefill: NewContainerPrefill(volume: volume.name))
                    } label: {
                        Label("Create Container with This Volume", systemImage: "plus")
                    }
                    .actionButtonStyle()
                    Button(role: .destructive) { showingDeleteConfirmation = true } label: {
                        Label("Delete Volume", systemImage: "trash")
                    }
                    .disabled(!users.isEmpty || containerManager.updatingVolumeIDs.contains(volume.name))
                    .help(users.isEmpty ? "" : "Delete the containers that reference it first — the CLI locks a volume while any container, even a stopped one, references it.")
                    Spacer()
                }
                Text("Mount it in a new container as `\(volume.name):/path`. The data lives only inside the ext4 image, so the way to read it is from a container.")
                    .font(.caption2).foregroundColor(.secondary)
            }
            .padding()
        }
    }

    private func contentsSummary(_ volume: ContainerVolume) -> String {
        switch containerManager.volumeUsage(volume) {
        case .mounted:
            return "Mounted — see the Contents tab for a live view"
        case .attached(let stopped):
            return "Attached to the stopped container \(stopped.map(\.name).joined(separator: ", ")) — start it to browse"
        case .unused:
            return volume.displayContents.map { $0 == "empty" ? "Empty filesystem — nothing was ever written to it" : $0 } ?? "-"
        }
    }

    private func contentsTab(_ volume: ContainerVolume) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header(volume)
                VolumeContentsBrowser(volume: volume)
            }
            .padding()
        }
    }
}

// MARK: - Container "Volumes" tab

/// The Volumes tab of a container: one contents browser per mounted named
/// volume (picker when there are several), rooted at the volume — the
/// mount point is shown so the user knows where it appears inside the
/// container.
struct ContainerVolumesView: View {
    let details: ContainerDetails?
    let containerId: String
    let volumeMounts: [VolumeMount]
    @EnvironmentObject var containerManager: ContainerizationWrapper
    @EnvironmentObject var appNavigation: AppNavigation
    @State private var selectedVolume: String = ""

    private var currentMount: VolumeMount? {
        volumeMounts.first { $0.name == selectedVolume } ?? volumeMounts.first
    }
    private var currentVolume: ContainerVolume? {
        currentMount.flatMap { mount in containerManager.volumes.first { $0.name == mount.name } }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if let details {
                    ContainerHeaderView(details: details)
                } else {
                    ProgressView("Loading Details...").padding(.top, 12)
                }

                if let mount = currentMount {
                    HStack(spacing: 12) {
                        if volumeMounts.count > 1 {
                            Picker("Volume", selection: Binding(
                                get: { currentMount?.name ?? "" },
                                set: { selectedVolume = $0 }
                            )) {
                                ForEach(volumeMounts, id: \.self) { m in
                                    Text("\(m.name)  →  \(m.destination)").tag(m.name)
                                }
                            }
                            .frame(maxWidth: 420)
                        } else {
                            Text("Volume").font(.headline)
                            Text(mount.name).font(InfoTextStyle.monospacedValueFont)
                            Text("mounted at").foregroundColor(.secondary).font(.caption)
                            Text(mount.destination).font(InfoTextStyle.monospacedValueFont)
                        }
                        Spacer()
                        Button {
                            appNavigation.showVolume(name: mount.name)
                        } label: {
                            Label("Volume Page", systemImage: "internaldrive")
                        }
                        .controlSize(.small)
                    }

                    if let volume = currentVolume {
                        VolumeContentsBrowser(volume: volume)
                    } else {
                        HStack(spacing: 8) {
                            ProgressView().scaleEffect(0.7)
                            Text("Waiting for the volume list…").font(.caption).foregroundColor(.secondary)
                        }
                    }
                } else {
                    Text("This container mounts no named volumes.").foregroundColor(.secondary)
                }
            }
            .padding()
        }
    }
}

// MARK: - Create sheets

struct CreateNetworkSheet: View {
    @EnvironmentObject var containerManager: ContainerizationWrapper
    let onCreated: (String) -> Void
    let onClose: () -> Void
    @State private var name = ""
    @State private var isCreating = false
    @State private var errorMessage: String?

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isNameValid: Bool {
        let allowed = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_.")
        return !trimmedName.isEmpty && trimmedName.allSatisfy { allowed.contains($0) }
    }
    private var nameTaken: Bool { containerManager.networks.contains { $0.name == trimmedName } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("New Network").font(.headline)
            TextField("Name (e.g. app-net)", text: $name).textFieldStyle(.roundedBorder)
            if !trimmedName.isEmpty && !isNameValid {
                Text("Use letters, digits, '-', '_' or '.' only.").font(.caption).foregroundColor(.orange)
            } else if nameTaken {
                Text("A network named \"\(trimmedName)\" already exists.").font(.caption).foregroundColor(.orange)
            }
            if let errorMessage {
                Text(errorMessage).font(.caption).foregroundColor(.red).textSelection(.enabled)
            }
            SheetActionBar(
                note: "Creates a NAT network with its own subnet (`container network create`). Attach containers to it with the Network option when creating them.",
                primaryTitle: "Create",
                primaryDisabled: !isNameValid || nameTaken || isCreating,
                isWorking: isCreating,
                onPrimary: create,
                onClose: onClose
            )
            .padding(.top, 4)
        }
        .padding()
        .frame(minWidth: 460, minHeight: 200)
    }

    private func create() {
        isCreating = true
        errorMessage = nil
        Task {
            let ok = await containerManager.createNetwork(name: trimmedName)
            isCreating = false
            if ok {
                onCreated(trimmedName)
            } else {
                errorMessage = containerManager.lastErrorMessage
                containerManager.lastErrorMessage = nil
            }
        }
    }
}

struct CreateVolumeSheet: View {
    @EnvironmentObject var containerManager: ContainerizationWrapper
    let onCreated: (String) -> Void
    let onClose: () -> Void
    @State private var name = ""
    @State private var size = ""
    @State private var isCreating = false
    @State private var errorMessage: String?

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isNameValid: Bool {
        let allowed = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_.")
        return !trimmedName.isEmpty && trimmedName.allSatisfy { allowed.contains($0) }
    }
    private var nameTaken: Bool { containerManager.volumes.contains { $0.name == trimmedName } }
    /// `-s` accepts a number with an optional K/M/G/T/P suffix.
    private var isSizeValid: Bool {
        let trimmed = size.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return true }
        return trimmed.range(of: #"^\d+(\.\d+)?\s*[KMGTPkmgtp]?[iI]?[bB]?$"#, options: .regularExpression) != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("New Volume").font(.headline)
            TextField("Name (e.g. pgdata)", text: $name).textFieldStyle(.roundedBorder)
            if !trimmedName.isEmpty && !isNameValid {
                Text("Use letters, digits, '-', '_' or '.' only.").font(.caption).foregroundColor(.orange)
            } else if nameTaken {
                Text("A volume named \"\(trimmedName)\" already exists.").font(.caption).foregroundColor(.orange)
            }
            TextField("Capacity (optional, e.g. 10G — CLI default when empty)", text: $size).textFieldStyle(.roundedBorder)
            if !isSizeValid {
                Text("Enter a size like 512M, 10G or 1T.").font(.caption).foregroundColor(.orange)
            }
            if let errorMessage {
                Text(errorMessage).font(.caption).foregroundColor(.red).textSelection(.enabled)
            }
            SheetActionBar(
                note: "Creates a named volume (`container volume create`) backed by a sparse ext4 image; capacity is the maximum it can grow to. Mount it in a container as `<name>:/path`.",
                primaryTitle: "Create",
                primaryDisabled: !isNameValid || nameTaken || !isSizeValid || isCreating,
                isWorking: isCreating,
                onPrimary: create,
                onClose: onClose
            )
            .padding(.top, 4)
        }
        .padding()
        .frame(minWidth: 460, minHeight: 240)
    }

    private func create() {
        isCreating = true
        errorMessage = nil
        Task {
            let ok = await containerManager.createVolume(name: trimmedName, size: size.isEmpty ? nil : size)
            isCreating = false
            if ok {
                onCreated(trimmedName)
            } else {
                errorMessage = containerManager.lastErrorMessage
                containerManager.lastErrorMessage = nil
            }
        }
    }
}


// MARK: - Contents browser

/// Directory browser and file manager for a volume's filesystem. Listing
/// goes through `ContainerizationWrapper.listVolumeDirectory`; copies, new
/// folders, deletes and previews through `VolumeFileOperations`. Both reach
/// the volume via `exec` when a running container mounts it, otherwise
/// through a short-lived helper container (the only way to read an ext4
/// image from macOS).
struct VolumeContentsBrowser: View {
    let volume: ContainerVolume
    @EnvironmentObject var containerManager: ContainerizationWrapper
    @StateObject private var files = VolumeFileOperations()
    @State private var pathComponents: [String] = []
    @State private var entries: [DirectoryEntry] = []
    @State private var source: ContainerizationWrapper.VolumeListingSource?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showHidden = false

    @State private var selection: Set<String> = []
    @State private var selectionAnchor: String?
    @State private var isDropTargeted = false
    @State private var dropTargetFolder: String?
    @State private var pendingUpload: PendingUpload?
    @State private var pendingDownload: PendingDownload?
    @State private var pendingDelete: [String]?
    @State private var showingNewFolder = false
    @State private var newFolderName = ""
    @State private var preview: VolumeFileOperations.Preview?
    @State private var hoveredEntry: String?

    /// Files waiting for a Replace / Skip decision.
    private struct PendingUpload {
        let urls: [URL]
        let relativeDirectory: String
        let conflicts: [String]
    }

    private struct PendingDownload {
        let names: [String]
        let relativeDirectory: String
        let destination: URL
        let conflicts: [String]
    }

    private var currentPath: String { pathComponents.joined(separator: "/") }
    private var visibleEntries: [DirectoryEntry] {
        (showHidden ? entries : entries.filter { !$0.name.hasPrefix(".") && $0.name != "lost+found" })
            .sorted { lhs, rhs in
                if lhs.isDirectory != rhs.isDirectory { return lhs.isDirectory }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
    }
    private var hiddenCount: Int { entries.count - entries.filter { !$0.name.hasPrefix(".") && $0.name != "lost+found" }.count }

    /// `nil` while only stopped containers reference the volume: nothing can
    /// be read or written then.
    private var access: VolumeFileCommands.Access? { try? containerManager.volumeFileAccess(volume) }
    private var canModify: Bool { access != nil && !files.isBusy && !isLoading }
    private var selectedNames: [String] { visibleEntries.map(\.name).filter { selection.contains($0) } }

    var body: some View {
        DetailSection(title: "Contents", icon: "folder") {
            breadcrumb
            actionBar
            transferStatus

            if isLoading && entries.isEmpty {
                HStack(spacing: 8) {
                    ProgressView().scaleEffect(0.7)
                    Text({
                        switch containerManager.volumeUsage(volume) {
                        case .unused: return "Starting a temporary container to read the volume…"
                        default: return "Reading…"
                        }
                    }())
                        .font(.caption).foregroundColor(.secondary)
                }
            } else if let errorMessage {
                Label(errorMessage, systemImage: "xmark.circle.fill").font(.caption).foregroundColor(.red).textSelection(.enabled)
            } else {
                listing
            }

            HStack(spacing: 4) {
                if let source {
                    switch source {
                    case .runningContainer(let name):
                        Text("Live view through container \(name).").font(.caption2).foregroundColor(.secondary)
                    case .helperContainer(let image):
                        Text("Read with a temporary container (\(image)), removed after each operation.").font(.caption2).foregroundColor(.secondary)
                    }
                }
                if hiddenCount > 0 && !showHidden {
                    Text("· \(hiddenCount) hidden").font(.caption2).foregroundColor(.secondary)
                }
                Spacer()
            }
            if access != nil {
                Text("Double-click a folder to open it or a file to preview it. Drop files from the Finder to copy them in (they get the owner of the folder they land in), or drag items out to the Finder to copy them to the Mac.")
                    .font(.caption2).foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .task(id: "\(volume.name)|\(currentPath)") {
            selection = []
            selectionAnchor = nil
            await load()
        }
        .confirmationDialog(
            pendingUpload.map { "\($0.conflicts.count == 1 ? "“\($0.conflicts[0])” already exists" : "\($0.conflicts.count) items already exist") in \(displayPath($0.relativeDirectory))." } ?? "",
            isPresented: Binding(get: { pendingUpload != nil }, set: { if !$0 { pendingUpload = nil } }),
            titleVisibility: .visible,
            presenting: pendingUpload
        ) { pending in
            Button("Replace", role: .destructive) { startUpload(pending.urls, into: pending.relativeDirectory, replacing: pending.conflicts) }
            if pending.conflicts.count < pending.urls.count {
                Button("Skip Existing") {
                    startUpload(pending.urls.filter { !pending.conflicts.contains($0.lastPathComponent) }, into: pending.relativeDirectory, replacing: [])
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Replacing removes the existing item first, as the Finder does.")
        }
        .confirmationDialog(
            pendingDownload.map { "\($0.conflicts.count == 1 ? "“\($0.conflicts[0])” already exists" : "\($0.conflicts.count) items already exist") in \($0.destination.lastPathComponent)." } ?? "",
            isPresented: Binding(get: { pendingDownload != nil }, set: { if !$0 { pendingDownload = nil } }),
            titleVisibility: .visible,
            presenting: pendingDownload
        ) { pending in
            Button("Replace", role: .destructive) { startDownload(pending.names, from: pending.relativeDirectory, to: pending.destination) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Files with the same name on the Mac are overwritten.")
        }
        .confirmationDialog(
            pendingDelete.map { "Delete \(VolumeFileOperations.describe($0)) from the volume?" } ?? "",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { names in
            Button("Delete", role: .destructive) { performDelete(names) }
            Button("Cancel", role: .cancel) {}
        } message: { names in
            Text("\(names.prefix(5).joined(separator: ", "))\(names.count > 5 ? " and \(names.count - 5) more" : "") will be permanently deleted, folders with everything inside. This can't be undone.")
        }
        .alert("New Folder", isPresented: $showingNewFolder) {
            TextField("Name", text: $newFolderName)
            Button("Create") { performMakeDirectory(newFolderName.trimmingCharacters(in: .whitespaces)) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Create a folder in \(displayPath(currentPath)).")
        }
        .sheet(item: $preview) { item in
            VolumeFilePreviewSheet(
                preview: item,
                onSave: {
                    preview = nil
                    let directory = (item.path as NSString).deletingLastPathComponent
                    chooseDownloadDestination(names: [item.name], from: directory)
                },
                onClose: { preview = nil }
            )
        }
    }

    // MARK: Header rows

    private var breadcrumb: some View {
        HStack(spacing: 6) {
            Button { pathComponents = [] } label: { Image(systemName: "internaldrive") }
                .buttonStyle(.plain)
                .disabled(pathComponents.isEmpty)
                .help("Volume root")
            ForEach(Array(pathComponents.enumerated()), id: \.offset) { index, component in
                Text("/").foregroundColor(.secondary)
                Button(component) { pathComponents = Array(pathComponents.prefix(index + 1)) }
                    .buttonStyle(.plain)
                    .font(InfoTextStyle.monospacedValueFont)
                    .disabled(index == pathComponents.count - 1)
            }
            if pathComponents.isEmpty { Text("/").font(InfoTextStyle.monospacedValueFont).foregroundColor(.secondary) }
            Spacer()
            Toggle("Hidden", isOn: $showHidden).toggleStyle(.checkbox).font(.caption)
            Button { Task { await load() } } label: { Image(systemName: "arrow.clockwise") }
                .buttonStyle(.borderless)
                .disabled(isLoading)
                .help("Refresh")
        }
    }

    private var actionBar: some View {
        HStack(spacing: 8) {
            Button { chooseFilesToUpload() } label: { Label("Add Files…", systemImage: "plus") }
                .help("Copy files or folders from the Mac into this folder")
            Button {
                newFolderName = ""
                showingNewFolder = true
            } label: { Label("New Folder…", systemImage: "folder.badge.plus") }
            Divider().frame(height: 16)
            Button { chooseDownloadDestination(names: selectedNames, from: currentPath) } label: {
                Label("Save to Mac…", systemImage: "square.and.arrow.down")
            }
            .disabled(selection.isEmpty)
            .help("Copy the selected items to a folder on the Mac")
            Button { pendingDelete = selectedNames } label: { Label("Delete…", systemImage: "trash") }
                .disabled(selection.isEmpty)
            Spacer()
            if !selection.isEmpty {
                Text("\(selection.count) selected").font(.caption).foregroundColor(.secondary)
            }
        }
        .controlSize(.small)
        .disabled(!canModify)
    }

    @ViewBuilder
    private var transferStatus: some View {
        if let activity = files.activity {
            HStack(spacing: 10) {
                if let total = activity.bytesTotal, total > 0 {
                    ProgressView(value: min(1, Double(activity.bytesDone) / Double(total))).frame(width: 140)
                } else {
                    ProgressView().controlSize(.small)
                }
                Text(activity.title).font(.caption).lineLimit(1).truncationMode(.middle)
                if activity.bytesDone > 0 {
                    Text(activity.bytesTotal.map { "\(VolumeFileOperations.format(min(activity.bytesDone, $0))) of \(VolumeFileOperations.format($0))" }
                         ?? VolumeFileOperations.format(activity.bytesDone))
                        .font(.caption.monospacedDigit()).foregroundColor(.secondary)
                }
                Spacer()
                if activity.cancellable {
                    Button("Cancel") { files.cancel() }.controlSize(.small)
                }
            }
            .padding(8)
            .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: AppRadius.small))
        } else if let message = files.errorMessage {
            HStack(alignment: .firstTextBaseline) {
                Label(message, systemImage: "xmark.circle.fill").font(.caption).foregroundColor(.red).textSelection(.enabled)
                Spacer()
                Button { files.clearMessages() } label: { Image(systemName: "xmark") }.buttonStyle(.borderless).controlSize(.small)
            }
        } else if let message = files.statusMessage {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Label(message, systemImage: "checkmark.circle.fill").font(.caption).foregroundColor(.green)
                if !files.revealURLs.isEmpty {
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting(files.revealURLs) }
                        .buttonStyle(.link).font(.caption)
                }
                Spacer()
                Button { files.clearMessages() } label: { Image(systemName: "xmark") }.buttonStyle(.borderless).controlSize(.small)
            }
        }
    }

    // MARK: Listing

    @ViewBuilder
    private var listing: some View {
        Group {
            if visibleEntries.isEmpty {
                Text(entries.isEmpty ? "Empty folder. Drop files here or use Add Files…" : "Only hidden entries here (\(hiddenCount)).")
                    .font(.callout).foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 60)
            } else {
                VStack(spacing: 0) {
                    ForEach(visibleEntries) { entry in
                        entryRow(entry)
                        if entry.id != visibleEntries.last?.id { Divider().opacity(0.5) }
                    }
                }
                // Drag rows to the Finder; dragging a selected row takes
                // the whole selection. Copies start only on drop.
                .background(FinderDragSource { itemsForDragAtMouseDown() })
            }
        }
        .background(Color.secondary.opacity(0.05), in: RoundedRectangle(cornerRadius: AppRadius.small))
        .overlay(
            RoundedRectangle(cornerRadius: AppRadius.small)
                .stroke(Color.accentColor, lineWidth: 2)
                .opacity(isDropTargeted && dropTargetFolder == nil ? 1 : 0)
        )
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            guard canModify else { return false }
            receiveDrop(providers, into: currentPath)
            return true
        }
    }

    private func entryRow(_ entry: DirectoryEntry) -> some View {
        let isSelected = selection.contains(entry.name)
        let isDropTarget = dropTargetFolder == entry.name
        return HStack(spacing: 10) {
            Image(systemName: entry.isDirectory ? "folder.fill" : entry.isSymlink ? "arrow.triangle.turn.up.right.diamond" : "doc")
                .foregroundColor(entry.isDirectory ? .accentColor : .secondary)
                .frame(width: 16)
            Text(entry.isSymlink ? "\(entry.name) → \(entry.linkTarget ?? "?")" : entry.name)
                .font(InfoTextStyle.monospacedValueFont)
                .lineLimit(1)
                .truncationMode(.middle)
            if entry.isDirectory {
                Image(systemName: "chevron.right").font(.caption2).foregroundColor(.secondary)
            }
            Spacer()
            Text(entry.displaySize).font(.caption.monospacedDigit()).foregroundColor(.secondary).frame(width: 70, alignment: .trailing)
            Text(entry.modified).font(.caption).foregroundColor(.secondary).frame(width: 110, alignment: .trailing)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            (isDropTarget ? Color.accentColor.opacity(0.25) : isSelected ? Color.accentColor.opacity(0.15) : Color.clear),
            in: RoundedRectangle(cornerRadius: 4)
        )
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { open(entry) }
        .onTapGesture { select(entry) }
        .onHover { inside in
            if inside { hoveredEntry = entry.name } else if hoveredEntry == entry.name { hoveredEntry = nil }
        }
        .contextMenu { contextMenu(for: entry) }
        .onDrop(of: [.fileURL], isTargeted: Binding(
            get: { dropTargetFolder == entry.name },
            set: { targeted in
                guard entry.isDirectory else { return }
                if targeted { dropTargetFolder = entry.name } else if dropTargetFolder == entry.name { dropTargetFolder = nil }
            }
        )) { providers in
            // Files dropped on a folder row land inside that folder.
            guard canModify else { return false }
            let target = entry.isDirectory ? VolumeFileCommands.sanitizedRelativePath(currentPath + "/" + entry.name) : currentPath
            receiveDrop(providers, into: target)
            return true
        }
    }

    @ViewBuilder
    private func contextMenu(for entry: DirectoryEntry) -> some View {
        let targets = selection.contains(entry.name) ? selectedNames : [entry.name]
        if targets.count == 1 {
            Button(entry.isDirectory ? "Open" : "Preview") { open(entry) }
                .disabled(access == nil || (entry.isSymlink && !entry.isDirectory && entry.linkTarget == nil))
            Divider()
        }
        Button("Save to Mac…") { chooseDownloadDestination(names: targets, from: currentPath) }
            .disabled(!canModify)
        Button("Delete…") { pendingDelete = targets }
            .disabled(!canModify)
    }

    // MARK: Interaction

    private func select(_ entry: DirectoryEntry) {
        let modifiers = NSEvent.modifierFlags
        if modifiers.contains(.command) {
            if selection.contains(entry.name) { selection.remove(entry.name) } else { selection.insert(entry.name) }
            selectionAnchor = entry.name
        } else if modifiers.contains(.shift), let anchor = selectionAnchor,
                  let from = visibleEntries.firstIndex(where: { $0.name == anchor }),
                  let to = visibleEntries.firstIndex(where: { $0.name == entry.name }) {
            selection = Set(visibleEntries[min(from, to)...max(from, to)].map(\.name))
        } else {
            selection = [entry.name]
            selectionAnchor = entry.name
        }
    }

    private func open(_ entry: DirectoryEntry) {
        if entry.isDirectory {
            pathComponents.append(entry.name)
            return
        }
        guard let access else { return }
        Task {
            if let result = await files.preview(entry.name, in: currentPath, access: access) {
                preview = result
            }
        }
    }

    /// What a drag starting now would carry: the row under the mouse, or
    /// the whole selection when that row is selected (Finder behaviour).
    private func itemsForDragAtMouseDown() -> [VolumeDragItem] {
        guard let name = hoveredEntry else { return [] }
        return dragItems(selection.contains(name) ? selectedNames : [name])
    }

    /// The entries for a drag out to the Finder; none while the volume
    /// can't be read.
    private func dragItems(_ names: [String]) -> [VolumeDragItem] {
        guard let access, !isLoading else { return [] }
        let byName = Dictionary(visibleEntries.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        return names.compactMap { name in
            guard let entry = byName[name], !(entry.isSymlink && !entry.isDirectory && entry.linkTarget == nil) else { return nil }
            return VolumeDragItem(id: name, isDirectory: entry.isDirectory, relativeDirectory: currentPath, access: access, operations: files)
        }
    }

    private func receiveDrop(_ providers: [NSItemProvider], into relativeDirectory: String) {
        Task {
            var urls: [URL] = []
            for provider in providers where provider.canLoadObject(ofClass: URL.self) {
                if let url = try? await provider.loadFileURL() { urls.append(url) }
            }
            dropTargetFolder = nil
            requestUpload(urls, into: relativeDirectory)
        }
    }

    private func chooseFilesToUpload() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "Add"
        panel.message = "Choose files or folders to copy into \(displayPath(currentPath)) on volume \(volume.name)."
        guard panel.runModal() == .OK else { return }
        requestUpload(panel.urls, into: currentPath)
    }

    /// Checks for name clashes in the destination before copying.
    private func requestUpload(_ urls: [URL], into relativeDirectory: String) {
        // One entry per name: two dropped items called the same would collide.
        var seen = Set<String>()
        let unique = urls.filter { VolumeFileCommands.isValidName($0.lastPathComponent) && seen.insert($0.lastPathComponent).inserted }
        guard !unique.isEmpty else { return }
        Task {
            let existing: Set<String>
            if relativeDirectory == currentPath {
                existing = Set(entries.map(\.name))
            } else {
                existing = Set((try? await containerManager.listVolumeDirectory(volume, path: relativeDirectory).entries.map(\.name)) ?? [])
            }
            let conflicts = unique.map(\.lastPathComponent).filter { existing.contains($0) }
            if conflicts.isEmpty {
                startUpload(unique, into: relativeDirectory, replacing: [])
            } else {
                pendingUpload = PendingUpload(urls: unique, relativeDirectory: relativeDirectory, conflicts: conflicts)
            }
        }
    }

    private func startUpload(_ urls: [URL], into relativeDirectory: String, replacing: [String]) {
        guard let access, !urls.isEmpty else { return }
        Task {
            _ = await files.upload(urls, into: relativeDirectory, replacing: replacing, access: access)
            await load()
        }
    }

    private func chooseDownloadDestination(names: [String], from relativeDirectory: String) {
        guard !names.isEmpty else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Save Here"
        panel.message = "Choose where to save \(VolumeFileOperations.describe(names)) from volume \(volume.name)."
        panel.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        guard panel.runModal() == .OK, let destination = panel.url else { return }
        let conflicts = names.filter { FileManager.default.fileExists(atPath: destination.appendingPathComponent($0).path) }
        if conflicts.isEmpty {
            startDownload(names, from: relativeDirectory, to: destination)
        } else {
            pendingDownload = PendingDownload(names: names, relativeDirectory: relativeDirectory, destination: destination, conflicts: conflicts)
        }
    }

    private func startDownload(_ names: [String], from relativeDirectory: String, to destination: URL) {
        guard let access else { return }
        Task { _ = await files.download(names, from: relativeDirectory, to: destination, access: access) }
    }

    private func performDelete(_ names: [String]) {
        guard let access else { return }
        Task {
            if await files.delete(names, in: currentPath, access: access) { selection.subtract(names) }
            await load()
        }
    }

    private func performMakeDirectory(_ name: String) {
        guard let access else { return }
        Task {
            _ = await files.makeDirectory(name, in: currentPath, access: access)
            await load()
        }
    }

    private func displayPath(_ relative: String) -> String {
        "/" + VolumeFileCommands.sanitizedRelativePath(relative)
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let result = try await containerManager.listVolumeDirectory(volume, path: currentPath)
            entries = result.entries
            source = result.source
            selection.formIntersection(entries.map(\.name))
        } catch {
            entries = []
            errorMessage = error.localizedDescription
        }
    }
}

private extension NSItemProvider {
    /// The file URL of a Finder drag.
    func loadFileURL() async throws -> URL? {
        try await withCheckedThrowingContinuation { continuation in
            _ = loadObject(ofClass: URL.self) { url, error in
                if let error { continuation.resume(throwing: error) } else { continuation.resume(returning: url) }
            }
        }
    }
}

/// Read-only text preview of a file inside a volume (first 256 KB).
struct VolumeFilePreviewSheet: View {
    let preview: VolumeFileOperations.Preview
    let onSave: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "doc.text").font(.title2).foregroundColor(.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text(preview.name).font(.title3.weight(.semibold)).lineLimit(1).truncationMode(.middle)
                    Text("/" + preview.path).font(.caption.monospaced()).foregroundColor(.secondary).lineLimit(1).truncationMode(.middle)
                }
            }

            if let text = preview.text {
                ScrollView([.vertical, .horizontal]) {
                    Text(text.isEmpty ? " " : text)
                        .font(.system(.callout, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                }
                .background(Color(NSColor.textBackgroundColor), in: RoundedRectangle(cornerRadius: AppRadius.small))
                .overlay(RoundedRectangle(cornerRadius: AppRadius.small).stroke(Color.hairline))
                if preview.truncated {
                    Label("Showing the first 256 KB. Save it to the Mac to see the whole file.", systemImage: "scissors")
                        .font(.caption).foregroundColor(.secondary)
                }
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "doc.questionmark").font(.largeTitle).foregroundColor(.secondary)
                    Text("This looks like a binary file, so there's no text to show.").foregroundColor(.secondary)
                    Text("Save it to the Mac to open it with another app.").font(.caption).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            Divider()
            HStack {
                Spacer()
                Button("Close", action: onClose).keyboardShortcut(.cancelAction)
                Button("Save to Mac…", action: onSave).buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
        }
        .padding(24)
        .frame(width: 720, height: 560)
    }
}

// MARK: - Drag to the Finder

/// Starts AppKit file-promise drags from the volume list. SwiftUI's
/// `Transferable` drags were tried first: on macOS 27.2 they exported every
/// item twice (a full copy out of the volume each time) and multi-item
/// drags never reached the Finder. This view takes no clicks; it watches
/// the window's mouse events and, when a press inside its bounds turns into
/// a drag, starts a session with one `NSFilePromiseProvider` per item.
struct FinderDragSource: NSViewRepresentable {
    /// Evaluated on mouse-down; an empty result means no drag.
    var itemsAtMouseDown: () -> [VolumeDragItem]

    func makeNSView(context: Context) -> FinderDragSourceView {
        let view = FinderDragSourceView()
        view.itemsAtMouseDown = itemsAtMouseDown
        return view
    }

    func updateNSView(_ view: FinderDragSourceView, context: Context) {
        view.itemsAtMouseDown = itemsAtMouseDown
    }
}

final class FinderDragSourceView: NSView, NSDraggingSource, NSFilePromiseProviderDelegate {
    var itemsAtMouseDown: () -> [VolumeDragItem] = { [] }
    private var monitor: Any?
    private var pressEvent: NSEvent?
    private var pressItems: [VolumeDragItem] = []
    private nonisolated let promiseQueue: OperationQueue = {
        let queue = OperationQueue()
        queue.qualityOfService = .userInitiated
        return queue
    }()

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
        guard window != nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]) { [weak self] event in
            self?.handle(event)
            return event
        }
    }

    private func handle(_ event: NSEvent) {
        guard event.window === window else { return }
        switch event.type {
        case .leftMouseDown:
            pressEvent = nil
            pressItems = []
            guard !event.modifierFlags.contains(.control),
                  bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
            let items = itemsAtMouseDown()
            guard !items.isEmpty else { return }
            pressEvent = event
            pressItems = items
        case .leftMouseDragged:
            guard let press = pressEvent else { return }
            let dx = event.locationInWindow.x - press.locationInWindow.x
            let dy = event.locationInWindow.y - press.locationInWindow.y
            guard dx * dx + dy * dy > 16 else { return }
            let items = pressItems
            pressEvent = nil
            pressItems = []
            beginDrag(items, from: press)
        default:
            pressEvent = nil
            pressItems = []
        }
    }

    private func beginDrag(_ items: [VolumeDragItem], from press: NSEvent) {
        let location = convert(press.locationInWindow, from: nil)
        let draggingItems = items.enumerated().map { index, item -> NSDraggingItem in
            let type: UTType = item.isDirectory
                ? .folder
                : UTType(filenameExtension: (item.id as NSString).pathExtension) ?? .data
            let provider = NSFilePromiseProvider(fileType: type.identifier, delegate: self)
            provider.userInfo = item
            let draggingItem = NSDraggingItem(pasteboardWriter: provider)
            let offset = CGFloat(min(index, 4)) * 6
            draggingItem.setDraggingFrame(NSRect(x: location.x - 16 + offset, y: location.y - 16 + offset, width: 32, height: 32),
                                          contents: NSWorkspace.shared.icon(for: type))
            return draggingItem
        }
        beginDraggingSession(with: draggingItems, event: press, source: self)
    }

    // NSDraggingSource: copy out to other apps only, never onto our own list.
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .outsideApplication ? .copy : []
    }

    // NSFilePromiseProviderDelegate (called on `promiseQueue`).
    nonisolated func filePromiseProvider(_ provider: NSFilePromiseProvider, fileNameForType fileType: String) -> String {
        (provider.userInfo as? VolumeDragItem)?.id ?? "Untitled"
    }

    nonisolated func filePromiseProvider(_ provider: NSFilePromiseProvider, writePromiseTo url: URL, completionHandler: @escaping (Error?) -> Void) {
        nonisolated(unsafe) let completion = completionHandler
        guard let item = provider.userInfo as? VolumeDragItem else {
            completion(CocoaError(.fileWriteUnknown))
            return
        }
        Task { @MainActor in
            do {
                try await item.write(to: url)
                completion(nil)
            } catch {
                completion(error)
            }
        }
    }

    nonisolated func operationQueue(for filePromiseProvider: NSFilePromiseProvider) -> OperationQueue {
        promiseQueue
    }
}
