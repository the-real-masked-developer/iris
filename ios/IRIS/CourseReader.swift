import Foundation
import PDFKit
import Vision

actor CourseReader {
    static let shared = CourseReader()
    func read(_ url: URL) throws -> Reference {
        let granted = url.startAccessingSecurityScopedResource()
        defer { if granted { url.stopAccessingSecurityScopedResource() } }
        let bytes = try Data(contentsOf: url)
        var pages = [String]()
        if url.pathExtension.lowercased() == "pdf" {
            guard let doc = PDFDocument(data: bytes), !doc.isLocked else { throw CocoaError(.fileReadCorruptFile) }
            for i in 0..<doc.pageCount {
                try Task.checkCancellation()
                let page = autoreleasepool { () -> String in
                    guard let page = doc.page(at: i) else { return "" }
                    let native = page.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    if native.count >= 40 { return native }
                    let size = page.bounds(for: .mediaBox).size
                    guard size.width > 0, size.height > 0 else { return native }
                    let factor = 2300 / max(size.width, size.height)
                    let target = CGSize(width: size.width * factor, height: size.height * factor)
                    let thumb = page.thumbnail(of: target, for: .mediaBox)
                    #if os(macOS)
                    guard let cg = thumb.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return native }
                    #else
                    guard let cg = thumb.cgImage else { return native }
                    #endif
                    let request = VNRecognizeTextRequest()
                    request.recognitionLevel = .accurate
                    request.usesLanguageCorrection = false
                    request.recognitionLanguages = ["fr-FR","en-US"]
                    try? VNImageRequestHandler(cgImage: cg, options: [:]).perform([request])
                    let text = request.results?.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n") ?? ""
                    return text.count > native.count ? text : native
                }
                pages.append(page)
            }
        } else {
            guard let text = String(data: bytes, encoding: .utf8) else { throw CocoaError(.fileReadInapplicableStringEncoding) }
            pages = [text.trimmingCharacters(in: .whitespacesAndNewlines)]
        }
        let doc = Reference(name: url.lastPathComponent, pages: pages)
        guard doc.readable > 0 else { throw CocoaError(.fileReadCorruptFile) }
        return doc
    }
}

