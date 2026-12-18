import Foundation

@main
struct ArchiveTest {
    static func main() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let archive = Archive(root: root)
        let png = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=")!
        do {
            _ = try await archive.save(Data(), mode: .document, source: "test")
            fatalError("Données vides acceptées")
        } catch let error as CocoaError where error.code == .fileReadCorruptFile {}
        let a = try await archive.save(png, mode: .projection, source: "test")
        let b = try await archive.save(png, mode: .document, source: "test")
        precondition(a.id != b.id && a.sessionId == b.sessionId)
        let reopened = Archive(root: root)
        let items = try await reopened.list()
        precondition(items.count == 2 && items.contains { $0.id == a.id && $0.mode == .projection })
        let bytes = try await reopened.original(a)
        precondition(bytes == png && a.pixelsWide == 1 && a.pixelsHigh == 1)
        try await reopened.remove(a)
        let remaining = try await reopened.list()
        precondition(remaining.count == 1 && remaining.first?.id == b.id)
    }
}
