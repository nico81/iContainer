import Foundation

/// Pure state machine for the container Logs tab.
///
/// The UI polls `container logs --tail N`, receives a full tail snapshot each
/// time, and this accumulator keeps only the visible text plus the previous
/// snapshot needed to append newly-seen lines.
nonisolated struct ContainerLogAccumulator {
    private(set) var text: String = ""
    private var lastSnapshotLines: [String] = []
    private var lastClearDate: Date = .distantPast

    mutating func ingest(_ output: String) {
        let lines = output
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: .newlines)
            .filter { !$0.isEmpty }
            .filter { line in
                lineTimestamp(line) >= lastClearDate
            }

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

    /// Empties the view. The last snapshot is kept as the baseline, so the
    /// next poll appends only lines that arrive after the clear — whether
    /// or not they carry a timestamp (most images don't use RFC 3339).
    mutating func clear(at date: Date) {
        text = ""
        lastClearDate = date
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

    private func lineTimestamp(_ line: String) -> Date {
        if let parsed = parseRFC3339(line) {
            return parsed
        }
        return lastClearDate
    }

    private func parseRFC3339(_ line: String) -> Date? {
        let pattern = #"^\s*(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?Z)\s"#
        guard let match = line.range(of: pattern, options: .regularExpression) else {
            return nil
        }
        let token = String(line[match]).trimmingCharacters(in: .whitespaces)
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: token) {
            return date
        }
        let isoNoFrac = ISO8601DateFormatter()
        isoNoFrac.formatOptions = [.withInternetDateTime]
        return isoNoFrac.date(from: token)
    }
}
