import Foundation
import ThinkARKit

/// One line ThinkARKit logged.
struct LogLine: Identifiable, Sendable {
    let id = UUID()
    let date: Date
    let level: ThinkARLogLevel
    let message: String

    var text: String {
        "\(date.formatted(.iso8601.time(includingFractionalSeconds: true))) [\(level)] \(message)"
    }
}

/**
 The SDK's log lines, kept in memory so a tester can read and share them
 from the phone, with no Xcode console. Newest last; the oldest go once
 there are `limit` lines.
 */
@MainActor
@Observable
final class LogBook {
    static let limit = 5000

    private(set) var lines: [LogLine] = []

    func append(_ line: LogLine) {
        lines.append(line)
        if lines.count > Self.limit { lines.removeFirst(lines.count - Self.limit) }
    }

    func clear() {
        lines.removeAll()
    }

    /// Every line as text, for sharing.
    var text: String {
        lines.map(\.text).joined(separator: "\n")
    }

    /// The logger to hand to `ThinkAR.configure`. ThinkARKit calls it from
    /// any thread; each line is stamped there and kept on the main actor.
    nonisolated func logger() -> some ThinkARLogger {
        Recorder(book: self)
    }

    private struct Recorder: ThinkARLogger {
        let book: LogBook
        let printer = ThinkARPrintLogger(includeDebug: true)

        func log(_ level: ThinkARLogLevel, _ message: String) {
            printer.log(level, message)
            let line = LogLine(date: .now, level: level, message: message)
            Task { @MainActor in book.append(line) }
        }
    }
}
