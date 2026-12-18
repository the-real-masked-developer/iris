import Foundation
import Combine
import WatchConnectivity

final class Link: NSObject, ObservableObject, WCSessionDelegate {
    @Published var online = false
    @Published var note = ""
    @Published var packet = Packet(status: "Ouvre IRIS sur l’iPhone", readings: [], battery: -1)
    var receive: (([String: String]) -> String)?
    @Published var journal = Journal(date: .distantPast)
    private var waiting: Journal?
    func sync(_ snapshot: Journal) {
        waiting = snapshot
        sendFile()
    }
    private func sendFile() {
        guard started, let snapshot = waiting, WCSession.default.activationState == .activated else { return }
        let session = WCSession.default
        #if os(iOS)
        guard session.isPaired, session.isWatchAppInstalled else { return }
        #endif
        guard session.outstandingFileTransfers.isEmpty else { return }
        do {
            let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".json")
            try JSONEncoder().encode(snapshot).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            session.transferFile(url, metadata: ["iris": true])
            waiting = nil
        } catch { note = "Historique en attente" }
    }
    func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: Error?) {
        try? FileManager.default.removeItem(at: fileTransfer.file.fileURL)
        DispatchQueue.main.async {
            if error != nil { self.note = "Actualiser l’historique" }
            self.sendFile()
        }
    }
    func session(_ session: WCSession, didReceive file: WCSessionFile) {
        #if os(watchOS)
        guard let data = try? Data(contentsOf: file.fileURL),
              let update = try? JSONDecoder().decode(Journal.self, from: data) else { return }
        DispatchQueue.main.async {
            guard update.date > self.journal.date else { return }
            self.journal = update
            do { try update.save() } catch { self.note = "Cache non enregistré" }
        }
        #endif
    }
    private var latest: Data?
    private var seen = [String]()
    private var started = false

    func start() {
        guard !started, WCSession.isSupported() else { return }
        #if os(watchOS)
        if let saved = try? Journal.load() { journal = saved }
        #endif
        started = true
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    func publish(_ value: Packet) {
        do {
            latest = try value.bounded()
            flush()
        } catch { note = "Données trop volumineuses" }
    }

    private func flush() {
        guard started, let latest, WCSession.default.activationState == .activated else { return }
        do { try WCSession.default.updateApplicationContext(["iris": latest]) }
        catch { note = "Synchronisation en attente" }
    }

    func send(_ action: String, _ value: String = "", item: String = "") {
        guard started, WCSession.default.isReachable else { note = "iPhone indisponible"; return }
        note = "Envoi…"
        WCSession.default.sendMessage(["id": UUID().uuidString, "action": action,
                                     "value": value, "item": item], replyHandler: { response in
            DispatchQueue.main.async { self.note = response["note"] as? String ?? "" }
        }, errorHandler: { _ in
            DispatchQueue.main.async { self.note = "Vérifie l’état sur l’iPhone avant de réessayer." }
        })
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any],
                 replyHandler: @escaping ([String: Any]) -> Void) {
        DispatchQueue.main.async {
            guard let command = message as? [String: String], let id = command["id"],
                  !self.seen.contains(id) else { replyHandler(["note": "Commande ignorée"]); return }
            self.seen = Array((self.seen + [id]).suffix(100))
            replyHandler(["note": self.receive?(command) ?? "Ouvre IRIS sur l’iPhone"])
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) {
        sessionReachabilityDidChange(session)
        if activationState == .activated {
            self.session(session, didReceiveApplicationContext: session.receivedApplicationContext)
            DispatchQueue.main.async { self.flush(); self.sendFile() }
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async { self.online = session.isReachable }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        guard let data = applicationContext["iris"] as? Data,
              let value = try? JSONDecoder().decode(Packet.self, from: data) else { return }
        DispatchQueue.main.async {
            if self.packet.serial <= value.serial || self.packet.status == "Ouvre IRIS sur l’iPhone" {
                self.packet = value
            }
        }
    }
    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    #endif
}
