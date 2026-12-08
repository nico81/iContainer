import SwiftUI
import AppKit

/// "Logs" tab of the container detail view.
///
/// Polls `container logs <id> --tail N` on a 3 s timer when the tab is
/// active and appends only new lines (computed via longest-common-prefix
/// against the previous snapshot). RFC 3339 timestamps in each line are
/// parsed so the user-driven "Clear" button can hide everything older
/// than the clear instant.
struct ContainerLogsView: View {
    let details: ContainerDetails?
    let containerId: String
    let isActive: Bool
    @EnvironmentObject var containerManager: ContainerizationWrapper
    @EnvironmentObject var serviceManager: ServiceManager
    /// The last fetch failed while the service was up; the lines already
    /// shown stay and polling retries.
    @State private var fetchFailed = false
    @State private var logAccumulator = ContainerLogAccumulator()
    @State private var isLoadingLogs = false
    /// Single "Follow" toggle. When on: poll for new lines every refresh
    /// interval AND keep the scroll pinned to the latest entry. When off:
    /// no polling, no auto-scroll — the user reads what they have and
    /// presses Refresh manually. Replaces the previous Auto Refresh /
    /// Auto Scroll pair, which always moved together in practice.
    @State private var isFollowing = true
    @State private var filterText = ""
    @State private var showingExplanation = false
    @State private var refreshTask: Task<Void, Never>?
    /// Show the VM boot log (`container logs --boot`) instead of stdio.
    @State private var showBootLog = false
    private let tailLines: Int = 200

    private let refreshIntervalNanos: UInt64 = 3_000_000_000

    var body: some View {
        GeometryReader { proxy in
            let logAreaHeight = max(240, proxy.size.height - 220)
            VStack(alignment: .leading, spacing: 24) {
                if let details = details {
                    ContainerHeaderView(details: details)
                } else {
                    ProgressView("Loading Details...")
                        .padding(.top, 12)
                }
                DetailSection(title: "Logs", icon: "doc.plaintext") {
                    VStack(spacing: 12) {
                        HStack(spacing: 12) {
                            Picker("Log", selection: $showBootLog) {
                                Text("Output").tag(false)
                                Text("Boot").tag(true)
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .fixedSize()
                            .help("Output: what the container prints. Boot: the kernel and init log of its virtual machine.")
                            TextField("Filter", text: $filterText)
                                .textFieldStyle(.roundedBorder)
                            ProgressView()
                                .controlSize(.small)
                                .frame(width: 16, height: 16)
                                .opacity(isLoadingLogs ? 1 : 0)
                            Toggle("Follow", isOn: $isFollowing)
                                .toggleStyle(.switch)
                            Button("Refresh") {
                                Task { await refreshLogs() }
                            }
                            .disabled(isLoadingLogs || isFollowing || !serviceManager.isServiceRunning)
                            Button("Clear") {
                                logAccumulator.clear(at: Date())
                            }
                            Button("Copy") {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(filteredLogs, forType: .string)
                            }
                            Button {
                                showingExplanation = true
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "sparkles")
                                        .foregroundStyle(.appleIntelligence)
                                    Text("Explain")
                                }
                            }
                            .disabled(logAccumulator.text.isEmpty)
                            .help("Analyze these logs with on-device AI")
                        }

                        if !serviceManager.isServiceRunning {
                            logsNotice("Logs paused: the container service is stopped. They resume on their own when it's running again.",
                                       systemImage: "pause.circle.fill")
                        } else if fetchFailed {
                            logsNotice("Couldn't read new logs. Retrying every few seconds.",
                                       systemImage: "exclamationmark.triangle.fill")
                        }

                        ScrollViewReader { proxy in
                            let s = SettingsManager.shared
                            ScrollView {
                                Text(filteredLogs.isEmpty ? "No logs yet." : filteredLogs)
                                    .font(.custom(s.terminalFontName, size: s.terminalFontSize, relativeTo: .body).monospaced())
                                    .foregroundColor(s.forceBlackTerminal ? .white : nil)
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(s.forceBlackTerminal ? 8 : 0)
                                Color.clear
                                    .frame(height: 1)
                                    .id("BOTTOM")
                            }
                            .frame(height: logAreaHeight)
                            .background(s.forceBlackTerminal ? Color.black : Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: s.forceBlackTerminal ? AppRadius.small : 0))
                            .onChange(of: logAccumulator.text) { _, _ in
                                guard isFollowing else { return }
                                proxy.scrollTo("BOTTOM", anchor: .bottom)
                            }
                        }
                    }
                }
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .onAppear { startAutoRefresh() }
        .onDisappear { stopAutoRefresh() }
        .onChange(of: isActive) { _, newValue in
            if newValue {
                startAutoRefresh()
            } else {
                stopAutoRefresh()
            }
        }
        .onChange(of: showBootLog) { _, _ in
            logAccumulator = ContainerLogAccumulator()
            Task { await refreshLogs() }
        }
        .sheet(isPresented: $showingExplanation) {
            LogExplanationSheet(
                subjectLabel: showBootLog ? "\(containerId) (boot log)" : containerId,
                logs: filteredLogs,
                onClose: { showingExplanation = false }
            )
        }
    }

    private func logsNotice(_ text: String, systemImage: String) -> some View {
        Label(text, systemImage: systemImage)
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var filteredLogs: String {
        let trimmed = filterText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return logAccumulator.text }
        return logAccumulator.text
            .components(separatedBy: .newlines)
            .filter { $0.localizedCaseInsensitiveContains(trimmed) }
            .joined(separator: "\n")
    }

    private func startAutoRefresh() {
        stopAutoRefresh()
        guard isActive else { return }
        refreshTask = Task {
            while !Task.isCancelled {
                if isFollowing {
                    await refreshLogs()
                }
                try? await Task.sleep(nanoseconds: refreshIntervalNanos)
            }
        }
    }

    private func stopAutoRefresh() {
        refreshTask?.cancel()
        refreshTask = nil
    }

    private func refreshLogs() async {
        // Paused while the service is down: keep what's on screen.
        guard serviceManager.isServiceRunning else { return }
        isLoadingLogs = true
        defer { isLoadingLogs = false }
        let boot = showBootLog
        let output = await containerManager.fetchContainerLogs(containerId: containerId, tail: tailLines, boot: boot)
        // The picker may have flipped while this fetch ran.
        guard boot == showBootLog else { return }
        if let output {
            logAccumulator.ingest(output)
            fetchFailed = false
        } else {
            // Keep the lines already shown; only an empty view gets the
            // placeholder.
            fetchFailed = serviceManager.isServiceRunning
            if logAccumulator.text.isEmpty { logAccumulator.replaceWithUnavailableMessage() }
        }
    }
}
