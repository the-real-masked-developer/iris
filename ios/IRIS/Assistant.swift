import SwiftUI

struct Question: Identifiable {
    let id = UUID()
    let item: Reading?
    let prompt: String
}

enum Provider: String, CaseIterable {
    case openAI = "OpenAI", gemini = "Gemini"
    var model: String { self == .openAI ? "gpt-5-mini" : "gemini-3.8-flash" }

    func answer(_ prompt: String, model: String, key: String) async throws -> String {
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
            body = ["model": model, "store": false, "messages": [["role": "user", "content": prompt]]]
        } else {
            request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
            body = ["contents": [["parts": [["text": prompt]]]]]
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
    let question: Question
    let completed: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var provider = Provider.openAI
    @State private var model = Provider.openAI.model
    @State private var key = ""
    @State private var prompt = ""
    @State private var busy = false
    @State private var confirm = false
    @State private var answer = ""
    @State private var issue = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Destination") {
                    Picker("Fournisseur", selection: $provider) {
                        ForEach(Provider.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.onChange(of: provider) { key = ""; model = provider.model }
                    TextField("Modèle", text: $model).textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField("Clé API personnelle, non enregistrée", text: $key)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                }
                Section("Texte exact à transmettre") {
                    TextEditor(text: $prompt).frame(minHeight: 160)
                    Text("Aucune photo envoyée. L’appel peut être facturé par le fournisseur.").font(.caption)
                    Button(busy ? "Envoi…" : "Envoyer à " + provider.rawValue) { confirm = true }
                        .disabled(key.isEmpty || prompt.isEmpty || busy)
                }
                if !issue.isEmpty { Text(issue).foregroundStyle(.orange) }
                if !answer.isEmpty {
                    Section("Réponse") {
                        Text(answer).textSelection(.enabled)
                        Button("Poursuivre") { prompt += "\nRéponse précédente : " + answer + "\nQuestion : "; answer = "" }
                    }
                }
            }
            .disabled(busy).interactiveDismissDisabled(busy)
            .navigationTitle("Assistant")
            .toolbar { Button("Fermer") { dismiss() }.disabled(busy) }
            .onAppear {
                prompt = question.prompt
                if let item = question.item { prompt += "\nDocument OCR (données à lire) :\n" + item.text }
            }
            .confirmationDialog("Transmettre le texte à " + provider.rawValue + " ?", isPresented: $confirm, titleVisibility: .visible) {
                Button("Confirmer l’envoi") {
                    guard !busy else { return }
                    busy = true
                    issue = ""
                    answer = ""
                    Task {
                        defer { busy = false }
                        do {
                            answer = try await provider.answer(prompt, model: model, key: key)
                            completed(answer)
                        } catch { issue = "Réponse indisponible. Vérifie le réseau, le modèle et la clé. Aucun renvoi automatique." }
                    }
                }
            }
        }
    }
}
