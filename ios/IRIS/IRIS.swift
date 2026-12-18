import SwiftUI

@main
struct IRISApp: App {
    var body: some Scene {
        WindowGroup { Studio().preferredColorScheme(.dark).tint(.mint) }
    }
}

struct Studio: View {
    @StateObject private var camera = Camera()
    @State private var finder = Viewfinder()
    @Environment(\.scenePhase) private var phase
    @State private var gallery = false
    @State private var mode = Mode.document
    @State private var tele = false
    @State private var busy = false
    @State private var items: [Capture] = []
    @State private var failure: String?
    @State private var notice = ""

    private func refresh() {
        camera.configure(active: phase == .active && !gallery, tele: tele)
    }

    private func take(_ source: PhotoSource) {
        busy = true
        notice = ""
        let chosen = mode
        let lens = tele ? "Téléobjectif ×3" : "Grand-angle ×1"
        source.shoot(angle: finder.angle) { result in
            Task { @MainActor in
                defer { busy = false }
                do {
                    let data = try result.get()
                    let item = try await Archive.shared.save(data, mode: chosen, source: lens)
                    items.insert(item, at: 0)
                    notice = "Enregistré · \(item.pixelsWide) × \(item.pixelsHigh)"
                } catch { failure = "Prise non enregistrée. " + error.localizedDescription }
            }
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text("IRIS").font(.headline).tracking(3)
                Picker("Mode", selection: $mode) {
                    ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented)
                Button { gallery = true } label: { Label("\(items.count)", systemImage: "photo.stack") }
                    .accessibilityLabel("Galerie, \(items.count) clichés")
            }
            Preview(view: finder, session: camera.session, ready: camera.ready)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay {
                    if !camera.ready {
                        VStack {
                            Text(camera.message)
                            Button("Réessayer") { refresh() }
                        }.padding().background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                    }
                }
            HStack {
                Picker("Objectif", selection: $tele) {
                    Text("×1").tag(false)
                    Text("×3").tag(true)
                }.pickerStyle(.segmented).frame(width: 108)
                Spacer()
                Button { take(camera) } label: {
                    Image(systemName: "record.circle").font(.system(size: 60))
                }.disabled(!camera.ready).accessibilityLabel("Photographier")
                Spacer()
                Text(busy ? "Capture…" : notice.isEmpty ? camera.message : notice)
                    .font(.caption).frame(width: 108)
            }
        }
        .padding(.horizontal).disabled(busy)
        .onChange(of: phase, initial: true) { refresh() }
        .onChange(of: tele) { notice = ""; refresh() }
        .onChange(of: gallery) { refresh() }
        .task {
            do { items = try await Archive.shared.list() }
            catch { failure = error.localizedDescription }
        }
        .sheet(isPresented: $gallery) {
            NavigationStack {
                List(items) { item in
                    NavigationLink {
                        Reader(item: item) { items.removeAll { $0.id == item.id } }
                    } label: {
                        VStack(alignment: .leading) {
                            Text(item.mode.rawValue + " · " + item.source)
                            Text(item.createdAt.formatted(date: .abbreviated, time: .standard))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .overlay { if items.isEmpty { ContentUnavailableView("Aucune prise", systemImage: "camera") } }
                .navigationTitle("Galerie IRIS")
                .toolbar { Button("Fermer") { gallery = false } }
            }
        }
        .alert("IRIS", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") { failure = nil }
        } message: { Text(failure ?? "") }
    }
}

struct Reader: View {
    let item: Capture
    let removed: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var photo: UIImage?
    @State private var scale = 1.0
    @State private var confirm = false
    @State private var error = ""

    var body: some View {
        VStack {
            Text("\(item.source) · \(item.pixelsWide) × \(item.pixelsHigh)").font(.caption)
            if !error.isEmpty { Text(error) }
            GeometryReader { geo in
                if let photo {
                    ScrollView([.horizontal, .vertical]) {
                        Image(uiImage: photo).resizable().scaledToFit()
                            .frame(width: geo.size.width * scale, height: geo.size.height * scale)
                    }
                }
            }
            Slider(value: $scale, in: 1...8).accessibilityLabel("Agrandissement")
        }
        .padding().navigationTitle(item.mode.rawValue).navigationBarTitleDisplayMode(.inline)
        .task {
            do {
                let bytes = try await Archive.shared.original(item)
                photo = UIImage(data: bytes)
                if photo == nil { error = "Original illisible" }
            } catch { error = "Original indisponible" }
        }
        .toolbar { Button("Supprimer", role: .destructive) { confirm = true } }
        .confirmationDialog("Supprimer cet original ?", isPresented: $confirm, titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) {
                Task {
                    do {
                        try await Archive.shared.remove(item)
                        dismiss()
                        removed()
                    } catch { self.error = error.localizedDescription }
                }
            }
        }
    }
}
