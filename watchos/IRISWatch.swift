import SwiftUI
import WatchKit

@main
struct IRISWatch: App {
    @StateObject private var link = Link()
    @AppStorage("haptic") private var haptic = true
    @AppStorage("draft") private var draft = ""
    @State private var projection = false
    @State private var attach = true
    @State private var confirm = false
    private var last: Reading? { link.packet.readings.first }

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                List {
                    NavigationLink { controls } label: { Label("Capture", systemImage: "camera") }
                    NavigationLink { result(last) } label: { Label("Résultats", systemImage: "text.viewfinder") }
                    NavigationLink { assistant } label: { Label("Assistant IA", systemImage: "bubble.left") }
                    NavigationLink {
                        List(link.packet.readings) { item in
                            NavigationLink {
                                result(link.packet.readings.first { $0.id == item.id })
                            } label: {
                                VStack(alignment: .leading) {
                                    Text(item.title)
                                    Text(item.date, style: .time).font(.caption)
                                }
                            }
                        }.navigationTitle("Historique")
                    } label: { Label("Historique", systemImage: "clock") }
                    NavigationLink {
                        List {
                            Toggle("Vibrer", isOn: $haptic)
                            Text("Analyse locale sur l’iPhone. Confirme chaque envoi IA sur le téléphone.")
                            Button("Actualiser") { link.send("sync") }
                            Text(link.note)
                        }
                    } label: { Label("Réglages", systemImage: "gear") }
                }.navigationTitle("IRIS")
            }
            .tint(.mint)
            .onAppear { link.start() }
            .onChange(of: last?.id) { if haptic && last != nil { WKInterfaceDevice.current().play(.success) } }
        }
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
                }.tint(.mint)
                Text(link.note).font(.caption)
                if let last { NavigationLink("Dernière prise") { result(last) } }
            }
        }
    }

    @ViewBuilder private func result(_ item: Reading?) -> some View {
        if let item {
            ScrollView {
                VStack(alignment: .leading) {
                    Text(item.title).bold()
                    if let image = UIImage(data: item.thumbnail) { Image(uiImage: image).resizable().scaledToFit() }
                    Text(item.warning).foregroundStyle(.orange)
                    if !item.answer.isEmpty { Text(item.answer); Divider() }
                    Text(item.text.isEmpty ? "Pas de texte reconnu" : item.text)
                    Button("Relire") { link.send("read", item: item.id.uuidString) }
                    Text(link.note).font(.caption)
                }
            }
        } else { Text("Aucun résultat disponible") }
    }

    private var assistant: some View {
        ScrollView {
            TextField("Ta question", text: $draft)
            Toggle("Dernier texte", isOn: $attach).disabled(last == nil)
            Button("Préparer sur iPhone") {
                link.send("draft", draft, item: attach ? (last?.id.uuidString ?? "") : "")
            }.disabled(draft.isEmpty || !link.online)
            Text(link.note)
            Text(link.packet.status).font(.caption)
            Button("Effacer le brouillon") { draft = "" }
        }
    }
}
