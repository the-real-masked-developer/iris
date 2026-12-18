import Foundation

enum Provider: String, CaseIterable {
    case openAI = "OpenAI", gemini = "Gemini"
    var model: String { self == .openAI ? "gpt-5-mini" : "gemini-3.8-flash" }

    func makeRequest(_ prompt: String, model: String, key: String, photos: [Data]) throws -> URLRequest {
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
        return request
    }
    func answer(_ prompt: String, model: String, key: String, photos: [Data]) async throws -> String {
        let request = try makeRequest(prompt, model: model, key: key, photos: photos)
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try decode(data)
    }
    func decode(_ data: Data) throws -> String {
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let choices = json?[self == .openAI ? "choices" : "candidates"] as? [[String: Any]]
        let message = choices?.first?[self == .openAI ? "message" : "content"] as? [String: Any]
        let parts = message?["parts"] as? [[String: Any]]
        let result = message?["content"] as? String ?? parts?.compactMap { $0["text"] as? String }.joined()
        guard let result, !result.isEmpty else { throw URLError(.cannotParseResponse) }
        return result
    }
}

