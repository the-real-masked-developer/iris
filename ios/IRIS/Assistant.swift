import SwiftUI

struct Assistant: View {
    @State var draft: Draft
    @ObservedObject var courses: Courses
    let readings: [Reading]
    let history: [Turn]
    let completed: (Turn) throws -> Void
    let status: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var key = ""
    @State private var model = ""
    @State private var includePhotos = false
    @State private var busy = false
    @State private var confirm = false
    @State private var result: Turn?
    @State private var issue = ""
    @State private var sent = Set<UUID>()
    @State private var local: [Turn] = []
    private var provider: Provider { Provider(rawValue: draft.provider) ?? .openAI }
    private var prompt: String { draft.render(readings, history: local + history, sources: courses.docs) }
    private var missing: Bool { draft.attachments.contains { id in !readings.contains { $0.id == id } } }
    private var missingRefs: Bool { (draft.references ?? []).contains { id in !courses.docs.contains { $0.id == id } } }
    private var refs: Binding<[UUID]> {
        Binding(get: { draft.references ?? [] }, set: { draft.references = $0 })
    }

    private func submit() {
        guard !busy, !missing, !sent.contains(draft.id) else { return }
        busy = true
        issue = ""
        sent.insert(draft.id)
        status("Analyse en cours")
        Task {
            defer { busy = false }
            do {
                var photos: [Data] = []
                if includePhotos {
                    for id in draft.attachments {
                        let bytes = try await Archive.shared.bytes(id)
                        photos.append(try PhotoTools.jpeg(bytes))
                    }
                }
                let answer = try await provider.answer(prompt, model: model, key: key, photos: photos)
                let turn = Turn(id: draft.id, thread: draft.thread, date: Date(), prompt: draft.prompt,
                                attachments: draft.attachments, provider: draft.provider, answer: answer, references: draft.references)
                result = turn
                local.insert(turn, at: 0)
                try completed(turn)
                UserDefaults.standard.removeObject(forKey: "pendingDraft")
            } catch {
                if result == nil {
                    issue = "Réponse indisponible. Vérifie le réseau, le modèle et la clé. Un nouvel envoi peut être facturé."
                    draft.id = UUID()
                } else { issue = "Réponse reçue mais non sauvegardée." }
                status(issue)
            }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let result {
                    VStack {
                        if !issue.isEmpty { Text(issue).foregroundStyle(.orange) }
                        AnswerPages(turn: result) { next in
                            draft.id = UUID()
                            draft.prompt = next
                            draft.focus = next.isEmpty ? nil : next
                            includePhotos = false
                            self.result = nil
                        }
                    }.padding()
                } else { editor }
            }
            .navigationTitle("Assistant")
            .toolbar { Button("Fermer") { dismiss() }.disabled(busy) }
            .interactiveDismissDisabled(busy)
            .onAppear { if model.isEmpty { model = provider.model } }
            .onChange(of: draft, initial: true) {
                if result == nil { UserDefaults.standard.set(try? JSONEncoder().encode(draft), forKey: "pendingDraft") }
            }
            .confirmationDialog("Transmettre à " + draft.provider + (includePhotos ? " avec les photos ?" : " en texte seul ?"), isPresented: $confirm, titleVisibility: .visible) {
                Button("Confirmer l’envoi") { submit() }
            }
        }
    }

    private var editor: some View {
        Form {
            Section("Question") {
                TextField("Ta demande", text: $draft.prompt, axis: .vertical)
                Picker("Détail", selection: $draft.style) {
                    ForEach(Draft.styles, id: \.self) { Text($0) }
                }
                if draft.style == "Personnalisé" { TextField("Consignes", text: $draft.custom, axis: .vertical) }
            }
            Section("Documents · \(draft.attachments.count)") {
                if missing {
                    Button("Retirer les originaux indisponibles") {
                        draft.attachments = draft.attachments.filter { id in readings.contains { $0.id == id } }
                    }
                }
                ForEach(draft.attachments, id: \.self) { id in
                    if let row = readings.first(where: { $0.id == id }) {
                        Button { draft.toggle(id) } label: { Attachment(row: row, selected: true) }
                        if !row.warning.isEmpty { Text(row.warning).foregroundStyle(.orange) }
                    }
                }
                DisclosureGroup("Ajouter depuis IRIS") {
                    ForEach(readings.filter { !draft.attachments.contains($0.id) }) { row in
                        Button { draft.toggle(row.id) } label: { Attachment(row: row, selected: false) }
                    }
                }
                if !draft.attachments.isEmpty { Toggle("Inclure les images redimensionnées", isOn: $includePhotos) }
            }
            Section("Cours de référence") {
                NavigationLink("Choisir les cours · \(refs.wrappedValue.count)") {
                    ReferencePicker(courses: courses, selected: refs)
                }
                ForEach(refs.wrappedValue.indices, id: \.self) { i in
                    if let doc = courses.docs.first(where: { $0.id == refs.wrappedValue[i] }) {
                        Text("D\(i+1) · " + doc.name).font(.caption)
                    }
                }
                if missingRefs { Button("Retirer les références manquantes") {
                    draft.references = refs.wrappedValue.filter { id in courses.docs.contains { $0.id == id } }
                } }
                Text("Les passages sont sélectionnés selon les mots de la question. Vérifie les extraits avant l’envoi.").font(.caption)
            }
            Section("Destination") {
                Picker("Fournisseur", selection: $draft.provider) {
                    ForEach(Provider.allCases, id: \.self) { Text($0.rawValue).tag($0.rawValue) }
                }.onChange(of: draft.provider) { key = ""; model = provider.model }
                TextField("Modèle", text: $model).textInputAutocapitalization(.never).autocorrectionDisabled()
                SecureField("Clé API personnelle, non enregistrée", text: $key)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                DisclosureGroup("Vérifier tout le texte transmis") { Text(prompt).textSelection(.enabled) }
                Text("Les 6 derniers échanges du fil et le texte des documents sélectionnés sont inclus. Appel potentiellement payant.").font(.caption)
                if !issue.isEmpty { Text(issue).foregroundStyle(.orange) }
                Button(busy ? "Envoi…" : "Envoyer à " + draft.provider) { confirm = true }
                    .disabled(key.isEmpty || missing || missingRefs || courses.busy || draft.prompt.isEmpty || model.isEmpty)
            }
        }.disabled(busy)
    }
}
