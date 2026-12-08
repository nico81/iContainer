import SwiftUI
import AppKit
import Combine

struct ContainerNavigationTarget: Hashable {
    let id: String
    let tab: Int
}

struct MachineNavigationTarget: Hashable {
    let id: String
    let tab: Int
}

enum SidebarSelection: Hashable {
    case service
    case container(ContainerNavigationTarget)
    case machine(MachineNavigationTarget)
    case network(String)
    case volume(String)
}

private enum CreateImageSource: String, CaseIterable, Identifiable {
    case image = "Image"
    case dockerfile = "Build from Dockerfile"
    case docker = "From Docker Container"

    var id: String { rawValue }
}

/// How the image of a Docker container being cloned reaches Apple Container.
private enum DockerImageStrategy: String, CaseIterable, Identifiable {
    case importFromDocker = "Import from Docker"
    case pullFromRegistry = "Pull from registry"

    var id: String { rawValue }
}

private enum ContainerStatusFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case running = "Running"
    case stopped = "Stopped"

    var id: String { rawValue }
}

/// The reorderable sidebar sections (the "Container service" entry is fixed
/// at the top and not part of this set).
private enum SidebarManagedSection: String, CaseIterable, Identifiable {
    case containers
    case machines
    case images
    case networks
    case volumes

    var id: String { rawValue }
}

struct ContentView: View {
    @EnvironmentObject var containerManager: ContainerizationWrapper
    @EnvironmentObject var serviceManager: ServiceManager
    @EnvironmentObject var appNavigation: AppNavigation
    @EnvironmentObject var releaseChecker: ContainerReleaseChecker
    @EnvironmentObject var appReleaseChecker: AppReleaseChecker
    @EnvironmentObject var dockerManager: DockerWrapper
    @EnvironmentObject var updater: UpdaterViewModel
    @Environment(\.openWindow) private var openWindow
    @State private var showingDockerImportSheet = false
    @State private var showingCLIUpdateSheet = false
    @State private var showingCLIReleaseNotes = false
    @State private var cliUpdateAutoStart = false
    @State private var createDockerContainerID: String?
    @State private var createDockerTranslation: DockerTranslation?
    @State private var createDockerImageStrategy: DockerImageStrategy = .importFromDocker
    @State private var isLoadingDockerConfig = false
    @State private var createDockerLoadError: String?
    @State private var createDockerProgress: String?
    @State private var showingCreateContainerSheet = false
    @State private var createImageSource: CreateImageSource = .image
    @State private var createImage = ""
    @State private var createBuildTag = ""
    @State private var createDockerfilePath = ""
    @State private var createBuildContextPath = ""
    @State private var isCreateOptionsExpanded = false
    @State private var createName = ""
    @State private var createPorts = ""
    @State private var createHostPort = ""
    @State private var createContainerPort = ""
    @State private var createVolumes = ""
    @State private var createHostPath = ""
    @State private var createContainerPath = ""
    @State private var createEnv = ""
    @State private var createEnvKey = ""
    @State private var createEnvValue = ""
    @State private var createStartAfterCreation = true
    /// Empty = the CLI's default network.
    @State private var createNetwork = ""
    @State private var isCreatingContainer = false
    @State private var createErrorMessage: String?
    @State private var shouldOpenRegistryLoginAfterCreateSheet = false
    @AppStorage(SettingsManager.Keys.containersExpanded) private var isContainersExpanded = true
    @AppStorage(SettingsManager.Keys.imagesExpanded) private var isImagesExpanded = true
    @AppStorage(SettingsManager.Keys.machinesExpanded) private var isMachinesExpanded = true
    @AppStorage(SettingsManager.Keys.networksExpanded) private var isNetworksExpanded = true
    @AppStorage(SettingsManager.Keys.volumesExpanded) private var isVolumesExpanded = true
    @State private var showingCreateNetworkSheet = false
    @State private var showingCreateVolumeSheet = false
    @State private var showingPruneNetworksConfirmation = false
    @State private var showingPruneVolumesConfirmation = false
    @State private var pruneResultMessage: String?
    @State private var showingCreateMachineSheet = false
    @State private var showingEditMachineSheet = false
    @State private var editingMachineId: String?
    @State private var showingComposeSheet = false
    @State private var composeFileURL: URL?
    @State private var composeParsedFile: ParsedComposeFile?
    @State private var showingComposeOpenError = false
    @State private var composeOpenErrorMessage = ""
    @State private var showingPullImageAlert = false
    @State private var pullImageReference = ""
    @State private var isPullingImage = false
    @State private var showingRegistryLoginSheet = false
    @State private var registryHost = ""
    @State private var registryUsername = ""
    @State private var registryPassword = ""
    @State private var isLoggingInRegistry = false
    @State private var shouldReturnToCreateAfterRegistryLogin = false
    @State private var showingEditContainerSheet = false
    @State private var editingContainerId: String?
    @State private var editImage = ""
    @State private var editName = ""
    @State private var editPorts = ""
    @State private var editHostPort = ""
    @State private var editContainerPort = ""
    @State private var editVolumes = ""
    @State private var editHostPath = ""
    @State private var editContainerPath = ""
    @State private var editEnv = ""
    @State private var editEnvKey = ""
    @State private var editEnvValue = ""
    @State private var isLoadingContainerEditSettings = false
    @State private var isSavingContainerEdit = false
    @State private var selection: SidebarSelection?
    /// The container or machine page open when the service stopped. The
    /// sidebar `List` drops `selection` as soon as that row disappears with
    /// the emptied lists, so the detail column falls back to this and keeps
    /// the page (with its "service stopped" banner). Restored into
    /// `selection` when the service is back and the item is listed again.
    @State private var selectionWhileServiceStopped: SidebarSelection?
    @State private var sidebarSearchQuery: String = ""
    @AppStorage(SettingsManager.Keys.containerStatusFilter) private var containerStatusFilter: ContainerStatusFilter = .all
    @State private var showingContainerFilterPopover = false
    @AppStorage(SettingsManager.Keys.machineStatusFilter) private var machineStatusFilter: ContainerStatusFilter = .all
    @State private var showingMachineFilterPopover = false
    /// Persisted order of the reorderable sidebar sections (comma-separated
    /// raw values of `SidebarManagedSection`).
    @AppStorage(SettingsManager.Keys.sidebarSectionOrder) private var sidebarSectionOrderRaw = "containers,machines,images"
    // Mirrors `SettingsManager.sidebarTinted` via its UserDefaults key, so
    // toggling the preference live-updates the sidebar wash in both windows.
    @AppStorage(SettingsManager.Keys.sidebarTinted) private var sidebarTinted = SettingsManager.Defaults.sidebarTinted
    // When the user asks the system to minimise translucency, drop the
    // accent wash: it's brand decoration on the Liquid Glass control layer,
    // exactly what Reduce Transparency is meant to strip back.
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    // Confirmation state for Stop / Delete triggered by the Container
    // menu commands. The sidebar row owns its own equivalent dialogs for
    // mouse-driven actions; these mirror that behaviour for keyboard
    // shortcuts so the experience matches the inline UI.
    @State private var commandStopTarget: Container?
    @State private var commandDeleteTarget: Container?
    @State private var showingAppReleaseNotes: Bool = false

    /// Containers filtered by the sidebar search query (case-insensitive match
    /// on name and image reference) and the status filter selected from the
    /// "Containers" group menu.
    private var filteredContainers: [Container] {
        let query = sidebarSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        return containerManager.containers.filter { container in
            switch containerStatusFilter {
            case .all: break
            case .running where container.status != .running: return false
            case .stopped where container.status != .stopped: return false
            default: break
            }
            guard !query.isEmpty else { return true }
            return container.name.localizedCaseInsensitiveContains(query)
                || (container.image?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    /// Images filtered by the sidebar search query (case-insensitive match on
    /// the full reference `name:tag`). An empty query returns all images.
    private var filteredImages: [ContainerImage] {
        let query = sidebarSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return containerManager.images }
        return containerManager.images.filter { image in
            image.reference.localizedCaseInsensitiveContains(query)
        }
    }

    /// Machines filtered by the sidebar search query (case-insensitive match
    /// on the machine name). An empty query returns all machines.
    private var filteredMachines: [Machine] {
        let query = sidebarSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        return containerManager.machines.filter { machine in
            switch machineStatusFilter {
            case .all: break
            case .running where machine.status != .running: return false
            case .stopped where machine.status != .stopped: return false
            default: break
            }
            guard !query.isEmpty else { return true }
            return machine.id.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        Group {
            if !containerManager.missingDependencies.isEmpty {
                DependencyErrorView(errors: containerManager.missingDependencies) {
                    cliUpdateAutoStart = true
                    showingCLIUpdateSheet = true
                }
            } else {
                mainContent
            }
        }
        // On the outer Group, not mainContent: the setup screen (no CLI yet)
        // opens it too, and it must survive the swap to mainContent once the
        // install finishes.
        .sheet(isPresented: $showingCLIUpdateSheet) {
            ContainerCLIUpdateSheet(autoStart: cliUpdateAutoStart, onClose: { showingCLIUpdateSheet = false })
        }
        .alert(
            "Container update available",
            isPresented: $releaseChecker.shouldPresentUpdateAlert
        ) {
            Button("Update Now") { cliUpdateAutoStart = true; showingCLIUpdateSheet = true }
            Button("Release Notes") {
                DispatchQueue.main.async { showingCLIReleaseNotes = true }
            }
            Button("Later", role: .cancel) { }
        } message: {
            let latest = releaseChecker.latestVersion ?? "?"
            let installed = releaseChecker.installedVersion ?? "?"
            Text("A newer version of the Apple container CLI is available.\nInstalled v\(installed) · Latest v\(latest)\n\nUpdate Now downloads the signed installer and runs it through the macOS administrator prompt.")
        }
        .alert(
            "iContainer update available",
            isPresented: $appReleaseChecker.shouldPresentUpdateAlert
        ) {
            Button("Install Update…") {
                DispatchQueue.main.async { updater.checkForUpdates() }
            }
            Button("Download") {
                let url = appReleaseChecker.latestReleaseURL ?? AppReleaseChecker.releasesPageURL
                NSWorkspace.shared.open(url)
            }
            Button("Release Notes") {
                // Dispatched so the alert finishes dismissing before the
                // sheet tries to present — SwiftUI dislikes back-to-back
                // modal transitions in the same run-loop pass.
                DispatchQueue.main.async { showingAppReleaseNotes = true }
            }
            Button("Later", role: .cancel) { }
        } message: {
            let latest = appReleaseChecker.latestVersion ?? "?"
            Text("A newer version of iContainer is available.\nInstalled v\(appReleaseChecker.installedVersion) · Latest v\(latest)")
        }
        .sheet(isPresented: $showingAppReleaseNotes) {
            ReleaseNotesSheet(
                title: appReleaseChecker.latestReleaseName ?? "What's new in iContainer",
                version: appReleaseChecker.latestVersion,
                notes: appReleaseChecker.latestReleaseNotes,
                downloadURL: appReleaseChecker.latestReleaseURL ?? AppReleaseChecker.releasesPageURL,
                onClose: { showingAppReleaseNotes = false }
            )
        }
    }

    private var mainContent: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detailView
        }
        .sheet(isPresented: $showingCreateContainerSheet) {
            createContainerSheet
        }
        .sheet(isPresented: $showingRegistryLoginSheet) {
            registryLoginSheet
        }
        .sheet(isPresented: $showingEditContainerSheet) {
            editContainerSheet
        }
        .sheet(isPresented: $showingCreateMachineSheet) {
            CreateMachineSheet(
                onCreated: { name in
                    showingCreateMachineSheet = false
                    selection = .machine(MachineNavigationTarget(id: name, tab: 0))
                },
                onClose: { showingCreateMachineSheet = false }
            )
        }
        .sheet(isPresented: $showingEditMachineSheet) {
            if let machineId = editingMachineId {
                EditMachineConfigSheet(machineId: machineId)
            }
        }
        .sheet(isPresented: $showingComposeSheet) {
            composeSheetContent
        }
        .sheet(isPresented: $showingDockerImportSheet) {
            DockerImportSheet(onClose: { showingDockerImportSheet = false })
        }
        .sheet(isPresented: $showingCLIReleaseNotes) {
            CLIReleaseNotesSheet(
                version: releaseChecker.latestVersion ?? "?",
                installedVersion: releaseChecker.installedVersion,
                notes: releaseChecker.latestReleaseNotes,
                releaseURL: releaseChecker.latestReleaseURL,
                onUpdate: releaseChecker.isUpdateAvailable ? {
                    DispatchQueue.main.async { cliUpdateAutoStart = true; showingCLIUpdateSheet = true }
                } : nil,
                onClose: { showingCLIReleaseNotes = false }
            )
        }
        .onReceive(appNavigation.$cliUpdateRequestID.dropFirst()) { _ in
            cliUpdateAutoStart = appNavigation.cliUpdateAutoStart
            showingCLIUpdateSheet = true
        }
        .sheet(isPresented: $showingCreateNetworkSheet) {
            CreateNetworkSheet(
                onCreated: { name in
                    showingCreateNetworkSheet = false
                    selection = .network(name)
                },
                onClose: { showingCreateNetworkSheet = false }
            )
        }
        .sheet(isPresented: $showingCreateVolumeSheet) {
            CreateVolumeSheet(
                onCreated: { name in
                    showingCreateVolumeSheet = false
                    selection = .volume(name)
                },
                onClose: { showingCreateVolumeSheet = false }
            )
        }
        .confirmationDialog("Prune unused networks?", isPresented: $showingPruneNetworksConfirmation, titleVisibility: .visible) {
            Button("Prune", role: .destructive) { runPrune(networks: true) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Removes every network with no attached containers (`container network prune`).")
        }
        .confirmationDialog("Prune unused volumes?", isPresented: $showingPruneVolumesConfirmation, titleVisibility: .visible) {
            Button("Prune", role: .destructive) { runPrune(networks: false) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Removes every volume no container references — including anonymous ones. Their data is lost. This cannot be undone.")
        }
        .alert("Prune finished", isPresented: Binding(get: { pruneResultMessage != nil }, set: { if !$0 { pruneResultMessage = nil } })) {
            Button("OK", role: .cancel) { pruneResultMessage = nil }
        } message: {
            Text(pruneResultMessage ?? "")
        }
        .alert("Cannot Open Compose File", isPresented: $showingComposeOpenError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(composeOpenErrorMessage)
        }
        .alert("Pull Image", isPresented: $showingPullImageAlert) {
            TextField("repository:tag", text: $pullImageReference)
            Button("Pull") {
                let reference = pullImageReference.trimmingCharacters(in: .whitespacesAndNewlines)
                if !reference.isEmpty {
                    isPullingImage = true
                    Task {
                        await containerManager.pullImage(reference: reference)
                        pullImageReference = ""
                        isPullingImage = false
                    }
                }
            }
            Button("Cancel", role: .cancel) {
                pullImageReference = ""
            }
        } message: {
            Text("Enter the image reference to pull from the registry.")
        }
        .task {
            await containerManager.refreshImages()
        }
        .onReceive(appNavigation.$containerTarget.compactMap { $0 }) { target in
            selection = .container(target)
        }
        .onReceive(appNavigation.$networkTarget.compactMap { $0 }) { name in
            selection = .network(name)
            appNavigation.networkTarget = nil
        }
        .onReceive(appNavigation.$volumeTarget.compactMap { $0 }) { name in
            selection = .volume(name)
            appNavigation.volumeTarget = nil
        }
        .onReceive(appNavigation.$machineTarget.compactMap { $0 }) { target in
            selection = .machine(target)
        }
        .onReceive(appNavigation.$editMachineId.compactMap { $0 }) { machineId in
            openEditMachineSheet(machineId: machineId)
            appNavigation.editMachineId = nil
        }
        .onChange(of: showingCreateContainerSheet) { isPresented in
            guard !isPresented else { return }
            createErrorMessage = nil
            containerManager.lastErrorMessage = nil
            if shouldOpenRegistryLoginAfterCreateSheet {
                shouldOpenRegistryLoginAfterCreateSheet = false
                DispatchQueue.main.async {
                    showingRegistryLoginSheet = true
                }
            }
        }
        .onChange(of: showingRegistryLoginSheet) { isPresented in
            if isPresented, registryHost.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                registryHost = SettingsManager.shared.defaultRegistry
            }
            guard !isPresented, shouldReturnToCreateAfterRegistryLogin else { return }
            shouldReturnToCreateAfterRegistryLogin = false
            DispatchQueue.main.async {
                showingCreateContainerSheet = true
            }
        }
        .onReceive(appNavigation.$editContainerId.compactMap { $0 }) { containerId in
            openEditContainerSheet(containerId: containerId)
            appNavigation.editContainerId = nil
        }
        .onReceive(appNavigation.$serviceRequestID.dropFirst()) { _ in
            selection = .service
        }
        .onReceive(serviceManager.$serviceDetails) { details in
            // The client is the installed binary; the server lags until the
            // service is restarted after an upgrade.
            releaseChecker.updateInstalledVersion(details?.clientVersion ?? serviceManager.cliVersion ?? details?.version)
        }
        .onReceive(serviceManager.$cliVersion) { cliVersion in
            // Keeps the update banner alive while the service is stopped.
            if let cliVersion, serviceManager.serviceDetails?.clientVersion == nil {
                releaseChecker.updateInstalledVersion(cliVersion)
            }
        }
        .task {
            await releaseChecker.checkForUpdateIfNeeded()
        }
        .task {
            await appReleaseChecker.checkForUpdateIfNeeded()
        }
        // Mirror the sidebar selection into AppNavigation so the
        // App-scope command menu can enable/disable items based on
        // the currently-selected container.
        .onChange(of: selection) { newValue in
            if newValue != nil { selectionWhileServiceStopped = nil }
            switch newValue {
            case .container(let target):
                appNavigation.selectedContainerID = target.id
            default:
                appNavigation.selectedContainerID = nil
            }
        }
        // Menu / keyboard shortcut intents from the App scene.
        .onReceive(appNavigation.$newContainerRequestID.dropFirst()) { _ in
            guard serviceManager.isServiceRunning else { return }
            createErrorMessage = nil
            containerManager.lastErrorMessage = nil
            containerManager.lastBuildOutput = nil
            if let prefill = appNavigation.newContainerPrefill {
                if let network = prefill.network { createNetwork = network }
                if let volume = prefill.volume {
                    let mapping = "\(volume):/data"
                    createVolumes = createVolumes.isEmpty ? mapping : createVolumes + ", " + mapping
                    isCreateOptionsExpanded = true
                }
                appNavigation.newContainerPrefill = nil
            }
            showingCreateContainerSheet = true
        }
        .onReceive(appNavigation.$pullImageRequestID.dropFirst()) { _ in
            guard serviceManager.isServiceRunning else { return }
            showingPullImageAlert = true
        }
        .onReceive(appNavigation.$registryLoginRequestID.dropFirst()) { _ in
            showingRegistryLoginSheet = true
        }
        .onReceive(appNavigation.$refreshRequestID.dropFirst()) { _ in
            guard serviceManager.isServiceRunning else { return }
            Task {
                await containerManager.refreshContainers()
                await containerManager.refreshImages()
            }
        }
        .onReceive(appNavigation.$overviewRequestID.dropFirst()) { _ in
            selectionWhileServiceStopped = nil
            selection = nil
        }
        .onChange(of: containerManager.containers) { _, newContainers in
            // If the currently-selected container has been removed (deleted
            // from sidebar / menu bar / Container menu), fall back to the
            // overview so the detail pane doesn't show a "cannot load"
            // error for a container that no longer exists.
            restoreSelectionKeptWhileServiceStopped()
            // While the service is down the lists are emptied on purpose;
            // keep the page open (it shows a "service stopped" banner).
            guard serviceManager.isServiceRunning,
                  case .container(let target) = selection else { return }
            if !newContainers.contains(where: { $0.id == target.id }) {
                selection = nil
            }
        }
        .onChange(of: containerManager.machines) { _, newMachines in
            // Same fallback for a machine deleted while it was selected.
            restoreSelectionKeptWhileServiceStopped()
            guard serviceManager.isServiceRunning,
                  case .machine(let target) = selection else { return }
            if !newMachines.contains(where: { $0.id == target.id }) {
                selection = nil
            }
        }
        .onReceive(appNavigation.$settingsRequestID.dropFirst()) { _ in
            openWindow(id: "settings")
        }
        .onReceive(appNavigation.$containerCommandRequest.compactMap { $0 }) { request in
            handleContainerCommand(request.command)
        }
        .containerDeleteConfirmation(target: $commandDeleteTarget) { container, volumes in
            let id = container.id
            Task {
                await containerManager.deleteContainer(containerId: id, alsoDeletingVolumes: volumes)
            }
            commandDeleteTarget = nil
        }
        .alert(
            "Stop Container?",
            isPresented: Binding(
                get: { commandStopTarget != nil },
                set: { if !$0 { commandStopTarget = nil } }
            ),
            presenting: commandStopTarget
        ) { target in
            Button("Stop", role: .destructive) {
                let id = target.id
                Task {
                    await containerManager.stopContainer(containerId: id)
                }
                commandStopTarget = nil
            }
            Button("Cancel", role: .cancel) {
                commandStopTarget = nil
            }
        } message: { target in
            Text("Are you sure you want to stop the container \"\(target.name)\"?")
        }
    }

    /// Resolves a menu-issued `ContainerCommand` against the currently
    /// selected container. Stop/Delete go through a confirmation alert to
    /// match the inline UI behaviour; Start/Restart/Edit/ShowTab fire
    /// directly.
    private func handleContainerCommand(_ command: ContainerCommand) {
        guard case .container(let target) = selection,
              let container = containerManager.containers.first(where: { $0.id == target.id })
        else { return }

        switch command {
        case .start:
            guard container.status == .stopped else { return }
            Task {
                await containerManager.startContainer(containerId: container.id)
            }
        case .stop:
            guard container.status == .running else { return }
            if SettingsManager.shared.confirmStop {
                commandStopTarget = container
            } else {
                Task { await containerManager.stopContainer(containerId: container.id) }
            }
        case .restart:
            guard container.status == .running else { return }
            Task {
                await containerManager.stopContainer(containerId: container.id)
                await containerManager.startContainer(containerId: container.id)
            }
        case .showTab(let tab):
            selection = .container(ContainerNavigationTarget(id: container.id, tab: tab))
        case .edit:
            openEditContainerSheet(containerId: container.id)
        case .delete:
            if SettingsManager.shared.confirmDelete {
                commandDeleteTarget = container
            } else {
                Task { await containerManager.deleteContainer(containerId: container.id) }
            }
        }
    }

    // MARK: - Reorderable sidebar sections

    /// Section order from the persisted preference, with any missing cases
    /// appended (robust against added/removed sections).
    private var orderedSections: [SidebarManagedSection] {
        let parsed = sidebarSectionOrderRaw
            .split(separator: ",")
            .compactMap { SidebarManagedSection(rawValue: String($0)) }
        let missing = SidebarManagedSection.allCases.filter { !parsed.contains($0) }
        return parsed + missing
    }

    private func moveSection(_ section: SidebarManagedSection, by offset: Int) {
        var order = orderedSections
        guard let index = order.firstIndex(of: section) else { return }
        let target = index + offset
        guard target >= 0, target < order.count else { return }
        order.swapAt(index, target)
        sidebarSectionOrderRaw = order.map(\.rawValue).joined(separator: ",")
    }

    @ViewBuilder
    private func sectionReorderMenu(_ section: SidebarManagedSection) -> some View {
        Button("Move Up") { moveSection(section, by: -1) }
            .disabled(orderedSections.first == section)
        Button("Move Down") { moveSection(section, by: 1) }
            .disabled(orderedSections.last == section)
    }

    private var containersSection: some View {
        Section {
            DisclosureGroup(isExpanded: $isContainersExpanded) {
                ForEach(filteredContainers) { container in
                    NavigationLink(value: SidebarSelection.container(ContainerNavigationTarget(id: container.id, tab: 0))) {
                        ContainerRowView(
                            container: container,
                            onNavigateToTab: { tab in
                                selection = .container(ContainerNavigationTarget(id: container.id, tab: tab))
                            },
                            onEditSettings: {
                                openEditContainerSheet(containerId: container.id)
                            }
                        )
                    }
                }
                if filteredContainers.isEmpty && (!sidebarSearchQuery.isEmpty || containerStatusFilter != .all) {
                    Text("No matching containers")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } label: {
                HStack {
                    Text("Containers")
                    Spacer()
                    Button {
                        showingContainerFilterPopover = true
                    } label: {
                        Image(systemName: containerStatusFilter == .all
                              ? "line.3.horizontal.decrease.circle"
                              : "line.3.horizontal.decrease.circle.fill")
                    }
                    .buttonStyle(.borderless)
                    .help("Filter containers by status")
                    .popover(isPresented: $showingContainerFilterPopover, arrowEdge: .bottom) {
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(ContainerStatusFilter.allCases) { filter in
                                Button {
                                    containerStatusFilter = filter
                                    showingContainerFilterPopover = false
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "checkmark")
                                            .frame(width: 12)
                                            .opacity(filter == containerStatusFilter ? 1 : 0)
                                        Text(filter.rawValue)
                                        Spacer()
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(8)
                        .frame(minWidth: 140)
                    }
                }
                .contextMenu { sectionReorderMenu(.containers) }
            }
        }
    }

    private var machinesSection: some View {
        Section {
            DisclosureGroup(isExpanded: $isMachinesExpanded) {
                if serviceManager.isServiceRunning {
                    ForEach(filteredMachines) { machine in
                        NavigationLink(value: SidebarSelection.machine(MachineNavigationTarget(id: machine.id, tab: 0))) {
                            MachineRowView(
                                machine: machine,
                                onNavigateToTab: { tab in
                                    selection = .machine(MachineNavigationTarget(id: machine.id, tab: tab))
                                },
                                onEditConfig: {
                                    openEditMachineSheet(machineId: machine.id)
                                }
                            )
                        }
                    }
                    if filteredMachines.isEmpty && (!sidebarSearchQuery.isEmpty || machineStatusFilter != .all) {
                        Text("No matching machines")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    EmptyView()
                }
            } label: {
                HStack {
                    Text("Machines")
                    Spacer()
                    if serviceManager.isServiceRunning {
                        Button {
                            showingMachineFilterPopover = true
                        } label: {
                            Image(systemName: machineStatusFilter == .all
                                  ? "line.3.horizontal.decrease.circle"
                                  : "line.3.horizontal.decrease.circle.fill")
                        }
                        .buttonStyle(.borderless)
                        .help("Filter machines by status")
                        .popover(isPresented: $showingMachineFilterPopover, arrowEdge: .bottom) {
                            VStack(alignment: .leading, spacing: 2) {
                                ForEach(ContainerStatusFilter.allCases) { filter in
                                    Button {
                                        machineStatusFilter = filter
                                        showingMachineFilterPopover = false
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: "checkmark")
                                                .frame(width: 12)
                                                .opacity(filter == machineStatusFilter ? 1 : 0)
                                            Text(filter.rawValue)
                                            Spacer()
                                        }
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(8)
                            .frame(minWidth: 140)
                        }
                    }
                }
                .contextMenu { sectionReorderMenu(.machines) }
            }
        }
    }

    private var imagesSection: some View {
        Section {
            DisclosureGroup(isExpanded: $isImagesExpanded) {
                if serviceManager.isServiceRunning {
                    ForEach(filteredImages) { image in
                        ImageRowView(image: image)
                    }
                    if filteredImages.isEmpty && !sidebarSearchQuery.isEmpty {
                        Text("No matching images")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    EmptyView()
                }
            } label: {
                HStack {
                    Text("Images")
                    Spacer()
                    if serviceManager.isServiceRunning {
                        Button {
                            showingPullImageAlert = true
                        } label: {
                            if isPullingImage {
                                ProgressView()
                                    .scaleEffect(0.7)
                            } else {
                                Image(systemName: "square.and.arrow.down")
                            }
                        }
                        .buttonStyle(.borderless)
                        .disabled(isPullingImage)
                        if dockerManager.isInstalled {
                            Button {
                                showingDockerImportSheet = true
                            } label: {
                                Image(systemName: "square.and.arrow.down.on.square")
                            }
                            .buttonStyle(.borderless)
                            .help("Import image from Docker")
                        }
                    }
                }
                .contextMenu { sectionReorderMenu(.images) }
            }
        }
    }

    private var filteredNetworks: [ContainerNetwork] {
        let query = sidebarSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return containerManager.networks }
        return containerManager.networks.filter {
            $0.name.localizedCaseInsensitiveContains(query) || ($0.ipv4Subnet?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    private var filteredVolumes: [ContainerVolume] {
        let query = sidebarSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return containerManager.volumes }
        return containerManager.volumes.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    private var networksSection: some View {
        Section {
            DisclosureGroup(isExpanded: $isNetworksExpanded) {
                if serviceManager.isServiceRunning {
                    ForEach(filteredNetworks) { network in
                        NavigationLink(value: SidebarSelection.network(network.name)) {
                            NetworkRowView(network: network)
                        }
                    }
                    if filteredNetworks.isEmpty && !sidebarSearchQuery.isEmpty {
                        Text("No matching networks").font(.caption).foregroundStyle(.secondary)
                    }
                } else {
                    EmptyView()
                }
            } label: {
                HStack {
                    Text("Networks")
                    Spacer()
                }
                .contextMenu {
                    sectionReorderMenu(.networks)
                    if serviceManager.isServiceRunning {
                        Divider()
                        Button("Prune Unused Networks…") { requestPrune(networks: true) }
                    }
                }
            }
        }
    }

    private var volumesSection: some View {
        Section {
            DisclosureGroup(isExpanded: $isVolumesExpanded) {
                if serviceManager.isServiceRunning {
                    ForEach(filteredVolumes) { volume in
                        NavigationLink(value: SidebarSelection.volume(volume.name)) {
                            VolumeRowView(volume: volume)
                        }
                    }
                    if filteredVolumes.isEmpty && !sidebarSearchQuery.isEmpty {
                        Text("No matching volumes").font(.caption).foregroundStyle(.secondary)
                    }
                    orphanedVolumesFooter
                } else {
                    EmptyView()
                }
            } label: {
                HStack {
                    Text("Volumes")
                    Spacer()
                }
                .contextMenu {
                    sectionReorderMenu(.volumes)
                    if serviceManager.isServiceRunning {
                        Divider()
                        Button("Prune Unused Volumes…") { requestPrune(networks: false) }
                    }
                }
            }
        }
    }

    private var orphanedAnonymousVolumes: [ContainerVolume] {
        containerManager.volumes.filter { $0.isAnonymous && !containerManager.isVolumeInUse($0) }
    }

    /// Anonymous volumes whose container is gone are pure leftovers; say so
    /// in the section itself and offer the cleanup right there.
    @ViewBuilder
    private var orphanedVolumesFooter: some View {
        let orphaned = orphanedAnonymousVolumes
        if !orphaned.isEmpty {
            let bytes = orphaned.compactMap(\.allocatedBytes).reduce(0, +)
            let allEmpty = orphaned.allSatisfy { $0.ext4ItemCount == 0 }
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.orange)
                Text("\(orphaned.count) orphaned anonymous volume\(orphaned.count == 1 ? "" : "s")\(allEmpty ? ", all empty" : "")\(bytes > 0 ? " · \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .binary)) on disk" : "")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Prune…") { requestPrune(networks: false) }
                    .controlSize(.small)
                    .help("Remove every volume no container references")
            }
            .padding(.vertical, 4)
        }
    }

    /// Honors the "confirm prune" preference: skip the dialog when the user
    /// turned it off.
    private func requestPrune(networks: Bool) {
        if SettingsManager.shared.confirmPrune {
            if networks { showingPruneNetworksConfirmation = true } else { showingPruneVolumesConfirmation = true }
        } else {
            runPrune(networks: networks)
        }
    }

    private func runPrune(networks: Bool) {
        Task {
            let output = networks ? await containerManager.pruneNetworks() : await containerManager.pruneVolumes()
            if let output {
                let removed = output.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                let kind = networks ? "network" : "volume"
                pruneResultMessage = removed.isEmpty
                    ? "No unused \(kind)s to remove."
                    : "Removed \(removed.count) \(kind)\(removed.count == 1 ? "" : "s"): \(removed.joined(separator: ", "))"
            } else if let error = containerManager.lastErrorMessage {
                pruneResultMessage = "Prune failed: \(error)"
                containerManager.lastErrorMessage = nil
            }
        }
    }

    private var sidebar: some View {
        List(selection: $selection) {
            Section(header: Text("Container service")) {
                NavigationLink(value: SidebarSelection.service) {
                    ServiceStatusView()
                }
                .contextMenu {
                    Button("Registry Login") {
                        showingRegistryLoginSheet = true
                    }
                }
            }
            ForEach(orderedSections) { section in
                switch section {
                case .containers: containersSection
                case .machines: machinesSection
                case .images: imagesSection
                case .networks: networksSection
                case .volumes: volumesSection
                }
            }
        }
        .listStyle(.sidebar)
        .navigationSplitViewColumnWidth(min: 280, ideal: 320, max: 420)
        .navigationTitle("iContainer")
        // The search field only makes sense when the service is running:
        // when it's stopped both containers and images are empty, so a
        // filter would just dangle next to a blank sidebar. We also reset
        // any leftover query so the next session starts clean.
        .applyIf(serviceManager.isServiceRunning) { view in
            view.searchable(
                text: $sidebarSearchQuery,
                placement: .sidebar,
                prompt: "Filter containers and images"
            )
        }
        .onChange(of: serviceManager.isServiceRunning) { _, isRunning in
            if isRunning {
                restoreSelectionKeptWhileServiceStopped()
            } else {
                switch selection {
                case .container, .machine: selectionWhileServiceStopped = selection
                default: break
                }
                sidebarSearchQuery = ""
                containerManager.clearServiceSnapshot()
            }
        }
        // A flat wash of brand purple across the whole sidebar (opt-out via
        // Settings ▸ Appearance). Applied after `.searchable` so it spans
        // the entire column (search field included) and with hit-testing
        // off so everything stays interactive; `ignoresSafeArea` lets it
        // reach under the toolbar.
        .overlay {
            if sidebarTinted && !reduceTransparency {
                Color.accentColor
                    .opacity(0.12)
                    .allowsHitTesting(false)
                    .ignoresSafeArea()
            }
        }
        .toolbar { addToolbar }
        .alert("Operation Failed", isPresented: errorAlertBinding) {
            if shouldShowRegistryLoginActions {
                Button("Login now") {
                    containerManager.lastErrorMessage = nil
                    showingRegistryLoginSheet = true
                }
                Button("Copy command") {
                    copyRegistryLoginCommand()
                    containerManager.lastErrorMessage = nil
                }
                Button("Cancel", role: .cancel) {
                    containerManager.lastErrorMessage = nil
                }
            } else {
                Button("OK", role: .cancel) {
                    containerManager.lastErrorMessage = nil
                }
            }
        } message: {
            Text(errorAlertMessage)
        }
    }

    /// Service back: select again the page kept while it was stopped, once
    /// its item is listed (lists and status refresh in either order). If
    /// the lists came back without it, it's gone: let the page go.
    private func restoreSelectionKeptWhileServiceStopped() {
        guard serviceManager.isServiceRunning, let kept = selectionWhileServiceStopped else { return }
        switch kept {
        case .container(let target):
            guard !containerManager.containers.isEmpty else { return }
            selectionWhileServiceStopped = nil
            if containerManager.containers.contains(where: { $0.id == target.id }) { selection = kept }
        case .machine(let target):
            guard !containerManager.machines.isEmpty else { return }
            selectionWhileServiceStopped = nil
            if containerManager.machines.contains(where: { $0.id == target.id }) { selection = kept }
        default:
            selectionWhileServiceStopped = nil
        }
    }

    @ViewBuilder
    private var detailView: some View {
        switch selection ?? selectionWhileServiceStopped {
        case .service:
            ServiceDetailView()
        case .container(let target):
            ContainerDetailView(containerId: target.id, initialTab: target.tab)
                .id(target)
        case .machine(let target):
            MachineDetailView(machineId: target.id, initialTab: target.tab)
                .id(target)
        case .network(let name):
            NetworkDetailView(networkName: name)
                .id(name)
        case .volume(let name):
            VolumeDetailView(volumeName: name)
                .id(name)
        default:
            welcomeDashboard
        }
    }

    private var welcomeDashboard: some View {
        WelcomeDashboardView(
            containers: containerManager.containers,
            machines: containerManager.machines,
            imageCount: containerManager.images.count,
            isServiceRunning: serviceManager.isServiceRunning,
            onCreateContainer: {
                createErrorMessage = nil
                containerManager.lastErrorMessage = nil
                containerManager.lastBuildOutput = nil
                showingCreateContainerSheet = true
            },
            onCreateMachine: {
                showingCreateMachineSheet = true
            },
            onPullImage: {
                showingPullImageAlert = true
            },
            onShowService: {
                selection = .service
            },
            onSelectContainer: { container in
                selection = .container(ContainerNavigationTarget(id: container.id, tab: 0))
            },
            onSelectMachine: { machine in
                selection = .machine(MachineNavigationTarget(id: machine.id, tab: 0))
            }
        )
        // Keep the titlebar clean: the dashboard has its own "iContainer"
        // logo + title in-content, so a titlebar title would duplicate it.
        .navigationTitle("")
    }

    private var errorAlertBinding: Binding<Bool> {
        Binding(
            get: { !showingCreateContainerSheet && containerManager.lastErrorMessage != nil },
            set: { newValue in
                if !newValue {
                    containerManager.lastErrorMessage = nil
                }
            }
        )
    }

    @ToolbarContentBuilder
    private var addToolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            if serviceManager.isServiceRunning {
                Menu {
                    Button {
                        createErrorMessage = nil
                        containerManager.lastErrorMessage = nil
                        containerManager.lastBuildOutput = nil
                        showingCreateContainerSheet = true
                    } label: {
                        Label("New Container…", systemImage: "shippingbox")
                    }
                    Button {
                        showingCreateMachineSheet = true
                    } label: {
                        Label("New Machine…", systemImage: "cpu")
                    }
                    Button {
                        showingCreateNetworkSheet = true
                    } label: {
                        Label("New Network…", systemImage: "network")
                    }
                    Button {
                        showingCreateVolumeSheet = true
                    } label: {
                        Label("New Volume…", systemImage: "internaldrive")
                    }
                    Divider()
                    Button {
                        openComposeFile()
                    } label: {
                        Label("Open Compose File…", systemImage: "square.stack.3d.up")
                    }
                    if dockerManager.isInstalled {
                        Divider()
                        Button {
                            showingDockerImportSheet = true
                        } label: {
                            Label("Import Image from Docker…", systemImage: "square.and.arrow.down.on.square")
                        }
                    }
                } label: {
                    Image(systemName: "plus")
                }
                .help("Create a container or machine")
            }

            Button {
                selection = nil
            } label: {
                Image(systemName: "house")
            }
            .help("Show overview")
        }
    }

    private var createContainerSheet: some View {
        ScrollingSheet {
            VStack(alignment: .leading, spacing: 12) {
                Text("Create Container")
                    .font(.headline)

                Picker("Image Source", selection: $createImageSource) {
                    ForEach(availableCreateSources) { source in
                        Text(source.rawValue).tag(source)
                    }
                }
                .pickerStyle(.segmented)

                createImageSourceFields

                if let message = createErrorMessage {
                    createErrorView(message: message)
                }

                TextField("Name (optional)", text: $createName)
                    .textFieldStyle(.roundedBorder)
                if createNameConflict {
                    HStack(spacing: 8) {
                        Label("A container named \"\(trimmedCreateName)\" already exists in Apple Container.", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundColor(.orange)
                        Button("Use \"\(suggestedCreateName)\"") {
                            createName = suggestedCreateName
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        Spacer(minLength: 0)
                    }
                }

                Toggle("Start after creation", isOn: $createStartAfterCreation)
                    .toggleStyle(.checkbox)

                DisclosureGroup("Container Options", isExpanded: $isCreateOptionsExpanded) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            Text("Network").font(.headline)
                            Picker("", selection: $createNetwork) {
                                Text("default").tag("")
                                ForEach(containerManager.networks.filter { !$0.isBuiltin }) { network in
                                    Text(network.ipv4Subnet.map { "\(network.name)  (\($0))" } ?? network.name).tag(network.name)
                                }
                            }
                            .labelsHidden()
                            .frame(maxWidth: 320)
                            Spacer()
                        }
                        if !createNetwork.isEmpty, let domain = containerManager.systemDNSDomain {
                            Text("Containers on \(createNetwork) reach each other as <name> or <name>.\(domain).")
                                .font(.caption2).foregroundColor(.secondary)
                        }

                        MappingPairsEditor(
                            title: "Ports",
                            mappingsText: $createPorts,
                            firstValue: $createHostPort,
                            secondValue: $createContainerPort,
                            isLoading: false,
                            emptyText: "No port mappings added yet.",
                            firstTitle: "Host Port",
                            secondTitle: "Container Port",
                            firstPlaceholder: "Host Port e.g. 8080",
                            secondPlaceholder: "Container Port e.g. 80",
                            formatText: "Format: host:container",
                            iconName: "network",
                            addAction: addPortMapping,
                            removeAction: removePortMapping,
                            browseFirstAction: nil
                        )

                        MappingPairsEditor(
                            title: "Volumes",
                            mappingsText: $createVolumes,
                            firstValue: $createHostPath,
                            secondValue: $createContainerPath,
                            isLoading: false,
                            emptyText: "No volume mappings added yet.",
                            firstTitle: "Host Path",
                            secondTitle: "Container Path",
                            firstPlaceholder: "Host Path e.g. /Users/me/data",
                            secondPlaceholder: "Container Path e.g. /data",
                            formatText: "Format: host-path:container-path",
                            iconName: "externaldrive",
                            addAction: addVolumeMapping,
                            removeAction: removeVolumeMapping,
                            browseFirstAction: browseCreateHostPath
                        )

                        EnvironmentVariablesEditor(
                            environmentText: $createEnv,
                            key: $createEnvKey,
                            value: $createEnvValue,
                            isLoading: false,
                            emptyText: "No environment variables added yet.",
                            addAction: addEnvVariable,
                            removeAction: removeEnvVariable
                        )
                    }
                    .padding(.top, 8)
                }

            }
        } footer: {
            SheetActionBar(
                note: "Image references can be local or remote. Remote images are fetched by the container CLI when needed.",
                primaryTitle: createActionTitle,
                primaryDisabled: !canCreateContainer || isCreatingContainer,
                isWorking: isCreatingContainer,
                onPrimary: runCreateContainer,
                onClose: {
                    createErrorMessage = nil
                    containerManager.lastErrorMessage = nil
                    showingCreateContainerSheet = false
                }
            )
        }
        .frame(minWidth: 720, idealWidth: 920, maxWidth: .infinity, minHeight: 560, idealHeight: 720, maxHeight: .infinity)
        .background(WindowResizeConfigurator(minSize: CGSize(width: 720, height: 560), shouldCenter: showingCreateContainerSheet))
    }

    private func createErrorView(message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Create failed", systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.semibold))

            Text(errorMessage(for: message))
                .font(.caption)
                .textSelection(.enabled)

            HStack(spacing: 8) {
                if shouldOfferRegistryLogin(for: message) {
                    Button("Login now") {
                        createErrorMessage = nil
                        containerManager.lastErrorMessage = nil
                        shouldReturnToCreateAfterRegistryLogin = true
                        shouldOpenRegistryLoginAfterCreateSheet = true
                        showingCreateContainerSheet = false
                    }

                    Button("Copy command") {
                        copyRegistryLoginCommand()
                        createErrorMessage = nil
                        containerManager.lastErrorMessage = nil
                    }
                }

                Button("Dismiss") {
                    createErrorMessage = nil
                    containerManager.lastErrorMessage = nil
                }
            }
            .buttonStyle(.bordered)
        }
        .foregroundColor(.red)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: AppRadius.small))
    }

    @ViewBuilder
    private var createImageSourceFields: some View {
        switch createImageSource {
        case .image:
            HStack(spacing: 8) {
                TextField("Image (local or registry reference)", text: $createImage)
                    .textFieldStyle(.roundedBorder)

                if !containerManager.images.isEmpty {
                    Menu {
                        ForEach(containerManager.images) { image in
                            Button(image.reference) {
                                createImage = image.reference
                                createErrorMessage = nil
                                containerManager.lastErrorMessage = nil
                            }
                        }
                    } label: {
                        Image(systemName: "shippingbox")
                            .frame(width: 16, height: 16)
                    }
                    .menuStyle(.button)
                    .help("Choose local image")
                }
            }
        case .docker:
            VStack(alignment: .leading, spacing: 10) {
                DockerContainerPickerView(
                    selectedContainerID: $createDockerContainerID,
                    translation: createDockerTranslation,
                    isLoading: isLoadingDockerConfig,
                    loadError: createDockerLoadError,
                    onSelect: { id in loadDockerContainerConfiguration(id: id) }
                )
                if createDockerTranslation != nil {
                    Picker("Image", selection: $createDockerImageStrategy) {
                        ForEach(DockerImageStrategy.allCases) { strategy in
                            Text(strategy.rawValue).tag(strategy)
                        }
                    }
                    .pickerStyle(.segmented)
                    TextField("Image reference", text: $createImage)
                        .textFieldStyle(.roundedBorder)
                    Text(createDockerImageStrategy == .importFromDocker
                         ? "Exports the exact image from Docker (`docker save`) and loads it into Apple Container before creating — same bytes, no registry access."
                         : "Apple Container pulls this reference from its registry when creating; tags may resolve to a newer image than the one Docker has.")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    if let progress = createDockerProgress {
                        HStack(spacing: 8) {
                            ProgressView().scaleEffect(0.7)
                            Text(progress).font(.caption).foregroundColor(.secondary)
                        }
                    }
                }
            }
        case .dockerfile:
            VStack(alignment: .leading, spacing: 8) {
                TextField("Image Tag (required)", text: $createBuildTag)
                    .textFieldStyle(.roundedBorder)
                PathPickerRow(
                    title: "Context Folder",
                    placeholder: "Build context folder",
                    path: $createBuildContextPath,
                    systemImage: "folder",
                    action: browseCreateBuildContext
                )
                PathPickerRow(
                    title: "Dockerfile",
                    placeholder: "Dockerfile path",
                    path: $createDockerfilePath,
                    systemImage: "doc.text",
                    action: browseCreateDockerfile
                )
                if let output = containerManager.lastBuildOutput, !output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    ScrollViewReader { proxy in
                        ScrollView {
                            Text(output)
                                .font(.caption.monospaced())
                                .foregroundColor(.secondary)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .id("buildOutputTail")
                        }
                        .frame(maxHeight: 180)
                        .background(Color(NSColor.textBackgroundColor).opacity(0.4))
                        .cornerRadius(AppRadius.small)
                        .onChange(of: output) { _, _ in
                            proxy.scrollTo("buildOutputTail", anchor: .bottom)
                        }
                    }
                }
            }
        }
    }

    private var editContainerSheet: some View {
        ScrollingSheet {
            VStack(alignment: .leading, spacing: 12) {
                Text("Edit Container Settings")
                    .font(.headline)

                TextField("Image (required)", text: $editImage)
                    .textFieldStyle(.roundedBorder)
                TextField("Name (optional)", text: $editName)
                    .textFieldStyle(.roundedBorder)

                MappingPairsEditor(
                    title: "Ports",
                    mappingsText: $editPorts,
                    firstValue: $editHostPort,
                    secondValue: $editContainerPort,
                    isLoading: isLoadingContainerEditSettings,
                    emptyText: "No port mappings configured.",
                    firstTitle: "Host Port",
                    secondTitle: "Container Port",
                    firstPlaceholder: "Host Port e.g. 8080",
                    secondPlaceholder: "Container Port e.g. 80",
                formatText: "Format: host:container",
                iconName: "network",
                addAction: addEditPortMapping,
                removeAction: removeEditPortMapping,
                browseFirstAction: nil
            )

                MappingPairsEditor(
                    title: "Volumes",
                    mappingsText: $editVolumes,
                    firstValue: $editHostPath,
                    secondValue: $editContainerPath,
                    isLoading: isLoadingContainerEditSettings,
                    emptyText: "No volume mappings configured.",
                    firstTitle: "Host Path",
                    secondTitle: "Container Path",
                    firstPlaceholder: "Host Path e.g. /Users/me/data",
                    secondPlaceholder: "Container Path e.g. /data",
                formatText: "Format: host-path:container-path",
                iconName: "externaldrive",
                addAction: addEditVolumeMapping,
                removeAction: removeEditVolumeMapping,
                browseFirstAction: browseEditHostPath
            )

                EnvironmentVariablesEditor(
                    environmentText: $editEnv,
                    key: $editEnvKey,
                    value: $editEnvValue,
                    isLoading: isLoadingContainerEditSettings,
                    emptyText: "No environment variables configured.",
                    addAction: addEditEnvVariable,
                    removeAction: removeEditEnvVariable
                )

            }
        } footer: {
            SheetActionBar(
                note: "Applying settings recreates the container with the new configuration. Files written inside the container (anything not on a volume or bind mount) are lost — the container CLI does not create volumes for an image's VOLUME directives.",
                primaryTitle: "Save",
                primaryDisabled: isLoadingContainerEditSettings || isSavingContainerEdit || editImage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                isWorking: isLoadingContainerEditSettings || isSavingContainerEdit,
                onPrimary: runSaveContainerEdit,
                onClose: { showingEditContainerSheet = false }
            )
        }
        .frame(minWidth: 720, idealWidth: 920, maxWidth: .infinity, minHeight: 560, idealHeight: 720, maxHeight: .infinity)
        .background(WindowResizeConfigurator(minSize: CGSize(width: 720, height: 560), shouldCenter: showingEditContainerSheet))
    }

    private var registryLoginSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Registry Login")
                .font(.headline)

            TextField("Registry Host", text: $registryHost)
                .textFieldStyle(.roundedBorder)
            TextField("Username", text: $registryUsername)
                .textFieldStyle(.roundedBorder)
            SecureField("Password or token", text: $registryPassword)
                .textFieldStyle(.roundedBorder)

            SheetActionBar(
                note: "For Docker Hub use host `registry-1.docker.io` and a Personal Access Token.",
                primaryTitle: "Login",
                primaryDisabled: isLoggingInRegistry || registryHost.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || registryUsername.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || registryPassword.isEmpty,
                isWorking: isLoggingInRegistry,
                onPrimary: runRegistryLogin,
                onClose: { showingRegistryLoginSheet = false }
            )
            .padding(.top, 4)
        }
        .padding()
        .frame(minWidth: 500, minHeight: 260)
    }

    private func parseList(_ raw: String) -> [String] {
        raw
            .replacingOccurrences(of: "\n", with: ",")
            .split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    /// The Docker source only makes sense when a `docker` CLI is present.
    private var availableCreateSources: [CreateImageSource] {
        CreateImageSource.allCases.filter { $0 != .docker || dockerManager.isInstalled }
    }

    private var trimmedCreateName: String {
        createName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The CLI uses `--name` as the container ID, so a duplicate fails only
    /// at `create` time — after a possibly long image import in the Docker
    /// flow. Check up front against the live container list instead.
    private var createNameConflict: Bool {
        // While a create is in flight the new container already shows up in
        // the live list (the wrapper refreshes right after `create`), so the
        // name we are creating would flash as a duplicate. Suspend the check.
        guard !isCreatingContainer else { return false }
        let name = trimmedCreateName
        guard !name.isEmpty else { return false }
        return containerManager.containers.contains { $0.name == name || $0.id == name }
    }

    /// First free `<name>-N` (N ≥ 2) for the inline "Use …" quick fix.
    private var suggestedCreateName: String {
        let taken = Set(containerManager.containers.flatMap { [$0.name, $0.id] })
        var n = 2
        while taken.contains("\(trimmedCreateName)-\(n)") { n += 1 }
        return "\(trimmedCreateName)-\(n)"
    }

    private var canCreateContainer: Bool {
        if createNameConflict { return false }
        switch createImageSource {
        case .image:
            return !createImage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .docker:
            return createDockerTranslation != nil
                && !isLoadingDockerConfig
                && !createImage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .dockerfile:
            return !createBuildTag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && !createDockerfilePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && !createBuildContextPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    private var createActionTitle: String {
        switch createImageSource {
        case .image:
            return "Create"
        case .docker:
            return createDockerImageStrategy == .importFromDocker ? "Import & Create" : "Create"
        case .dockerfile:
            return "Build & Create"
        }
    }

    private func runCreateContainer() {
        guard canCreateContainer, !isCreatingContainer else { return }
        if createImageSource == .docker {
            runCreateFromDocker()
            return
        }

        isCreatingContainer = true
        createErrorMessage = nil
        containerManager.lastErrorMessage = nil
        let name = createName.trimmingCharacters(in: .whitespacesAndNewlines)
        let ports = parseList(createPorts)
        let volumes = parseList(createVolumes)
        let env = parseList(createEnv)

        Task {
            let image: String
            switch createImageSource {
            case .image:
                image = createImage.trimmingCharacters(in: .whitespacesAndNewlines)
            case .docker:
                return // handled by runCreateFromDocker()
            case .dockerfile:
                image = createBuildTag.trimmingCharacters(in: .whitespacesAndNewlines)
                let built = await containerManager.buildImage(
                    tag: image,
                    dockerfilePath: createDockerfilePath,
                    contextDirectory: createBuildContextPath
                )
                if !built {
                    createErrorMessage = containerManager.lastErrorMessage
                    containerManager.lastErrorMessage = nil
                    isCreatingContainer = false
                    return
                }
            }

            var spec = ContainerCreateSpec(
                image: image,
                name: name.isEmpty ? nil : name,
                publishedPorts: ports,
                volumes: volumes,
                environment: env
            )
            if !createNetwork.isEmpty {
                spec.network = createNetwork
                if let domain = containerManager.systemDNSDomain { spec.dnsSearchDomains = [domain] }
            }
            let createdId = await containerManager.createContainer(spec: spec)
            isCreatingContainer = false

            if let message = containerManager.lastErrorMessage {
                createErrorMessage = message
                containerManager.lastErrorMessage = nil
            } else {
                await finishCreate(createdId: createdId)
            }
        }
    }

    /// Shared tail of every create flow: optionally start the new container,
    /// reset the sheet, close it and navigate to the container.
    private func finishCreate(createdId: String?) async {
        let navigationId = containerManager.containers
            .first(where: { $0.id == createdId || $0.name == createdId })?.id
            ?? createdId
        if createStartAfterCreation, let navigationId, !navigationId.isEmpty {
            await containerManager.startContainer(containerId: navigationId)
        }
        resetCreateSheet()
        showingCreateContainerSheet = false
        if let navigationId, !navigationId.isEmpty {
            appNavigation.showContainer(id: navigationId, tab: 0)
        }
    }

    private func resetCreateSheet() {
        createImageSource = .image
        createImage = ""
        createBuildTag = ""
        createDockerfilePath = ""
        createBuildContextPath = ""
        isCreateOptionsExpanded = false
        containerManager.lastBuildOutput = nil
        createName = ""
        createPorts = ""
        createHostPort = ""
        createContainerPort = ""
        createVolumes = ""
        createHostPath = ""
        createContainerPath = ""
        createEnv = ""
        createEnvKey = ""
        createEnvValue = ""
        createStartAfterCreation = true
        createNetwork = ""
        createDockerContainerID = nil
        createDockerTranslation = nil
        createDockerImageStrategy = .importFromDocker
        createDockerLoadError = nil
        createDockerProgress = nil
    }

    // MARK: - Create from a Docker container

    /// Inspects the chosen Docker container, translates it and prefills the
    /// editable fields (name, ports, volumes, env, image). Everything else the
    /// translation carries (entrypoint, command, workdir, user, resources,
    /// network, capabilities) is kept in `createDockerTranslation` and shown
    /// read-only in the picker's summary.
    private func loadDockerContainerConfiguration(id: String) {
        createDockerContainerID = id
        createDockerTranslation = nil
        createDockerLoadError = nil
        createErrorMessage = nil
        isLoadingDockerConfig = true
        Task {
            guard let inspect = await dockerManager.inspectContainer(id: id) else {
                createDockerLoadError = dockerManager.lastErrorMessage ?? "Could not inspect the Docker container."
                dockerManager.lastErrorMessage = nil
                isLoadingDockerConfig = false
                return
            }
            var imageEnvironment: [String] = []
            if let reference = inspect.imageReference {
                imageEnvironment = await dockerManager.imageEnvironment(reference: reference)
            }
            let translation = DockerParsers.translate(inspect, imageEnvironment: imageEnvironment)
            let spec = translation.spec
            createDockerTranslation = translation
            createImage = spec.image
            createName = spec.name ?? ""
            createPorts = spec.publishedPorts.joined(separator: ", ")
            createVolumes = spec.volumes.joined(separator: ", ")
            createEnv = spec.environment.joined(separator: ", ")
            isCreateOptionsExpanded = !(spec.publishedPorts.isEmpty && spec.volumes.isEmpty && spec.environment.isEmpty)
            await dockerManager.refreshImages()
            createDockerImageStrategy = dockerManager.hasImage(reference: spec.image) ? .importFromDocker : .pullFromRegistry
            isLoadingDockerConfig = false
        }
    }

    private func runCreateFromDocker() {
        guard let translation = createDockerTranslation else { return }
        isCreatingContainer = true
        createErrorMessage = nil
        containerManager.lastErrorMessage = nil

        var spec = translation.spec
        spec.image = createImage.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = createName.trimmingCharacters(in: .whitespacesAndNewlines)
        spec.name = name.isEmpty ? nil : name
        spec.publishedPorts = parseList(createPorts)
        spec.volumes = parseList(createVolumes)
        spec.environment = parseList(createEnv)
        if let domain = containerManager.systemDNSDomain {
            spec.dnsSearchDomains = [domain]
        }
        let strategy = createDockerImageStrategy

        Task {
            defer {
                isCreatingContainer = false
                createDockerProgress = nil
            }

            if strategy == .importFromDocker {
                createDockerProgress = "Exporting \(spec.image) from Docker…"
                do {
                    let outcome = try await dockerManager.saveImage(reference: spec.image, to: FileManager.default.temporaryDirectory)
                    createDockerProgress = "Loading image into Apple Container…"
                    let loaded = await containerManager.loadImage(fromArchive: outcome.archiveURL)
                    try? FileManager.default.removeItem(at: outcome.archiveURL)
                    guard let loaded else {
                        createErrorMessage = containerManager.lastErrorMessage ?? "Image import failed."
                        containerManager.lastErrorMessage = nil
                        return
                    }
                    // Use the fully qualified reference the store reports, so
                    // `create` resolves the imported image instead of pulling.
                    if let loadedReference = loaded.first {
                        spec.image = loadedReference
                    }
                } catch {
                    createErrorMessage = error.localizedDescription
                    return
                }
            }

            for volume in translation.volumesToCreate {
                createDockerProgress = "Creating volume \(volume)…"
                guard await containerManager.ensureVolumeExists(named: volume) else {
                    createErrorMessage = containerManager.lastErrorMessage ?? "Could not create volume \(volume)."
                    containerManager.lastErrorMessage = nil
                    return
                }
            }
            if let network = translation.networkToCreate {
                createDockerProgress = "Creating network \(network)…"
                guard await containerManager.ensureNetworkExists(named: network) else {
                    createErrorMessage = containerManager.lastErrorMessage ?? "Could not create network \(network)."
                    containerManager.lastErrorMessage = nil
                    return
                }
            }

            createDockerProgress = "Creating container…"
            let createdId = await containerManager.createContainer(spec: spec)
            if let message = containerManager.lastErrorMessage {
                createErrorMessage = message
                containerManager.lastErrorMessage = nil
                return
            }
            await finishCreate(createdId: createdId)
        }
    }

    private func openEditMachineSheet(machineId: String) {
        editingMachineId = machineId
        showingEditMachineSheet = true
    }

    // MARK: - Compose (MVP)

    @ViewBuilder
    private var composeSheetContent: some View {
        if let url = composeFileURL, let parsed = composeParsedFile {
            ComposeSheet(fileURL: url, parsed: parsed, onClose: { showingComposeSheet = false })
        }
    }

    /// Entry point for the compose MVP: pick a `compose.yaml` /
    /// `compose.yml` / `docker-compose.yml`, parse it with the pure
    /// `ComposeParser`, and present the review sheet. Parsing never touches
    /// the CLI, so this works even if `container` isn't running yet — only
    /// pressing "Up" in the sheet does.
    private func openComposeFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.prompt = "Open"
        panel.message = "Choose a compose file (compose.yaml, compose.yml, or docker-compose.yml)."
        guard panel.runModal() == .OK, let url = panel.url else { return }

        guard let contents = try? String(contentsOf: url, encoding: .utf8) else {
            composeOpenErrorMessage = "Could not read \"\(url.lastPathComponent)\"."
            showingComposeOpenError = true
            return
        }
        guard let parsed = ComposeParser.parse(contents) else {
            composeOpenErrorMessage = "\"\(url.lastPathComponent)\" doesn't look like a compose file — no 'services:' section was found."
            showingComposeOpenError = true
            return
        }

        composeFileURL = url
        composeParsedFile = parsed
        showingComposeSheet = true
    }

    private func openEditContainerSheet(containerId: String) {
        editingContainerId = containerId
        let listed = containerManager.containers.first(where: { $0.id == containerId })
        editImage = listed?.image ?? ""
        editName = listed?.name ?? ""
        editPorts = ""
        editHostPort = ""
        editContainerPort = ""
        editVolumes = ""
        editHostPath = ""
        editContainerPath = ""
        editEnv = ""
        editEnvKey = ""
        editEnvValue = ""
        isLoadingContainerEditSettings = true
        showingEditContainerSheet = true

        Task {
            if let settings = await containerManager.editableSettings(containerId: containerId) {
                editImage = settings.image
                editName = settings.name
                editPorts = settings.ports.joined(separator: ", ")
                editVolumes = settings.volumes.joined(separator: ", ")
                editEnv = settings.environment.joined(separator: ", ")
            }
            isLoadingContainerEditSettings = false
        }
    }

    private func runSaveContainerEdit() {
        guard let containerId = editingContainerId, !isSavingContainerEdit else { return }
        let image = editImage.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !image.isEmpty else { return }

        isSavingContainerEdit = true
        let name = editName.trimmingCharacters(in: .whitespacesAndNewlines)
        let ports = parseList(editPorts)
        let volumes = parseList(editVolumes)
        let env = parseList(editEnv)

        Task {
            let success = await containerManager.updateContainerSettings(
                containerId: containerId,
                image: image,
                name: name.isEmpty ? nil : name,
                publishedPorts: ports,
                volumes: volumes,
                environment: env
            )
            isSavingContainerEdit = false
            if success {
                let targetTab: Int
                if case .container(let target) = selection {
                    targetTab = target.tab
                } else {
                    targetTab = 0
                }
                if !name.isEmpty,
                   let recreated = containerManager.containers.first(where: { $0.name == name }) {
                    selection = .container(ContainerNavigationTarget(id: recreated.id, tab: targetTab))
                } else if let recreated = containerManager.containers.last(where: { ($0.image ?? "") == image }) {
                    selection = .container(ContainerNavigationTarget(id: recreated.id, tab: targetTab))
                }
                showingEditContainerSheet = false
            }
        }
    }

    private var isRegistryAuthError: Bool {
        guard let message = containerManager.lastErrorMessage else { return false }
        return isRegistryAuthError(message)
    }

    private var shouldShowRegistryLoginActions: Bool {
        guard let message = containerManager.lastErrorMessage else { return false }
        return shouldOfferRegistryLogin(for: message)
    }

    private var errorAlertMessage: String {
        guard let message = containerManager.lastErrorMessage else {
            return "Unknown error"
        }
        return errorMessage(for: message)
    }

    private func isRegistryAuthError(_ message: String) -> Bool {
        ContainerizationWrapper.isRegistryAuthError(message)
    }

    private func shouldOfferRegistryLogin(for message: String) -> Bool {
        isRegistryAuthError(message)
            && !isLikelyImageReferenceError(message)
    }

    private func errorMessage(for message: String) -> String {
        if isLikelyImageReferenceError(message) {
            return "Image reference not found or incomplete.\n\(message)\n\nDocker Hub looked under the official `library` namespace, which usually means the image name is missing its owner/namespace or is misspelled. Use the full reference, for example `owner/image:tag`, or choose a local image from the image picker."
        }
        if isRegistryAuthError(message) {
            if let hosts = authenticatedRegistryHosts, !hosts.isEmpty {
                return "Registry rejected the image pull.\n\(message)\n\nSaved credentials exist for \(hosts.joined(separator: ", ")). Check that the image reference includes the correct namespace, for example owner/image:tag, that the repository is accessible, and that the saved token has permission."
            }
            return "Registry authentication required.\n\(message)\n\nOpen the guided login to authenticate and retry."
        }
        return message
    }

    private func isLikelyImageReferenceError(_ message: String) -> Bool {
        hasSavedRegistryCredentials
            && ContainerizationWrapper.isLikelyDockerHubImageReferenceError(message)
    }

    private var hasSavedRegistryCredentials: Bool {
        guard let hosts = authenticatedRegistryHosts else { return false }
        return !hosts.isEmpty
    }

    private var authenticatedRegistryHosts: [String]? {
        if case .authenticated(let hosts) = containerManager.registryAuthState {
            return hosts
        }
        return nil
    }

    private func runRegistryLogin() {
        guard !isLoggingInRegistry else { return }
        isLoggingInRegistry = true

        let host = registryHost.trimmingCharacters(in: .whitespacesAndNewlines)
        let username = registryUsername.trimmingCharacters(in: .whitespacesAndNewlines)
        let password = registryPassword

        Task {
            let success = await containerManager.loginRegistry(host: host, username: username, password: password)
            isLoggingInRegistry = false
            if success {
                registryPassword = ""
                showingRegistryLoginSheet = false
            }
        }
    }

    private func copyRegistryLoginCommand() {
        let host = registryHost.trimmingCharacters(in: .whitespacesAndNewlines)
        let username = registryUsername.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedHost = host.isEmpty ? SettingsManager.shared.defaultRegistry : host
        let resolvedUser = username.isEmpty ? "<username>" : username
        let command = containerManager.registryLoginCommand(host: resolvedHost, username: resolvedUser)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(command, forType: .string)
    }

    private func addPortMapping() {
        let host = createHostPort.trimmingCharacters(in: .whitespacesAndNewlines)
        let container = createContainerPort.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !host.isEmpty, !container.isEmpty else { return }
        let mapping = "\(host):\(container)"
        if createPorts.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            createPorts = mapping
        } else {
            createPorts += ", \(mapping)"
        }
        createHostPort = ""
        createContainerPort = ""
    }

    private func addEditPortMapping() {
        let host = editHostPort.trimmingCharacters(in: .whitespacesAndNewlines)
        let container = editContainerPort.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !host.isEmpty, !container.isEmpty else { return }
        let mapping = "\(host):\(container)"
        if editPorts.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            editPorts = mapping
        } else {
            editPorts += ", \(mapping)"
        }
        editHostPort = ""
        editContainerPort = ""
    }

    private func addVolumeMapping() {
        let host = createHostPath.trimmingCharacters(in: .whitespacesAndNewlines)
        let container = createContainerPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !host.isEmpty, !container.isEmpty else { return }
        let mapping = "\(host):\(container)"
        if createVolumes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            createVolumes = mapping
        } else {
            createVolumes += ", \(mapping)"
        }
        createHostPath = ""
        createContainerPath = ""
    }

    private func addEditVolumeMapping() {
        let host = editHostPath.trimmingCharacters(in: .whitespacesAndNewlines)
        let container = editContainerPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !host.isEmpty, !container.isEmpty else { return }
        let mapping = "\(host):\(container)"
        if editVolumes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            editVolumes = mapping
        } else {
            editVolumes += ", \(mapping)"
        }
        editHostPath = ""
        editContainerPath = ""
    }

    private func browseCreateHostPath() {
        if let path = chooseHostPath() {
            createHostPath = path
        }
    }

    private func browseEditHostPath() {
        if let path = chooseHostPath() {
            editHostPath = path
        }
    }

    private func browseCreateBuildContext() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.prompt = "Choose"
        panel.message = "Choose the folder used as the Docker build context."
        if panel.runModal() == .OK, let url = panel.url {
            createBuildContextPath = url.path
            let defaultDockerfile = url.appendingPathComponent("Dockerfile").path
            if createDockerfilePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               FileManager.default.fileExists(atPath: defaultDockerfile) {
                createDockerfilePath = defaultDockerfile
            }
        }
    }

    private func browseCreateDockerfile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.prompt = "Choose"
        panel.message = "Choose a Dockerfile or Containerfile."
        if panel.runModal() == .OK, let url = panel.url {
            createDockerfilePath = url.path
            if createBuildContextPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                createBuildContextPath = url.deletingLastPathComponent().path
            }
        }
    }

    private func chooseHostPath() -> String? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = "Choose"
        panel.message = "Choose a file or folder to mount from the host."
        return panel.runModal() == .OK ? panel.url?.path : nil
    }

    private var portMappings: [String] {
        parseList(createPorts)
    }

    private var editPortMappings: [String] {
        parseList(editPorts)
    }

    private var volumeMappings: [String] {
        parseList(createVolumes)
    }

    private var editVolumeMappings: [String] {
        parseList(editVolumes)
    }

    private var envVariables: [String] {
        parseList(createEnv)
    }

    private var editEnvVariables: [String] {
        parseList(editEnv)
    }

    private func removePortMapping(_ mapping: String) {
        let updated = portMappings.filter { $0 != mapping }
        createPorts = updated.joined(separator: ", ")
    }

    private func removeEditPortMapping(_ mapping: String) {
        let updated = editPortMappings.filter { $0 != mapping }
        editPorts = updated.joined(separator: ", ")
    }

    private func removeVolumeMapping(_ mapping: String) {
        let updated = volumeMappings.filter { $0 != mapping }
        createVolumes = updated.joined(separator: ", ")
    }

    private func removeEditVolumeMapping(_ mapping: String) {
        let updated = editVolumeMappings.filter { $0 != mapping }
        editVolumes = updated.joined(separator: ", ")
    }

    private func addEnvVariable() {
        let key = createEnvKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }
        let value = createEnvValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let entry = value.isEmpty ? key : "\(key)=\(value)"
        if createEnv.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            createEnv = entry
        } else {
            createEnv += ", \(entry)"
        }
        createEnvKey = ""
        createEnvValue = ""
    }

    private func addEditEnvVariable() {
        let key = editEnvKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }
        let value = editEnvValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let entry = value.isEmpty ? key : "\(key)=\(value)"
        if editEnv.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            editEnv = entry
        } else {
            editEnv += ", \(entry)"
        }
        editEnvKey = ""
        editEnvValue = ""
    }

    private func removeEnvVariable(_ variable: String) {
        let updated = envVariables.filter { $0 != variable }
        createEnv = updated.joined(separator: ", ")
    }

    private func removeEditEnvVariable(_ variable: String) {
        let updated = editEnvVariables.filter { $0 != variable }
        editEnv = updated.joined(separator: ", ")
    }
}


struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .environmentObject(ContainerizationWrapper())
            .environmentObject(ContainerStatsStore())
            .environmentObject(ServiceManager())
            .environmentObject(AppNavigation())
            .environmentObject(ContainerReleaseChecker())
            .environmentObject(AppReleaseChecker())
    }
}
