import Foundation

/// Pure state machine for the container Logs tab.
///
/// The UI polls `container logs --tail N`, receives a full tail snapshot each
/// time, and this accumulator keeps only the visible text plus the previous
/// snapshot needed to append newly-seen lines.
nonisolated struct ContainerLogAccumulator {
    private(set) var text: String = ""
    private var lastSnapshotLines: [String] = []

    mutating func ingest(_ output: String) {
        let lines = output
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: .newlines)
            .filter { !$0.isEmpty }

        let delta: [String]
        if lastSnapshotLines.isEmpty && text.isEmpty {
            delta = lines
        } else {
            delta = deltaLines(previous: lastSnapshotLines, current: lines)
        }

        append(delta)
        lastSnapshotLines = lines
    }

    mutating func replaceWithUnavailableMessage() {
        text = "No logs available."
    }

    /// Empties the view. The last snapshot stays as the baseline, so the
    /// next poll appends only lines that arrive after the clear. No
    /// timestamp filtering: most images don't print RFC 3339 times, and the
    /// boot log mixes timestamped vminitd lines with bare kernel lines — a
    /// filter applied to one snapshot but not the other broke the overlap
    /// and brought cleared lines back.
    mutating func clear() {
        text = ""
    }

    private mutating func append(_ lines: [String]) {
        guard !lines.isEmpty else { return }
        let joined = lines.joined(separator: "\n")
        if text.isEmpty {
            text = joined
        } else {
            text += "\n" + joined
        }
    }

    /// Lines of `current` after its overlap with the end of `previous`.
    /// Each poll returns the last N lines, so once the log outgrows N the
    /// window slides: `previous = [a b c d]`, `current = [c d e f]` → `[e f]`.
    /// No overlap at all means everything is new (a gap bigger than N, or
    /// a recreated container).
    private func deltaLines(previous: [String], current: [String]) -> [String] {
        let maxOverlap = min(previous.count, current.count)
        guard maxOverlap > 0 else { return current }
        for overlap in stride(from: maxOverlap, through: 1, by: -1)
        where previous[previous.count - overlap] == current[0]
            && previous[(previous.count - overlap)...].elementsEqual(current[..<overlap]) {
            return Array(current.dropFirst(overlap))
        }
        return current
    }
}
