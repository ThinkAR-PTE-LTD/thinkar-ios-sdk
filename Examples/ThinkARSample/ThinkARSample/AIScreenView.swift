import SwiftUI
import ThinkARKit

/// The glass AI screen with no AI server: each button sends one command, so
/// a partner can see what the glass does with it.
struct AIScreenView: View {
    @Environment(ObservableGlass.self) private var glass
    @State private var call = CallStatus()
    @State private var reply = "Sunny and 24 degrees, with a light breeze from the sea."
    @State private var card = CardKind.weather
    @State private var weather = WeatherFields()
    @State private var news = NewsFields()
    @State private var sports = SportsFields()
    @State private var stock = StockFields()

    private var screen: GlassAIScreen { glass.client.aiScreen }

    var body: some View {
        Form {
            Section {
                Button("Open") { send { try await screen.open() } }
                Button("Open and listen") { send { try await screen.open(listening: true) } }
                Button("Close") { send { try await screen.close() } }
            } header: {
                Text("Screen")
            } footer: {
                Text("Open keeps the glass mic off; Open and listen turns it on. Close takes a V1 glass to its menu. On an Ultra the AI screen is its home screen, so Close clears the reply or card and stays there.")
            }

            // A V1 glass draws its own animation, so only a glass that shows
            // the status gets these.
            if glass.state.glass?.capabilities.contains(.aiScreenStatus) == true {
                Section {
                    ForEach(GlassAIScreen.Status.allCases, id: \.self) { status in
                        Button(status.label) { send { try await screen.setStatus(status) } }
                    }
                } header: {
                    Text("Status")
                } footer: {
                    Text("Moves the glass's animation while its AI screen is up. An Ultra animates only listening and thinking; idle and done show the still image, idle also clears the reply, and listening or thinking goes back to idle after 30 seconds.")
                }
            }

            Section {
                TextField("Reply", text: $reply, axis: .vertical)
                Button("Send reply") { send { try await screen.showReply(reply) } }
                Button("Type the reply out") { send { try await typeOut(reply) } }
            } header: {
                Text("Conversation")
            } footer: {
                Text("Each reply replaces the one before; Open starts a new turn. Type the reply out sends it a word at a time.")
            }

            Section("Card") {
                Picker("Card", selection: $card) {
                    ForEach(CardKind.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                cardFields
                Button("Show card") { send { try await screen.show(currentCard) } }
            }

            CallErrorRow(status: call)
        }
        .disabled(call.isRunning)
        .navigationTitle("AI screen")
    }

    @ViewBuilder private var cardFields: some View {
        switch card {
        case .weather:
            TextField("Date", text: $weather.date)
            TextField("Temperature", text: $weather.temperature)
            TextField("Summary", text: $weather.summary)
            Picker("Sky", selection: $weather.icon) {
                ForEach(GlassAIScreen.WeatherIcon.allCases, id: \.self) { Text(String(describing: $0).capitalized).tag($0) }
            }
        case .news:
            TextField("Date", text: $news.date)
            TextField("Headline 1", text: $news.first)
            TextField("Headline 2", text: $news.second)
            TextField("Headline 3", text: $news.third)
        case .sports:
            TextField("Date", text: $sports.date)
            TextField("Home team", text: $sports.home)
            Stepper("Home score: \(sports.homeScore)", value: $sports.homeScore, in: 0...999)
            TextField("Away team", text: $sports.away)
            Stepper("Away score: \(sports.awayScore)", value: $sports.awayScore, in: 0...999)
        case .stock:
            TextField("Date", text: $stock.date)
            TextField("Company", text: $stock.name)
            TextField("Ticker", text: $stock.ticker)
            TextField("Price", text: $stock.price)
            TextField("Change", text: $stock.change)
        }
    }

    private var currentCard: GlassAIScreen.Card {
        switch card {
        case .weather:
            .weather(date: weather.date, temperature: weather.temperature, icon: weather.icon, summary: weather.summary)
        case .news:
            .news(date: news.date, headlines: [news.first, news.second, news.third])
        case .sports:
            .sports(date: sports.date, home: sports.home, homeScore: UInt16(sports.homeScore),
                    away: sports.away, awayScore: UInt16(sports.awayScore))
        case .stock:
            .stock(date: stock.date, name: stock.name, ticker: stock.ticker, price: stock.price, change: stock.change)
        }
    }

    private func send(_ work: @escaping () async throws -> Void) {
        Task { await call.run(work) }
    }

    /// The reply so far, a word at a time, as an AI would stream it.
    private func typeOut(_ text: String) async throws {
        var shown = ""
        for word in text.split(separator: " ") {
            shown += shown.isEmpty ? String(word) : " \(word)"
            try await screen.showReply(shown)
            try await Task.sleep(for: Theme.Timing.typingStep)
        }
    }
}

private enum CardKind: String, CaseIterable {
    case weather = "Weather", news = "News", sports = "Sports", stock = "Stock"
}

private struct WeatherFields {
    var date = "Wed 3 Dec"
    var temperature = "24°C"
    var summary = "Sunny"
    var icon = GlassAIScreen.WeatherIcon.sunny
}

private struct NewsFields {
    var date = "Wed 3 Dec"
    var first = "Smart glasses go on sale"
    var second = "Rain expected this weekend"
    var third = "Local team wins the cup"
}

private struct SportsFields {
    var date = "Wed 3 Dec"
    var home = "Lions"
    var homeScore = 2
    var away = "Tigers"
    var awayScore = 1
}

private struct StockFields {
    var date = "Wed 3 Dec"
    var name = "Example Corp"
    var ticker = "EXMP"
    var price = "123.45"
    var change = "+1.2%"
}

private extension GlassAIScreen.Status {
    var label: String {
        switch self {
        case .idle: "Idle"
        case .listening: "Listening"
        case .thinking: "Thinking"
        case .done: "Done"
        @unknown default: "Working"
        }
    }
}
