import Foundation

struct SSHForwardReadiness {
    let type: TunnelForwardType
    private var authenticated = false
    private var listening = false
    private var remoteConfirmed = false

    init(type: TunnelForwardType) {
        self.type = type
    }

    mutating func accept(_ line: String) {
        if line.hasPrefix("Authenticated to ") { authenticated = true }
        if line.hasPrefix("debug1: Local forwarding listening on ") { listening = true }
        if line.hasPrefix("debug1: remote forward success for: ") { remoteConfirmed = true }
    }

    var isReady: Bool {
        authenticated && (type == .remote ? remoteConfirmed : listening)
    }
}

final class SSHTunnelManager: ObservableObject {
    static let shared = SSHTunnelManager()

    @Published private(set) var statuses: [String: TunnelStatus] = [:]

    private final class Session {
        let process = Process()
        var readiness: SSHForwardReadiness
        var partialLine = Data()
        var lastError: String?

        init(type: TunnelForwardType) {
            readiness = SSHForwardReadiness(type: type)
        }

        func consume(_ data: Data, atEOF: Bool = false) {
            let complete = partialLine + data
            let lines = complete.split(separator: 10, omittingEmptySubsequences: false)
            partialLine = atEOF ? Data() : Data((lines.last ?? Data()).suffix(8192))
            for bytes in atEOF ? lines[...] : lines.dropLast() {
                let line = String(decoding: bytes, as: UTF8.self)
                readiness.accept(line)
                if !line.isEmpty, !line.hasPrefix("debug") {
                    lastError = line
                }
            }
        }
    }

    // Session changes and pipe events are applied on the main queue.
    private var sessions: [String: Session] = [:]
    private let executableURL: URL

    init(executableURL: URL = URL(fileURLWithPath: "/usr/bin/ssh")) {
        self.executableURL = executableURL
    }

    func status(for id: String) -> TunnelStatus {
        statuses[id] ?? .disconnected
    }

    func toggle(_ tunnel: SSHTunnelItem) {
        if status(for: tunnel.id).isActive {
            stop(id: tunnel.id)
        } else {
            start(tunnel)
        }
    }

    func start(_ tunnel: SSHTunnelItem) {
        let id = tunnel.id
        stop(id: id)
        guard !tunnel.host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            statuses[id] = .error("Host is required")
            return
        }

        let session = Session(type: tunnel.forwardType)
        let process = session.process
        let pipe = Pipe()
        process.executableURL = executableURL
        process.arguments = ["-v", "-o", "ControlPath=none", "-o", "ForkAfterAuthentication=no"] + tunnel.buildSSHArguments()
        var environment = ProcessInfo.processInfo.environment
        environment["LC_ALL"] = "C"
        process.environment = environment
        process.standardError = pipe
        process.standardOutput = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice

        sessions[id] = session
        statuses[id] = .connecting
        let reader = pipe.fileHandleForReading
        reader.readabilityHandler = { [weak self, weak session] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil }
            DispatchQueue.main.async {
                guard let self, let session, self.sessions[id] === session else { return }
                session.consume(data, atEOF: data.isEmpty)
                if session.readiness.isReady, session.process.isRunning {
                    self.statuses[id] = .connected
                }
            }
        }

        process.terminationHandler = { [weak self, weak session] finished in
            DispatchQueue.main.async {
                guard let self, let session, self.sessions[id] === session else { return }
                self.sessions.removeValue(forKey: id)
                if finished.terminationStatus == 0, session.readiness.isReady {
                    self.statuses[id] = .disconnected
                } else {
                    self.statuses[id] = .error(session.lastError ?? "SSH exited with code \(finished.terminationStatus)")
                }
            }
        }

        do {
            try process.run()
        } catch {
            reader.readabilityHandler = nil
            sessions.removeValue(forKey: id)
            statuses[id] = .error(error.localizedDescription)
        }
    }

    func stop(id: String) {
        let process = sessions.removeValue(forKey: id)?.process
        if let process, process.isRunning { process.terminate() }
        statuses[id] = .disconnected
    }

    func stopAll() {
        for id in Array(sessions.keys) { stop(id: id) }
    }
}
