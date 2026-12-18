import SwiftUI
import WatchKit

@main
struct IRISWatch: App {
    @StateObject private var link = Link()
    @AppStorage("haptic") private var haptic = true
    @AppStorage("limit") private var limit = 20
    @AppStorage("provider") private var provider = "OpenAI"
    @AppStorage("detail") private var detail = "Standard"
    @AppStorage("draft-v3") private var saved = Data()
    @State private var draft = Draft()
    @State private var projection = false
    @State private var compose = false
    @State private var attachNext: UUID?
    @State private var waiting = false
    @State private var initialized = false

    private var rows: [Reading] {
        let recent: [Reading] = link.packet.serial > link.journal.date ? link.packet.readings.map { item in
            if let stored = link.journal.readings.first(where: { $0.id == item.id }), stored.text.hasPrefix(item.text) { return stored }
            return item
        } : []
        let ids = Set(recent.map(\.id))
        return Array((recent + link.journal.readings.filter { !ids.contains($0.id) }).prefix(limit))
    }

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                List {
                    NavigationLink { controls } label: { Label("Capture", systemImage: "camera") }
                    NavigationLink {
                        if let last = link.journal.turns.first { pages(last) }
                        else { reading(rows.first) }
                    } label: { Label("Résultats", systemImage: "text.viewfinder") }
                    Button { compose = true } label: { Label("Assistant IA", systemImage: "bubble.left") }
                    NavigationLink { history } label: { Label("Historique", systemImage: "clock") }
                    NavigationLink { settings } label: { Label("Réglages", systemImage: "gear") }
                    Text(link.packet.status).font(.caption)
                }.navigationTitle("IRIS")
            }
            .sheet(isPresented: $compose) { NavigationStack { assistant } }
            .tint(.mint)
            .onAppear {
                guard !initialized else { return }
                initialized = true
                draft = (try? JSONDecoder().decode(Draft.self, from: saved)) ?? Draft(provider: provider, style: detail)
                link.start()
            }
            .onChange(of: draft) { saved = (try? JSONEncoder().encode(draft)) ?? Data() }
            .onChange(of: link.journal.turns.first?.id) {
                guard let turn = link.journal.turns.first else { return }
                if turn.id == draft.id {
                    draft = Draft(thread: turn.thread, provider: provider, style: detail)
                    compose = false
                }
                if haptic { WKInterfaceDevice.current().play(.success) }
            }
            .onChange(of: link.packet.readings.first?.id) {
                if let id = link.packet.readings.first?.id, waiting, id != attachNext {
                    if !draft.attachments.contains(id) { draft.attachments.append(id) }
                    waiting = false
                }
                if haptic { WKInterfaceDevice.current().play(.click) }
            }
        }
    }

    private func pages(_ turn: Turn) -> some View {
        AnswerPages(turn: turn) { next in
            draft = Draft(thread: turn.thread, prompt: next, attachments: turn.attachments, provider: provider, style: detail, references: turn.references)
            compose = true
        }
    }

    private var settings: some View {
        List {
            Toggle("Vibrer", isOn: $haptic)
            Picker("Fournisseur", selection: $provider) {
                Text("OpenAI").tag("OpenAI")
                Text("Gemini").tag("Gemini")
            }.onChange(of: provider) { draft.provider = provider }
            Picker("Détail", selection: $detail) { ForEach(Draft.styles, id: \.self) { Text($0) } }
                .onChange(of: detail) { draft.style = detail }
            Picker("Miniatures", selection: $limit) {
                ForEach([20,50,100], id: \.self) { Text(String($0)) }
            }.onChange(of: limit) { link.send("cache", String(limit)) }
            Button("Actualiser") { link.send("cache", String(limit)) }
            Text(link.note).font(.caption)
        }
    }

    private var history: some View {
        List {
            Section("Fils") {
                ForEach(link.journal.threads) { root in
                    NavigationLink {
                        List(link.journal.turns.filter { $0.thread == root.thread }) { turn in
                            NavigationLink { pages(turn) } label: {
                                VStack(alignment: .leading) {
                                    Text(turn.prompt).lineLimit(2)
                                    Text(turn.date, style: .time).font(.caption)
                                }
                            }
                        }
                    } label: { Text(root.prompt).lineLimit(2) }
                }
            }
            Section("Prises") {
                ForEach(rows) { row in
                    NavigationLink { reading(rows.first { $0.id == row.id }) } label: {
                        VStack(alignment: .leading) {
                            Text(row.title)
                            Text(row.date, style: .time).font(.caption)
                        }
                    }
                }
            }
        }.navigationTitle("Historique")
    }

    private var controls: some View {
        ScrollView {
            VStack {
                Text(link.online ? link.packet.status : "iPhone hors ligne").font(.caption)
                if link.packet.battery >= 0 { Text("iPhone · \(link.packet.battery) %").font(.caption2) }
                if let data = link.packet.preview, let image = UIImage(data: data) {
                    Image(uiImage: image).resizable().scaledToFit()
                    Text(link.packet.serial, style: .time).font(.caption2)
                }
                Button("Aperçu ponctuel") { link.send("preview") }
                Toggle("Projection", isOn: $projection)
                Button(projection ? "Capturer · Projection" : "Capturer · Document") {
                    link.send("shoot", projection ? "Projection" : "Document")
                }
                Text(link.note).font(.caption)
                if let row = rows.first { NavigationLink("Dernière prise") { reading(row) } }
            }
        }
    }

    @ViewBuilder private func reading(_ item: Reading?) -> some View {
        if let item {
            ScrollView {
                VStack(alignment: .leading) {
                    Text(item.title).bold()
                    if let image = UIImage(data: item.thumbnail) { Image(uiImage: image).resizable().scaledToFit() }
                    Text(item.warning).foregroundStyle(.orange)
                    if let turn = link.journal.turns.first(where: { $0.attachments.contains(item.id) }) {
                        NavigationLink("Réponse") { pages(turn) }
                    }
                    NavigationLink("Questions") { Questions(rows: [item], ask: openSubject) }
                    Text(item.text.isEmpty ? "Pas de texte reconnu" : item.text)
                    Button("Analyser") {
                        draft = Draft(prompt: "Analyse ce document.", attachments: [item.id], provider: provider, style: detail)
                        compose = true
                    }
                    Button("Relire") { link.send("read", item: item.id.uuidString) }
                    Text(link.note).font(.caption)
                }
            }
        } else { Text("Aucun résultat disponible") }
    }

    private func openSubject(_ request: Draft) {
        var next = request
        next.provider = provider
        next.style = detail
        draft = next
        compose = true
    }

    private var assistant: some View {
        List {
            Button("Nouveau fil") { draft = Draft(provider: provider, style: detail); waiting = false }
            TextField("Ta question", text: $draft.prompt)
            if draft.style == "Personnalisé" { TextField("Consignes", text: $draft.custom) }
            Text(draft.provider + " · " + draft.style).font(.caption)
            ForEach(draft.attachments, id: \.self) { id in
                Button { draft.toggle(id) } label: {
                    if let row = rows.first(where: { $0.id == id }) { Attachment(row: row, selected: true) }
                    else { Text("Retirer la pièce indisponible") }
                }
            }
            NavigationLink("Joindre · \(draft.attachments.count)") {
                List {
                    Button("Nouvelle prise") {
                        attachNext = link.packet.readings.first?.id
                        waiting = true
                        link.send("shoot", projection ? "Projection" : "Document")
                    }.disabled(!link.online)
                    if waiting { Button("Annuler l’ajout") { waiting = false } }
                    Button("Photos sur iPhone") { link.send("photos") }
                    Text(link.note).font(.caption)
                    ForEach(rows) { row in
                        Button { draft.toggle(row.id) } label: { Attachment(row: row, selected: draft.attachments.contains(row.id)) }
                    }
                }
            }
            if !draft.attachments.isEmpty {
                NavigationLink("Voir les questions") {
                    Questions(rows: draft.attachments.compactMap { id in rows.first { $0.id == id } }) { request in
                        openSubject(request)
                        link.note = "Question ajoutée au brouillon"
                    }
                }
            }
            Button("Préparer sur iPhone") {
                guard let data = try? JSONEncoder().encode(draft), data.count < 45000 else { link.note = "Brouillon trop long"; return }
                link.send("draft", String(decoding: data, as: UTF8.self))
            }.disabled(draft.prompt.isEmpty || !link.online)
            Text(link.online ? link.note : "Hors ligne · brouillon conservé").font(.caption)
            Text(link.packet.status).font(.caption)
        }.navigationTitle("Assistant")
    }
}
