import SwiftUI

struct AnswerPages: View {
    let turn: Turn
    let ask: (String) -> Void
    @State private var page = 0
    @State private var indexShown = false
    @State private var expanded = false
    private var key: String { "page." + turn.id.uuidString }
    var body: some View {
        let cards = turn.cards
        VStack(spacing: 2) {
            Button("Sommaire · \(page + 1)/\(cards.count)") { indexShown = true }
                .font(.caption).buttonStyle(.plain).foregroundStyle(.mint)
            TabView(selection: $page) {
                ForEach(cards.indices, id: \.self) { i in
                    let card = cards[i]
                    ScrollView {
                        VStack(alignment: .leading, spacing: 9) {
                            Text("N° " + card.number + "  " + card.question).font(.headline)
                            if card.state != "ok" { Text(card.state).foregroundStyle(.orange) }
                            Text(card.answers.joined(separator: " · ")).font(.title3.bold()).foregroundStyle(.mint)
                            if !card.explanation.isEmpty {
                                Button(expanded ? "Masquer" : "Explication") { expanded.toggle() }
                                if expanded { Text(card.explanation) }
                            }
                            if let sources = turn.sourceNames, !sources.isEmpty {
                                Text(sources.joined(separator: "\n")).font(.caption).foregroundStyle(.secondary)
                            }
                            Button("Relancer cette question") { ask("Réponds uniquement à la question " + card.number + " : " + card.question) }
                            Button("Relancer la série") { ask(turn.prompt) }
                            Button("Poursuivre le fil") { ask("") }
                        }.frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 28)
                    }.tag(i)
                }
            }.tabViewStyle(.page(indexDisplayMode: .never))
        }
        .onAppear { page = min(UserDefaults.standard.integer(forKey: key), cards.count-1) }
        .onChange(of: page) { expanded = false; UserDefaults.standard.set(page, forKey: key) }
        .sheet(isPresented: $indexShown) {
            List(cards.indices, id: \.self) { i in
                Button(cards[i].number + " · " + cards[i].question) { page = i; indexShown = false }
            }
        }
    }
}

struct Attachment: View {
    let row: Reading
    let selected: Bool
    var body: some View {
        HStack {
            if let image = UIImage(data: row.thumbnail) {
                Image(uiImage: image).resizable().scaledToFit().frame(width: 42, height: 42)
            }
            VStack(alignment: .leading) {
                Text(row.title).font(.caption)
                Text(row.date, style: .time).font(.caption2)
            }
            Spacer()
            Image(systemName: selected ? "minus.circle" : "plus.circle")
        }
    }
}
