import PhotosUI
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
    @State private var pendingSheet: Draft?
    @State private var question: Draft?
    @State private var loaded = false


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
        case "sync": sync(); report(notice.isEmpty ? camera.message : notice)
        case "preview", "shoot":
            guard camera.ready else { return "Caméra indisponible" }
            let chosen = Mode(rawValue: value) ?? mode
            mode = chosen
            take(camera, chosen: chosen, preview: command["action"] == "preview")
            return "Prise demandée"
        case "read":
            guard let item = items.first(where: { $0.id.uuidString == ref }) else { return "Original indisponible" }
            rescan(item)
        case "photos":
            importRequested = true
            gallery = true
            return "Choisis les photos sur l’iPhone"
        case "cache":
            if let count = Int(value), [20,50,100].contains(count) { cache = count; sync() }
        case "draft":
            guard let draft = try? JSONDecoder().decode(Draft.self, from: Data(value.utf8)),
                  !journal.turns.contains(where: { $0.id == draft.id }) else { return "Déjà traité ou invalide" }
            guard draft.attachments.allSatisfy({ id in readings.contains { $0.id == id } }) else { return "Original indisponible" }
            open(draft)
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
        sync()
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

    @StateObject private var courses = Courses()
    @AppStorage("courseSelection") private var courseSelection = Data()
    private var courseIDs: Binding<[UUID]> {
        Binding(get: { (try? JSONDecoder().decode([UUID].self, from: courseSelection)) ?? [] },
                set: { courseSelection = (try? JSONEncoder().encode($0)) ?? Data() })
    }

    @State private var journal = Journal()
    @State private var selection = [UUID]()
    @State private var imports = [PhotosPickerItem]()
    @State private var importRequested = false
    @AppStorage("automatic") private var automatic = false
    @AppStorage("cache") private var cache = 20
    @AppStorage("destination") private var destination = "OpenAI"
    @AppStorage("detail") private var detail = "Standard"
    @AppStorage("pendingDraft") private var draftData = Data()

    private func sync() { bridge.sync(journal.snapshot(readings, count: cache)) }
    private func open(_ request: Draft) {
        var draft = request
        let savedRefs = journal.turns.first { $0.thread == request.thread }?.references
        draft.references = request.references ?? savedRefs ?? courseIDs.wrappedValue
        if draft.prompt.hasPrefix("Réponds uniquement") { draft.focus = draft.prompt }
        if gallery { pendingSheet = draft; gallery = false }
        else { question = draft }
    }

    private func saveReply(_ turn: Turn) throws {
        var next = journal
        next.add(turn)
        try next.save()
        journal = next
        sync()
        report("Réponse disponible")
    }

    private func add(_ bytes: Data, label: String) async throws {
        let item = try await Archive.shared.save(bytes, mode: .document, source: label)
        items.insert(item, at: 0)
        try await analyze(bytes, item)
        selection.append(item.id)
    }

    private func importPhotos(_ photos: [PhotosPickerItem]) {
        guard !photos.isEmpty else { return }
        busy = true
        Task {
            defer { imports = []; busy = false }
            for photo in photos {
                do {
                    guard let data = try await photo.loadTransferable(type: Data.self) else { throw CocoaError(.fileReadCorruptFile) }
                    try await add(data, label: "Photos")
                } catch { notice = "Échec de lecture d’une photo"; failure = error.localizedDescription }
            }
        }
    }

    private var library: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink("Cours de référence · \(courseIDs.wrappedValue.count)") {
                        ReferencePicker(courses: courses, selected: courseIDs)
                    }
                    if !selection.isEmpty {
                        NavigationLink("Voir les questions de la sélection") {
                            Questions(rows: selection.compactMap { id in readings.first { $0.id == id } }) { draft in
                                openSubject(draft)
                            }
                        }
                    }
                    Button(selection.isEmpty ? "Nouveau fil" : "Interroger · \(selection.count) document(s)") {
                        open(Draft(prompt: selection.isEmpty ? "" : "Analyse les documents dans l’ordre.", attachments: selection, provider: destination, style: detail))
                    }
                    if let saved = try? JSONDecoder().decode(Draft.self, from: draftData) {
                        Button("Reprendre le brouillon") { open(saved) }
                        Button("Supprimer le brouillon", role: .destructive) { draftData = Data() }
                    }
                    PhotosPicker(selection: $imports, selectionBehavior: .ordered, matching: .images) {
                        Label("Importer de Photos", systemImage: "photo.on.rectangle")
                    }
                    Button("Nouvelle prise") { gallery = false }
                    if !selection.isEmpty { Button("Désélectionner") { selection = [] } }
                    NavigationLink("Fils et versions · \(journal.threads.count)") { threads }
                    DisclosureGroup("Réglages") {
                        Toggle("Préparer l’analyse après capture", isOn: $automatic)
                        Picker("Fournisseur", selection: $destination) { Text("OpenAI").tag("OpenAI"); Text("Gemini").tag("Gemini") }
                        Picker("Détail", selection: $detail) { ForEach(Draft.styles, id: \.self) { Text($0) } }
                        Picker("Miniatures Watch", selection: $cache) { ForEach([20,50,100], id: \.self) { Text(String($0)) } }
                        Text("Les envois externes exigent ta confirmation.").font(.caption)
                    }
                }
                if busy { ProgressView("Lecture…") }
                ForEach(items) { item in entry(item) }
            }
            .disabled(busy).interactiveDismissDisabled(busy)
            .navigationTitle("Galerie IRIS")
            .toolbar { Button("Fermer") { gallery = false }.disabled(busy) }
            .photosPicker(isPresented: $importRequested, selection: $imports, selectionBehavior: .ordered, matching: .images)
            .onChange(of: imports) { importPhotos(imports) }
            .onChange(of: cache) { sync() }
        }
    }

    private var threads: some View {
        List {
            ForEach(journal.threads) { root in
                Section(String(root.prompt.prefix(70))) {
                    ForEach(journal.turns.filter { $0.thread == root.thread }) { turn in
                        NavigationLink {
                            AnswerPages(turn: turn) { next in
                                open(Draft(thread: turn.thread, prompt: next, attachments: turn.attachments, provider: turn.provider, style: detail, references: turn.references))
                            }.padding()
                        } label: {
                            VStack(alignment: .leading) {
                                Text(turn.prompt).lineLimit(2)
                                Text(turn.provider + " · " + turn.date.formatted()).font(.caption)
                            }
                        }
                    }
                    Button("Supprimer le fil", role: .destructive) { deleting = root.thread }
                }
            }
        }.navigationTitle("Historique")
        .confirmationDialog("Effacer toutes les versions du fil ?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
            Button("Supprimer", role: .destructive) {
                guard let id = deleting else { return }
                var copy = journal
                copy.turns.removeAll { $0.thread == id }
                do { try copy.save(); journal = copy; sync() }
                catch { failure = "Suppression impossible" }
            }
        }
    }
    @State private var deleting: UUID?

    private func openSubject(_ draft: Draft) {
        var updated = draft
        updated.provider = destination
        updated.style = detail
        open(updated)
    }

    private func entry(_ item: Capture) -> some View {
        Section(item.createdAt.formatted(date: .abbreviated, time: .standard)) {
            NavigationLink {
                Reader(item: item, crop: { data in
                    busy = true
                    Task {
                        defer { busy = false }
                        do { try await add(data, label: "Recadrage") }
                        catch { failure = error.localizedDescription }
                    }
                }) {
                    items.removeAll { $0.id == item.id }
                    readings.removeAll { $0.id == item.id }
                    selection.removeAll { $0 == item.id }
                    sync()
                    report("Galerie mise à jour")
                }
            } label: { Label("Original · recadrer ou exporter", systemImage: "photo") }
            if let row = readings.first(where: { $0.id == item.id }) {
                Button {
                    if selection.contains(item.id) { selection.removeAll { $0 == item.id } }
                    else { selection.append(item.id) }
                } label: { Attachment(row: row, selected: selection.contains(item.id)) }
                if !row.warning.isEmpty { Text(row.warning).foregroundStyle(.orange) }
                NavigationLink("Questions · \(SubjectQuestion.split(row).count)") { Questions(rows: [row], ask: openSubject) }
                DisclosureGroup("Texte reconnu") { Text(row.text.isEmpty ? "Illisible" : row.text).textSelection(.enabled) }
                if let turn = journal.turns.first(where: { $0.attachments.contains(item.id) }) {
                    NavigationLink("Dernière réponse") {
                        AnswerPages(turn: turn) { next in open(Draft(thread: turn.thread, prompt: next, attachments: turn.attachments, provider: turn.provider, references: turn.references)) }
                    }
                } else if !row.answer.isEmpty { Text(row.answer) }
            }
            Button("Relire localement") { gallery = false; rescan(item) }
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
                    do {
                        try await analyze(data, item)
                        if automatic {
                            open(Draft(prompt: "Analyse ce document.", attachments: [item.id], provider: destination, style: detail))
                        }
                    }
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
                journal = try Journal.load()
                items = try await Archive.shared.list()
                var saved = [Reading]()
                for item in items {
                    if let reading = await Archive.shared.reading(item) { saved.append(reading) }
                }
                readings = saved
                loaded = true
                sync()
                report("IRIS prêt")
            }
            catch { failure = error.localizedDescription }
        }
        .sheet(isPresented: $gallery, onDismiss: { question = pendingSheet; pendingSheet = nil }) {
            library
        }
        .onChange(of: question?.id) { refresh() }
        .sheet(item: $question) { request in
            Assistant(draft: request, courses: courses, readings: readings, history: journal.turns, completed: saveReply, status: { report($0) })
        }
        .alert("IRIS", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") { failure = nil }
        } message: { Text(failure ?? "") }
    }
}

struct Reader: View {
    let item: Capture
    let crop: (Data) -> Void
    @State private var editing = false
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
        .toolbar {
            Button("Recadrer") { editing = true }.disabled(photo == nil)
            Menu {
                Button("Exporter dans Photos · IRIS") {
                    Task {
                        do {
                            try await PhotoTools.export(Archive.shared.original(item))
                            error = "Copié dans Photos"
                        } catch { self.error = error.localizedDescription }
                    }
                }
                Button("Supprimer", role: .destructive) { confirm = true }
            } label: { Image(systemName: "ellipsis.circle") }
        }
        .sheet(isPresented: $editing) {
            if let photo {
                Crop(source: photo) { bytes in crop(bytes); editing = false; dismiss() }
            }
        }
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
