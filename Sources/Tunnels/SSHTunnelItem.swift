// Sources/Tunnels/SSHTunnelItem.swift
import Foundation
import GRDB

// MARK: - TunnelForwardType

enum TunnelForwardType: String, Codable, CaseIterable {
    case local   = "local"
    case remote  = "remote"
    case dynamic = "dynamic"

    var displayName: String {
        switch self {
        case .local:   return "Local (-L)"
        case .remote:  return "Remote (-R)"
        case .dynamic: return "SOCKS5 (-D)"
        }
    }

    var shortFlag: String {
        switch self {
        case .local:   return "-L"
        case .remote:  return "-R"
        case .dynamic: return "-D"
        }
    }
}

// MARK: - TunnelStatus

enum TunnelStatus: Equatable {
    case disconnected
    case connecting
    case connected
    case error(String)

    var isActive: Bool {
        switch self {
        case .connecting, .connected: return true
        default: return false
        }
    }

    var label: String {
        switch self {
        case .disconnected:    return "Disconnected"
        case .connecting:      return "Connecting…"
        case .connected:       return "Connected"
        case .error(let msg):  return msg
        }
    }
}

// MARK: - SSHTunnelItem

struct SSHTunnelItem: Identifiable, Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "ssh_tunnels"

    var id: String = UUID().uuidString
    var name: String
    var host: String
    var port: Int = 22
    var username: String
    var identityFile: String = ""
    var forwardType: TunnelForwardType = .local
    var localBindAddress: String = "127.0.0.1"
    var localPort: Int = 5432
    var remoteHost: String = "127.0.0.1"
    var remotePort: Int = 5432
    var extraOptions: String = ""
    var sortOrder: Int = 0

    enum Columns {
        static let id               = Column(CodingKeys.id)
        static let name             = Column(CodingKeys.name)
        static let host             = Column(CodingKeys.host)
        static let port             = Column(CodingKeys.port)
        static let username         = Column(CodingKeys.username)
        static let identityFile     = Column(CodingKeys.identityFile)
        static let forwardType      = Column(CodingKeys.forwardType)
        static let localBindAddress = Column(CodingKeys.localBindAddress)
        static let localPort        = Column(CodingKeys.localPort)
        static let remoteHost       = Column(CodingKeys.remoteHost)
        static let remotePort       = Column(CodingKeys.remotePort)
        static let extraOptions     = Column(CodingKeys.extraOptions)
        static let sortOrder        = Column(CodingKeys.sortOrder)
    }

    /// Human-readable forwarding summary for the row subtitle.
    var forwardSummary: String {
        let bind = localBindAddress.isEmpty ? "127.0.0.1" : localBindAddress
        switch forwardType {
        case .local:
            return "\(bind):\(localPort) → \(remoteHost):\(remotePort)"
        case .remote:
            return "remote:\(remotePort) → \(bind):\(localPort)"
        case .dynamic:
            return "SOCKS5 \(bind):\(localPort)"
        }
    }

    /// Builds the `ssh` CLI argument array for `Process`.
    func buildSSHArguments() -> [String] {
        var args: [String] = [
            "-N",
            "-o", "ExitOnForwardFailure=yes",
            "-o", "ServerAliveInterval=30",
            "-o", "ServerAliveCountMax=3",
            "-o", "BatchMode=yes",
        ]

        if port != 22 {
            args.append(contentsOf: ["-p", "\(port)"])
        }

        let trimmedKey = identityFile.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedKey.isEmpty {
            let expanded = (trimmedKey as NSString).expandingTildeInPath
            args.append(contentsOf: ["-i", expanded])
        }

        let bind = localBindAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        let bindPrefix = bind.isEmpty ? "127.0.0.1" : bind

        switch forwardType {
        case .local:
            args.append(contentsOf: ["-L", "\(bindPrefix):\(localPort):\(remoteHost):\(remotePort)"])
        case .remote:
            args.append(contentsOf: ["-R", "\(remotePort):\(bindPrefix):\(localPort)"])
        case .dynamic:
            args.append(contentsOf: ["-D", "\(bindPrefix):\(localPort)"])
        }

        let extra = extraOptions.trimmingCharacters(in: .whitespacesAndNewlines)
        if !extra.isEmpty {
            let extraTokens = extra.split(whereSeparator: { $0.isWhitespace }).map(String.init)
            args.append(contentsOf: extraTokens)
        }

        let trimmedUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        let target = trimmedUser.isEmpty ? trimmedHost : "\(trimmedUser)@\(trimmedHost)"
        args.append(contentsOf: ["--", target])

        return args
    }

    /// Copy-pastable CLI command preview.
    var commandPreview: String {
        let escapedArgs = buildSSHArguments().map { arg in
            arg.contains(" ") ? "\"\(arg)\"" : arg
        }
        return (["ssh"] + escapedArgs).joined(separator: " ")
    }
}
