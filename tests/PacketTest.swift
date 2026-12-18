import Foundation

@main
struct PacketTest {
    static func main() throws {
        try checkHistory()
        checkCourses()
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

extension PacketTest {
    static func checkHistory() throws {
        let a = UUID(), b = UUID()
        var draft = Draft(prompt: "Question fictive")
        draft.toggle(a); draft.toggle(b); draft.toggle(a)
        precondition(draft.attachments == [b])
        let raw = #"[{"number":"3b","question":"Test","answers":["A","C"],"explanation":"Test","state":"ok"},{"number":"4","question":"Flou","answers":["A"],"explanation":"","state":"illisible"}]"#
        let turn = Turn(id: draft.id, thread: draft.thread, date: Date(), prompt: draft.prompt,
                        attachments: draft.attachments, provider: draft.provider, answer: raw)
        var journal = Journal()
        journal.add(turn); journal.add(turn)
        precondition(journal.turns.count == 1 && journal.threads.count == 1)
        precondition(turn.cards[0].number == "3b" && turn.cards[0].answers == ["A","C"])
        precondition(turn.cards[1].answers == ["Lecture impossible"])
        precondition(Card.parse("libre")[0].answers == ["libre"])
        let restored = try JSONDecoder().decode(Journal.self, from: JSONEncoder().encode(journal))
        precondition(restored.turns.first?.cards == turn.cards)
        precondition(draft.render([], history: journal.turns).contains("Original indisponible"))
        precondition(draft.render([], history: journal.turns).contains("Réponse précédente"))
        let other = Draft(prompt: "Nouveau fil")
        precondition(!other.render([], history: journal.turns).contains("Réponse précédente"))
        var isolated = draft
        isolated.includeHistory = false
        precondition(!isolated.render([], history: journal.turns).contains("Réponse précédente"))
        let rows = Array(repeating: Reading(id: a, title: "", date: Date(), text: "", warning: "", thumbnail: Data()), count: 120)
        for limit in [20,50,100] { precondition(journal.snapshot(rows, count: limit).readings.count == limit) }
    }
}

extension PacketTest {
    static func checkCourses() {
        let photo = Reading(id: UUID(), title: "Test", date: Date(), text: "Sujet\n1. Alpha ?\nA. Choix\nB. Choix\nQ2: Bêta ?\nDose 2.5\nQuestion 3) Gamma ?", warning: "", thumbnail: Data())
        let questions = SubjectQuestion.split(photo)
        precondition(questions.count == 3 && questions[0].text.contains("B. Choix") && questions[1].text.contains("Dose 2.5"))
        let a = Reference(name: "a.pdf", pages: ["Autre chapitre","Gamma exemple"])
        let b = Reference(name: "b.txt", pages: ["SECRET-FICTIF"])
        let draft = Draft(prompt: "Gamma", attachments: [photo.id], focus: "Gamma", references: [a.id])
        let content = draft.render([photo], history: [], sources: [b,a])
        precondition(content.contains("[D1 p.2] Gamma exemple") && !content.contains("SECRET-FICTIF"))
        let limited = Reference.excerpts([a], query: "Gamma", budget: 32)
        precondition(limited.contains("Gamma") && !limited.contains("Autre chapitre"))
    }
}
