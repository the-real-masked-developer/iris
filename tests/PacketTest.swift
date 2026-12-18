import Foundation

@main
struct PacketTest {
    static func main() throws {
        let entries = (0..<30).map { i in
            Reading(id: UUID(), title: "Test", date: Date(), text: String(repeating: "abc", count: 3000),
                    warning: "", thumbnail: Data(repeating: 1, count: 9000), answer: String(repeating: "é", count: 4000))
        }
        let packet = Packet(status: "ok", readings: entries, battery: 95)
        let data = try packet.bounded()
        let copy = try JSONDecoder().decode(Packet.self, from: data)
        precondition(data.count <= 55000 && copy.readings.count <= 20)
        precondition(copy.readings.first?.id == entries.first?.id)
        precondition(copy.readings.first?.thumbnail == entries.first?.thumbnail)
        precondition(copy.readings.dropFirst().allSatisfy { $0.thumbnail.isEmpty })
        precondition(copy.readings.first?.text.count == 5000 && entries.first?.text.count == 9000)
        let empty = try Packet(status: "Vide", readings: [], battery: -1).bounded()
        let decoded = try JSONDecoder().decode(Packet.self, from: empty)
        precondition(decoded.readings.isEmpty)
    }
}
