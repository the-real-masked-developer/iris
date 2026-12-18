import SwiftUI

enum Provider: String, CaseIterable {
    case openAI = "OpenAI", gemini = "Gemini"
    var model: String { self == .openAI ? "gpt-5-mini" : "gemini-3.8-flash" }

    func answer(_ prompt: String, model: String, key: String, photos: [Data]) async throws -> String {
        guard model.range(of: "^[a-zA-Z0-9._-]+$", options: .regularExpression) != nil else {
            throw URLError(.badURL)
        }
        let url = self == .openAI ? "https://api.openai.com/v1/chat/completions" :
            "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent"
        var request = URLRequest(url: URL(string: url)!, timeoutInterval: 90)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any]
        if self == .openAI {
            request.setValue("Bearer " + key, forHTTPHeaderField: "Authorization")
            var content: [[String: Any]] = [["type": "text", "text": prompt]]
            for photo in photos {
                content.append(["type": "image_url", "image_url": ["url": "data:image/jpeg;base64," + photo.base64EncodedString()]])
            }
            body = ["model": model, "store": false, "messages": [["role": "user", "content": content]]]
        } else {
            request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
            var input: [[String: Any]] = [["text": prompt]]
            for photo in photos {
                input.append(["inline_data": ["mime_type": "image/jpeg", "data": photo.base64EncodedString()]])
            }
            body = ["contents": [["parts": input]]]
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let choices = json?[self == .openAI ? "choices" : "candidates"] as? [[String: Any]]
        let message = choices?.first?[self == .openAI ? "message" : "content"] as? [String: Any]
        let parts = message?["parts"] as? [[String: Any]]
        let result = message?["content"] as? String ?? parts?.compactMap { $0["text"] as? String }.joined()
        guard let result, !result.isEmpty else { throw URLError(.cannotParseResponse) }
        return result
    }
}

struct Assistant: View {
    @State var draft: Draft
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
    private var prompt: String { draft.render(readings, history: local + history) }
    private var missing: Bool { draft.attachments.contains { id in !readings.contains { $0.id == id } } }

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
                                attachments: draft.attachments, provider: draft.provider, answer: answer)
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
                    .disabled(key.isEmpty || missing || draft.prompt.isEmpty || model.isEmpty)
            }
        }.disabled(busy)
    }
}
