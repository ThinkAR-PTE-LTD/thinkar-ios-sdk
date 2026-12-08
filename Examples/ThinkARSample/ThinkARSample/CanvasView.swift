import SwiftUI
import ThinkARKit

/// Canvas mode: draw text, a box and a line on the glass display, each from
/// its own fields, or a whole sample drawing at once.
struct CanvasView: View {
    @Environment(ObservableGlass.self) private var glass
    @State private var call = CallStatus()
    @State private var text = CanvasText()
    @State private var box = CanvasBox()
    @State private var line = CanvasLine()

    private var canvas: GlassCanvas { glass.client.canvas }

    var body: some View {
        Form {
            Section {
                Button("Start canvas") { send { try await canvas.enter() } }
                Button("Stop canvas") { send { try await canvas.exit() } }
                Button("Clear") { send { try await canvas.clear() } }
            } header: {
                Text("Canvas")
            } footer: {
                Text("The display becomes a \(GlassCanvas.width) × \(GlassCanvas.height) surface, origin top left. An Ultra needs its canvas firmware; without it, Start fails.")
            }

            Section {
                TextField("Text", text: $text.value)
                coordinate("X", $text.x, in: 0...GlassCanvas.width)
                coordinate("Y", $text.y, in: 0...GlassCanvas.height)
                Stepper("Size: \(text.size)", value: $text.size, in: 1...8)
                Button("Draw text") {
                    send { try await canvas.drawText(text.value, x: text.x, y: text.y, size: text.size) }
                }
            } header: {
                Text("Text")
            } footer: {
                Text("Size is for V1. The Ultra always draws 24-pixel text.")
            }

            Section {
                coordinate("X", $box.x, in: 0...GlassCanvas.width)
                coordinate("Y", $box.y, in: 0...GlassCanvas.height)
                coordinate("Width", $box.width, in: 1...GlassCanvas.width)
                coordinate("Height", $box.height, in: 1...GlassCanvas.height)
                Stepper("Line width: \(box.lineWidth)", value: $box.lineWidth, in: 1...10)
                Toggle("Filled", isOn: $box.filled)
                Button("Draw box") {
                    send {
                        try await canvas.drawBox(
                            x: box.x, y: box.y, width: box.width, height: box.height,
                            lineWidth: box.lineWidth, filled: box.filled
                        )
                    }
                }
            } header: {
                Text("Box")
            } footer: {
                Text("Filled works on V1 only; the Ultra draws an outline.")
            }

            Section("Line") {
                coordinate("Start X", $line.x1, in: 0...GlassCanvas.width)
                coordinate("Start Y", $line.y1, in: 0...GlassCanvas.height)
                coordinate("End X", $line.x2, in: 0...GlassCanvas.width)
                coordinate("End Y", $line.y2, in: 0...GlassCanvas.height)
                Stepper("Line width: \(line.lineWidth)", value: $line.lineWidth, in: 1...10)
                Button("Draw line") {
                    send {
                        try await canvas.drawLine(
                            x1: line.x1, y1: line.y1, x2: line.x2, y2: line.y2, lineWidth: line.lineWidth
                        )
                    }
                }
            }

            Section {
                Button("Show sample drawing") { send { try await canvas.show(Self.sample) } }
            } footer: {
                Text("Clears the canvas, then draws a box, a label and an arrow in one call.")
            }

            CallErrorRow(status: call)
        }
        .disabled(call.isRunning)
        .navigationTitle("Canvas")
    }

    private func coordinate(_ label: String, _ value: Binding<Int>, in range: ClosedRange<Int>) -> some View {
        LabeledContent(label) {
            TextField(label, value: value, format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .onChange(of: value.wrappedValue) { _, new in
                    value.wrappedValue = min(max(new, range.lowerBound), range.upperBound)
                }
        }
    }

    private func send(_ work: @escaping () async throws -> Void) {
        Task { await call.run(work) }
    }

    /// One small drawing in the middle of the canvas: a labelled box with an
    /// arrow under it. Kept near the centre, where both lenses show it.
    private static let sample: [GlassCanvas.Item] = [
        .box(x: 220, y: 150, width: 200, height: 90, lineWidth: 4),
        .text("Booth 4B", x: 240, y: 180),
        .line(x1: 320, y1: 260, x2: 320, y2: 340, lineWidth: 4),
        .line(x1: 295, y1: 315, x2: 320, y2: 340, lineWidth: 4),
        .line(x1: 345, y1: 315, x2: 320, y2: 340, lineWidth: 4),
    ]
}

private struct CanvasText {
    var value = "Hello from the phone"
    var x = 40
    var y = 40
    var size = 4
}

private struct CanvasBox {
    var x = 40
    var y = 120
    var width = 280
    var height = 160
    var lineWidth = 2
    var filled = false
}

private struct CanvasLine {
    var x1 = 360
    var y1 = 120
    var x2 = 600
    var y2 = 280
    var lineWidth = 2
}
