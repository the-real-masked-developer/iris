import Foundation
import CoreText
import CoreGraphics

@main
struct CourseTest {
    static func main() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let plain = root.appending(path: "notes.txt")
        try "Référence de test".write(to: plain, atomically: true, encoding: .utf8)
        let note = try await CourseReader.shared.read(plain)
        precondition(note.readable == 1 && note.pages.first == "Référence de test")
        let pdf = root.appending(path: "test.pdf")
        var box = CGRect(x: 0, y: 0, width: 800, height: 600)
        let ctx = CGContext(pdf as CFURL, mediaBox: &box, nil)!
        for token in ["ALPHA", "BETA"] {
            ctx.beginPDFPage(nil)
            ctx.textPosition = CGPoint(x: 50, y: 400)
            let font = CTFontCreateWithName("Helvetica" as CFString, 16, nil)
            let line = NSAttributedString(string: token + " - Synthetic course example made for IRIS offline tests.",
                attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
            CTLineDraw(CTLineCreateWithAttributedString(line), ctx)
            ctx.endPDFPage()
        }
        ctx.closePDF()
        let doc = try await CourseReader.shared.read(pdf)
        precondition(doc.pages.count == 2 && doc.pages[0].contains("ALPHA") && doc.pages[1].contains("BETA"))
        let invalid = root.appending(path: "missing.pdf")
        try Data().write(to: invalid)
        do { _ = try await CourseReader.shared.read(invalid); fatalError("PDF invalide accepté") }
        catch { precondition(error is CocoaError) }
    }
}
