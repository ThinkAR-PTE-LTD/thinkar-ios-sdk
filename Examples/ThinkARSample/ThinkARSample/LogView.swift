import CoreTransferable
import SwiftUI
import ThinkARKit
import UniformTypeIdentifiers

/// What ThinkARKit logged this run, newest first, to read on the phone or
/// share as a text file.
struct LogView: View {
    @Environment(LogBook.self) private var book

    var body: some View {
        List {
            if book.lines.isEmpty {
                ContentUnavailableView(
                    "No log lines yet",
                    systemImage: "text.alignleft",
                    description: Text("Connect a glass or use a feature; ThinkARKit's lines show here.")
                )
            }
            ForEach(book.lines.reversed()) { line in
                LogLineRow(line: line)
            }
        }
        .navigationTitle("Log")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("Clear", role: .destructive) { book.clear() }
                    .disabled(book.lines.isEmpty)
                ShareLink(
                    item: LogFile(text: book.text),
                    preview: SharePreview("ThinkAR log")
                )
                .disabled(book.lines.isEmpty)
            }
        }
    }
}

private struct LogLineRow: View {
    let line: LogLine

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.small) {
            HStack {
                Text(String(describing: line.level).uppercased())
                    .foregroundStyle(color)
                    .fontWeight(.semibold)
                Text(line.date, format: .dateTime.hour().minute().second())
                    .foregroundStyle(.secondary)
            }
            .font(Theme.logFont)
            Text(line.message)
                .font(Theme.logFont)
                .textSelection(.enabled)
        }
        .accessibilityElement(children: .combine)
    }

    private var color: Color {
        switch line.level {
        case .error: Theme.error
        case .warning: Theme.busy
        case .debug: .secondary
        @unknown default: .secondary
        }
    }
}

/// The log as a `.txt` file for the share sheet.
struct LogFile: Transferable {
    let text: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .plainText) { file in
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("thinkar-log-\(Int(Date.now.timeIntervalSince1970)).txt")
            try file.text.write(to: url, atomically: true, encoding: .utf8)
            return SentTransferredFile(url)
        }
    }
}
