import SwiftUI
import ThinkARKit

/// The glass screen while there is a glass, the connect screen otherwise.
struct RootView: View {
    @Environment(ObservableGlass.self) private var glass

    var body: some View {
        NavigationStack {
            Group {
                if let connected = glass.state.glass {
                    GlassView(glass: connected)
                } else {
                    ConnectView()
                }
            }
            .navigationTitle("ThinkARKit Sample")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink { LogView() } label: { Label("Log", systemImage: "doc.text.magnifyingglass") }
                }
            }
        }
    }
}
