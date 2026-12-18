import Foundation

@main
struct ProviderTest {
    static func main() throws {
        for api in Provider.allCases {
            let fake = "fixture-only"
            let plain = try api.makeRequest("Test", model: api.model, key: fake, photos: [])
            precondition(plain.url?.scheme == "https")
            precondition(plain.httpMethod == "POST")
            precondition(plain.url?.absoluteString.contains(fake) == false)
            let body = String(decoding: plain.httpBody!, as: UTF8.self)
            precondition(!body.contains(fake) && !body.contains("image_url") && !body.contains("inline_data"))
            let both = try api.makeRequest("Test", model: api.model, key: fake, photos: [Data([1]), Data([2])])
            let encoded = String(decoding: both.httpBody!, as: UTF8.self)
            precondition(encoded.contains("AQ==") && encoded.contains("Ag=="))
            let sample: String
            switch api {
            case .openAI:
                precondition(plain.value(forHTTPHeaderField: "Authorization") == "Bearer " + fake)
                sample = #"{"choices":[{"message":{"content":"OK"}}]}"#
            case .gemini:
                precondition(plain.value(forHTTPHeaderField: "x-goog-api-key") == fake)
                sample = #"{"candidates":[{"content":{"parts":[{"text":"O"},{"text":"K"}]}}]}"#
            }
            let value = try api.decode(Data(sample.utf8))
            precondition(value == "OK")
            do { _ = try api.decode(Data("{}".utf8)); fatalError("Réponse vide acceptée") }
            catch { precondition((error as? URLError)?.code == .cannotParseResponse) }
            do { _ = try api.makeRequest("", model: "../", key: fake, photos: []); fatalError("Modèle invalide accepté") }
            catch { precondition((error as? URLError)?.code == .badURL) }
        }
    }
}
