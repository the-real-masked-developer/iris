import Foundation
import ImageIO

enum Mode: String, Codable, CaseIterable { case document = "Document", projection = "Projection" }

struct Capture: Codable, Identifiable {
    let id: UUID
    let sessionId: UUID
    let createdAt: Date
    let mode: Mode
    let source: String
    let pixelsWide: Int
    let pixelsHigh: Int
}

actor Archive {
    static let shared = Archive()
    private let session = UUID()
    private let fm = FileManager.default
    let root: URL
    init(root: URL = URL.applicationSupportDirectory.appending(path: "IRIS", directoryHint: .isDirectory)) { self.root = root }

    func list() throws -> [Capture] {
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        return try fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil,
                                          options: .skipsHiddenFiles).map {
            try JSONDecoder().decode(Capture.self, from: Data(contentsOf: $0.appending(path: "info.json")))
        }.sorted { $0.createdAt > $1.createdAt }
    }

    func save(_ data: Data, mode: Mode, source: String) throws -> Capture {
        guard let image = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetStatus(image) == .statusComplete,
              let info = CGImageSourceCopyPropertiesAtIndex(image, 0, nil) as? [String: Any],
              let w = info[kCGImagePropertyPixelWidth as String] as? Int,
              let h = info[kCGImagePropertyPixelHeight as String] as? Int else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let item = Capture(id: UUID(), sessionId: session, createdAt: Date(), mode: mode,
                           source: source, pixelsWide: w, pixelsHigh: h)
        let stage = root.appending(path: "." + item.id.uuidString)
        try fm.createDirectory(at: stage, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: stage) }
        try data.write(to: stage.appending(path: "original"), options: .completeFileProtection)
        try JSONEncoder().encode(item).write(to: stage.appending(path: "info.json"))
        try fm.moveItem(at: stage, to: root.appending(path: item.id.uuidString))
        return item
    }

    func bytes(_ id: UUID) throws -> Data {
        try Data(contentsOf: root.appending(path: id.uuidString).appending(path: "original"))
    }

    func original(_ item: Capture) throws -> Data {
        try Data(contentsOf: root.appending(path: item.id.uuidString).appending(path: "original"))
    }

    func remove(_ item: Capture) throws {
        try fm.removeItem(at: root.appending(path: item.id.uuidString))
    }
}
