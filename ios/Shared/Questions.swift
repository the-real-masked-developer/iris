import SwiftUI

struct Questions: View {
    let rows: [Reading]
    let ask: (Draft) -> Void
    var body: some View {
        List {
            Button("Analyser tout le sujet") {
                ask(Draft(prompt: "Réponds à toutes les questions dans l’ordre des photos.", attachments: rows.map(\.id)))
            }.disabled(rows.isEmpty)
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                let parts = SubjectQuestion.split(row)
                Section("Photo \(index+1) · \(parts.count) bloc(s)") {
                    if !row.warning.isEmpty { Text(row.warning).foregroundStyle(.orange) }
                    if parts.isEmpty { Text("Texte illisible. Refaire la prise ou joindre l’image.") }
                    ForEach(parts) { item in
                        NavigationLink {
                            ScrollView {
                                VStack(alignment: .leading, spacing: 12) {
                                    Text(item.text)
                                    Button("Répondre à cette question") {
                                        ask(Draft(prompt: "Traite uniquement cette question :\n" + item.text, attachments: [row.id], focus: item.text))
                                    }
                                }.padding(.horizontal)
                            }
                        } label: { Text(item.text).lineLimit(3) }
                    }
                    NavigationLink("Texte intégral") { ScrollView { Text(row.text) } }
                }
            }
        }.navigationTitle("Questions")
    }
}
