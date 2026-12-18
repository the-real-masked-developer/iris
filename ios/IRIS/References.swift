import SwiftUI
import PDFKit
import Vision
import UniformTypeIdentifiers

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
                    guard let cg = page.thumbnail(of: target, for: .mediaBox).cgImage else { return native }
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

final class Courses: ObservableObject {
    @Published private(set) var docs = [Reference]()
    @Published var issue = ""
    @Published var busy = false
    private let path = URL.applicationSupportDirectory.appending(path: "courses.json")
    private var locked = false
    init() {
        guard FileManager.default.fileExists(atPath: path.path) else { return }
        do { docs = try JSONDecoder().decode([Reference].self, from: Data(contentsOf: path)) }
        catch { locked = true; issue = "Cours indisponibles. Relance IRIS après déverrouillage." }
    }
    func update(_ next: [Reference]) throws {
        guard !locked else { throw CocoaError(.fileWriteNoPermission) }
        try FileManager.default.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(next).write(to: path, options: [.atomic, .completeFileProtection])
        docs = next
    }
}

struct ReferencePicker: View {
    @ObservedObject var courses: Courses
    @Binding var selected: [UUID]
    @State private var importing = false
    @State private var removing: UUID?
    @State private var task: Task<Void, Never>?
    @State private var progress = ""

    var body: some View {
        List {
            Section {
                Button("Importer des PDF ou TXT") { importing = true }.disabled(courses.busy)
                if courses.busy {
                    ProgressView(progress)
                    Button("Annuler l’import") { task?.cancel() }
                }
                if !courses.issue.isEmpty { Text(courses.issue).foregroundStyle(.orange) }
                Text("Le texte extrait reste sur cet iPhone. Seuls les extraits affichés dans la demande sont transmis après confirmation. Les schémas ne sont pas inclus.").font(.caption)
            }
            ForEach(courses.docs) { doc in
                Section {
                    Button {
                        if selected.contains(doc.id) { selected.removeAll { $0 == doc.id } }
                        else { selected.append(doc.id) }
                    } label: {
                        Label(doc.name, systemImage: selected.contains(doc.id) ? "checkmark.circle.fill" : "circle")
                    }
                    NavigationLink("Lire · \(doc.readable)/\(doc.pages.count) pages avec texte") {
                        List(doc.pages.indices, id: \.self) { i in
                            Section("Page \(i+1)") { Text(doc.pages[i].isEmpty ? "Illisible" : doc.pages[i]).textSelection(.enabled) }
                        }.navigationTitle(doc.name)
                    }
                    Button("Supprimer du téléphone", role: .destructive) { removing = doc.id }
                }
            }
        }
        .navigationTitle("Cours de référence")
        .confirmationDialog("Supprimer le texte importé ?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } })) {
            Button("Supprimer", role: .destructive) {
                guard let id = removing else { return }
                do {
                    try courses.update(courses.docs.filter { $0.id != id })
                    selected.removeAll { $0 == id }
                } catch { courses.issue = error.localizedDescription }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf, .plainText], allowsMultipleSelection: true) { response in
            do {
                let urls = try response.get()
                courses.busy = true
                courses.issue = ""
                task = Task { @MainActor in
                    defer { courses.busy = false }
                    for (n,url) in urls.enumerated() {
                        progress = "Lecture \(n+1)/\(urls.count) · " + url.lastPathComponent
                        do {
                            let doc = try await CourseReader.shared.read(url)
                            try Task.checkCancellation()
                            let existing = courses.docs.first { $0.pages == doc.pages }
                            if existing == nil { try courses.update([doc] + courses.docs) }
                            let id = existing?.id ?? doc.id
                            if !selected.contains(id) { selected.append(id) }
                        } catch is CancellationError { break }
                        catch { courses.issue += url.lastPathComponent + " · " + error.localizedDescription + "\n" }
                    }
                }
            } catch { courses.issue = error.localizedDescription }
        }
    }
}
