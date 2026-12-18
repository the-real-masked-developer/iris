import Foundation

struct Reading: Codable, Identifiable {
    let id: UUID
    let title: String
    let date: Date
    let text: String
    let warning: String
    let thumbnail: Data
    var answer: String = ""
}

struct Packet: Codable {
    var status: String
    var readings: [Reading]
    var battery: Int
    var preview: Data?
    var serial = Date()
    func bounded() throws -> Data {
        var copy = self
        copy.readings = Array(readings.prefix(20))
        for index in copy.readings.indices {
            let item = copy.readings[index]
            var shortened = Reading(id: item.id, title: item.title, date: item.date,
                text: String(item.text.prefix(5000)), warning: item.warning,
                thumbnail: index == 0 ? item.thumbnail : Data())
            shortened.answer = String(item.answer.prefix(3000))
            copy.readings[index] = shortened
        }
        let encoder = JSONEncoder()
        var bytes = try encoder.encode(copy)
        while bytes.count > 55000 && copy.readings.count > 1 {
            copy.readings.removeLast()
            bytes = try encoder.encode(copy)
        }
        if bytes.count > 55000 {
            copy.preview = nil
            bytes = try encoder.encode(copy)
        }
        guard bytes.count <= 55000 else { throw CocoaError(.fileWriteOutOfSpace) }
        return bytes
    }
}

