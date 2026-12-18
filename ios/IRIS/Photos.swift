import SwiftUI
import PhotosUI
import Photos

enum PhotoTools {
    static func jpeg(_ data: Data, limit: Int = 1800) throws -> Data {
        guard let bytes = UIImage(cgImage: try Scanner.image(data, limit: limit)).jpegData(compressionQuality: 0.88)
        else { throw CocoaError(.fileReadCorruptFile) }
        return bytes
    }

    static func export(_ bytes: Data) async throws {
        let access = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        guard access == .authorized || access == .limited else { throw CocoaError(.fileWriteNoPermission) }
        let query = PHFetchOptions()
        query.predicate = NSPredicate(format: "title == %@", "IRIS")
        let album = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .albumRegular, options: query).firstObject
        try await PHPhotoLibrary.shared().performChanges {
            let change = album.flatMap { PHAssetCollectionChangeRequest(for: $0) }
                ?? PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: "IRIS")
            let asset = PHAssetCreationRequest.forAsset()
            asset.addResource(with: .photo, data: bytes, options: nil)
            if let ref = asset.placeholderForCreatedAsset { change.addAssets([ref] as NSArray) }
        }
    }
}

struct Crop: View {
    let source: UIImage
    let save: (Data) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var region = CGRect(x: 0.06, y: 0.06, width: 0.88, height: 0.88)
    @State private var error = ""

    var body: some View {
        NavigationStack {
            VStack {
                Text("Trace un rectangle sur la photo.").font(.caption)
                Image(uiImage: source).resizable().scaledToFit()
                    .overlay {
                        GeometryReader { geo in
                            let w = geo.size.width
                            let h = geo.size.height
                            ZStack {
                                Color.clear
                                Rectangle().stroke(.mint, lineWidth: 3)
                                    .frame(width: w * region.width, height: h * region.height)
                                    .position(x: w * region.midX, y: h * region.midY)
                            }.contentShape(Rectangle())
                            .gesture(DragGesture(minimumDistance: 1).onChanged { drag in
                                guard w > 0, h > 0 else { return }
                                let a = drag.startLocation, b = drag.location
                                let r = CGRect(x: a.x/w, y: a.y/h, width: (b.x-a.x)/w, height: (b.y-a.y)/h).standardized
                                let clipped = r.intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
                                if !clipped.isNull { region = clipped }
                            })
                        }
                    }
                Text(error).foregroundStyle(.orange)
                Button("Tout sélectionner") { region = CGRect(x: 0, y: 0, width: 1, height: 1) }
                Button("Enregistrer une copie et relire") {
                    let format = UIGraphicsImageRendererFormat()
                    format.scale = 1
                    let size = CGSize(width: source.size.width * region.width, height: source.size.height * region.height)
                    guard size.width > 20, size.height > 20 else { error = "Zone trop petite"; return }
                    let data = UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.96) { _ in
                        source.draw(at: CGPoint(x: -source.size.width * region.minX, y: -source.size.height * region.minY))
                    }
                    save(data)
                    dismiss()
                }.buttonStyle(.borderedProminent)
            }.padding().navigationTitle("Recadrer")
            .toolbar { Button("Annuler") { dismiss() } }
        }
    }
}
