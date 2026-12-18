import SwiftUI

@main
struct IRISApp: App {
    var body: some Scene {
        WindowGroup { Studio().preferredColorScheme(.dark).tint(.mint) }
    }
}

struct Studio: View {
    @StateObject private var camera = Camera()
    @State private var finder = Viewfinder()
    @Environment(\.scenePhase) private var phase
    @State private var gallery = false
    @State private var mode = Mode.document
    @State private var tele = false
    @State private var busy = false
    @State private var items: [Capture] = []
    @State private var failure: String?
    @State private var notice = ""

    @StateObject private var bridge = Link()
    @State private var readings: [Reading] = []
    @State private var pendingSheet: Question?
    @State private var question: Question?
    @State private var loaded = false
    @State private var textReply = ""

    private func report(_ status: String, preview: Data? = nil) {
        let battery = UIDevice.current.batteryLevel
        bridge.publish(Packet(status: status, readings: readings, battery: battery < 0 ? -1 : Int(battery*100), preview: preview))
    }

    private func handle(_ command: [String: String]) -> String {
        guard UIApplication.shared.applicationState == .active, !gallery, !busy, question == nil, loaded else {
            return "Ouvre la caméra IRIS sur l’iPhone"
        }
        let value = command["value"] ?? ""
        let ref = command["item"] ?? ""
        switch command["action"] {
        case "sync": report(notice.isEmpty ? camera.message : notice)
        case "preview", "shoot":
            guard camera.ready else { return "Caméra indisponible" }
            let chosen = Mode(rawValue: value) ?? mode
            mode = chosen
            take(camera, chosen: chosen, preview: command["action"] == "preview")
            return "Prise demandée"
        case "read":
            guard let item = items.first(where: { $0.id.uuidString == ref }) else { return "Original indisponible" }
            rescan(item)
        case "draft":
            let reading = readings.first { $0.id.uuidString == ref }
            guard ref.isEmpty || reading != nil else { return "Texte indisponible" }
            question = Question(item: reading, prompt: value)
            return "Confirme sur l’iPhone"
        default: return "Commande inconnue"
        }
        return "Demande reçue"
    }

    private func analyze(_ bytes: Data, _ item: Capture) async throws {
        notice = "Lecture…"
        report(notice)
        var reading = try await Scanner.scan(bytes, item: item)
        reading.answer = readings.first { $0.id == item.id }?.answer ?? ""
        try await Archive.shared.store(reading)
        readings.removeAll { $0.id == item.id }
        readings.insert(reading, at: 0)
        notice = reading.warning.isEmpty ? "Lecture prête" : "À vérifier"
        report(notice)
    }

    private func rescan(_ item: Capture) {
        busy = true
        Task {
            defer { busy = false }
            do { try await analyze(Archive.shared.original(item), item) }
            catch { failure = "Lecture impossible"; report("Lecture impossible") }
        }
    }

    private func saveReply(_ answer: String, for request: Question) {
        guard var reading = request.item else {
            textReply = answer
            report(String(answer.prefix(1200)))
            return
        }
        reading.answer = answer
        Task {
            do {
                try await Archive.shared.store(reading)
                readings.removeAll { $0.id == reading.id }
                readings.insert(reading, at: 0)
                report("Réponse disponible")
            } catch { failure = "Réponse non enregistrée" }
        }
    }

    private func refresh() {
        bridge.receive = handle
        camera.configure(active: phase == .active && !gallery && question == nil, tele: tele)
    }

    private func take(_ source: PhotoSource, chosen: Mode, preview: Bool = false) {
        busy = true
        notice = ""
        report("Capture…")
        let lens = tele ? "Téléobjectif ×3" : "Grand-angle ×1"
        source.shoot(angle: finder.angle) { result in
            Task { @MainActor in
                defer { busy = false }
                do {
                    let data = try result.get()
                    if preview {
                        notice = "Aperçu ponctuel"
                        report(notice, preview: try Scanner.thumbnail(data))
                        return
                    }
                    let item = try await Archive.shared.save(data, mode: chosen, source: lens)
                    items.insert(item, at: 0)
                    do { try await analyze(data, item) }
                    catch { notice = "Original enregistré, lecture impossible"; report(notice) }
                } catch { failure = "Prise non enregistrée. " + error.localizedDescription; report("Échec de capture") }
            }
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text("IRIS").font(.headline).tracking(3)
                Picker("Mode", selection: $mode) {
                    ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented)
                Button { gallery = true } label: { Label("\(items.count)", systemImage: "photo.stack") }
                    .accessibilityLabel("Galerie, \(items.count) clichés")
            }
            Preview(view: finder, session: camera.session, ready: camera.ready)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay {
                    if !camera.ready {
                        VStack {
                            Text(camera.message)
                            Button("Réessayer") { refresh() }
                        }.padding().background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                    }
                }
            HStack {
                Picker("Objectif", selection: $tele) {
                    Text("×1").tag(false)
                    Text("×3").tag(true)
                }.pickerStyle(.segmented).frame(width: 108)
                Spacer()
                Button { take(camera, chosen: mode) } label: {
                    Image(systemName: "record.circle").font(.system(size: 60))
                }.disabled(!camera.ready || !loaded).accessibilityLabel("Photographier")
                Spacer()
                Text(busy ? "Capture…" : notice.isEmpty ? camera.message : notice)
                    .font(.caption).frame(width: 108)
            }
        }
        .padding(.horizontal).disabled(busy)
        .overlay(alignment: .top) {
            if busy { Text(notice.isEmpty ? "Capture en cours" : notice).padding(8).background(.black, in: Capsule()).foregroundStyle(.mint) }
        }
        .onChange(of: phase, initial: true) { refresh() }
        .onChange(of: tele) { notice = ""; refresh() }
        .onChange(of: gallery) { refresh() }
        .task {
            UIDevice.current.isBatteryMonitoringEnabled = true
            bridge.receive = handle
            bridge.start()
            do {
                items = try await Archive.shared.list()
                var saved = [Reading]()
                for item in items {
                    if let reading = await Archive.shared.reading(item) { saved.append(reading) }
                }
                readings = saved
                loaded = true
                report("IRIS prêt")
            }
            catch { failure = error.localizedDescription }
        }
        .sheet(isPresented: $gallery, onDismiss: { question = pendingSheet; pendingSheet = nil }) {
            NavigationStack {
                List {
                    Section {
                        Button("Assistant · texte seul") {
                            gallery = false
                            pendingSheet = Question(item: nil, prompt: "")
                        }
                        if !textReply.isEmpty { Text(textReply).textSelection(.enabled) }
                    }
                    ForEach(items) { item in
                        Section(item.createdAt.formatted(date: .abbreviated, time: .standard)) {
                            NavigationLink {
                                Reader(item: item) {
                                    items.removeAll { $0.id == item.id }
                                    readings.removeAll { $0.id == item.id }
                                    report("Galerie mise à jour")
                                }
                            } label: { Label(item.mode.rawValue + " · " + item.source, systemImage: "photo") }
                            if let reading = readings.first(where: { $0.id == item.id }) {
                                if !reading.warning.isEmpty { Text(reading.warning).foregroundStyle(.orange) }
                                DisclosureGroup("Texte reconnu") {
                                    Text(reading.text.isEmpty ? "Aucun texte reconnu" : reading.text).textSelection(.enabled)
                                }
                                if !reading.answer.isEmpty {
                                    DisclosureGroup("Réponse IA") { Text(reading.answer).textSelection(.enabled) }
                                }
                                Button("Interroger l’assistant") {
                                    gallery = false
                                    pendingSheet = Question(item: reading, prompt: "Explique ce document. Conserve la numérotation et toutes les réponses pertinentes. Signale les passages incertains.")
                                }
                            }
                            Button("Relire localement") { gallery = false; rescan(item) }
                        }
                    }
                }
                .navigationTitle("Galerie IRIS")
                .toolbar { Button("Fermer") { gallery = false } }
            }
        }
        .onChange(of: question?.id) { refresh() }
        .sheet(item: $question) { request in
            Assistant(question: request) { saveReply($0, for: request) }
        }
        .alert("IRIS", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") { failure = nil }
        } message: { Text(failure ?? "") }
    }
}

struct Reader: View {
    let item: Capture
    let removed: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var photo: UIImage?
    @State private var scale = 1.0
    @State private var confirm = false
    @State private var error = ""

    var body: some View {
        VStack {
            Text("\(item.source) · \(item.pixelsWide) × \(item.pixelsHigh)").font(.caption)
            if !error.isEmpty { Text(error) }
            GeometryReader { geo in
                if let photo {
                    ScrollView([.horizontal, .vertical]) {
                        Image(uiImage: photo).resizable().scaledToFit()
                            .frame(width: geo.size.width * scale, height: geo.size.height * scale)
                    }
                }
            }
            Slider(value: $scale, in: 1...8).accessibilityLabel("Agrandissement")
        }
        .padding().navigationTitle(item.mode.rawValue).navigationBarTitleDisplayMode(.inline)
        .task {
            do {
                let bytes = try await Archive.shared.original(item)
                photo = UIImage(data: bytes)
                if photo == nil { error = "Original illisible" }
            } catch { self.error = "Original indisponible" }
        }
        .toolbar { Button("Supprimer", role: .destructive) { confirm = true } }
        .confirmationDialog("Supprimer cet original ?", isPresented: $confirm, titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) {
                Task {
                    do {
                        try await Archive.shared.remove(item)
                        dismiss()
                        removed()
                    } catch { self.error = error.localizedDescription }
                }
            }
        }
    }
}
