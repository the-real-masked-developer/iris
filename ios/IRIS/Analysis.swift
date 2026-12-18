import Foundation
import UIKit
import Vision
import ImageIO

enum Scanner {
    static func image(_ data: Data, limit: Int) throws -> CGImage {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: limit
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let result = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { throw CocoaError(.fileReadCorruptFile) }
        return result
    }

    static func thumbnail(_ data: Data) throws -> Data {
        for size in [240, 150, 90] {
            let frame = try image(data, limit: size)
            if let bytes = UIImage(cgImage: frame).jpegData(compressionQuality: 0.52),
               bytes.count < 10500 { return bytes }
        }
        throw CocoaError(.fileReadCorruptFile)
    }

    static func scan(_ data: Data, item: Capture) async throws -> Reading {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["fr-FR", "en-US"]
        request.usesLanguageCorrection = false
        let frame = try image(data, limit: 3600)
        try VNImageRequestHandler(cgImage: frame, options: [:]).perform([request])
        let observations = request.results ?? []
        let lines = observations.compactMap { $0.topCandidates(1).first }
        var flags: [String] = []
        if lines.isEmpty { flags.append("Texte illisible") }
        if lines.contains(where: { $0.confidence < 0.5 }) { flags.append("Lecture incertaine") }
        if observations.contains(where: {
            let box = $0.boundingBox
            return box.minX < 0.01 || box.maxX > 0.99 || box.minY < 0.01 || box.maxY > 0.99
        }) { flags.append("Texte près du bord") }
        let small = try image(data, limit: 512)
        let w = small.width, h = small.height
        var pixels = [UInt8](repeating: 0, count: w*h)
        pixels.withUnsafeMutableBytes { raw in
            guard let c = CGContext(data: raw.baseAddress, width: w, height: h,
                                    bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(),
                                    bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            c.draw(small, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        let mean = pixels.reduce(0) { $0 + Int($1) } / pixels.count
        if mean < 30 || mean > 248 { flags.append("Exposition à vérifier") }
        var edges = 0
        for i in pixels.indices where i % w != 0 {
            if abs(Int(pixels[i]) - Int(pixels[i-1])) > 30 { edges += 1 }
        }
        if edges * 200 < pixels.count { flags.append("Peu de contours, vérifier la netteté") }
        return Reading(id: item.id, title: item.mode.rawValue + " · " + item.source,
                       date: item.createdAt, text: lines.map(\.string).joined(separator: "\n"),
                       warning: flags.joined(separator: " · "), thumbnail: try thumbnail(data))
    }
}

extension Archive {
    func reading(_ item: Capture) -> Reading? {
        let path = root.appending(path: item.id.uuidString).appending(path: "reading.json")
        guard let data = try? Data(contentsOf: path) else { return nil }
        return try? JSONDecoder().decode(Reading.self, from: data)
    }
    func store(_ reading: Reading) throws {
        let path = root.appending(path: reading.id.uuidString).appending(path: "reading.json")
        try JSONEncoder().encode(reading).write(to: path, options: [.atomic, .completeFileProtection])
    }
}
