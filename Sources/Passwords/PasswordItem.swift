// Sources/Passwords/PasswordItem.swift
import Foundation
import SwiftUI

// MARK: - PasswordCategory

enum PasswordCategory: String, CaseIterable, Codable {
    case login = "Login"
    case creditCard = "Card"
    case server = "Server"
    case secureNote = "Secure Note"

    var sfSymbol: String {
        switch self {
        case .login: return "key.fill"
        case .creditCard: return "creditcard.fill"
        case .server: return "server.rack"
        case .secureNote: return "note.text"
        }
    }

    var color: Color {
        switch self {
        case .login: return .blue
        case .creditCard: return .purple
        case .server: return .orange
        case .secureNote: return .green
        }
    }
}

// MARK: - PasswordItem

struct PasswordItem: Identifiable, Equatable {
    var id: String = UUID().uuidString
    var title: String
    var username: String
    var password: String // Plaintext in memory, encrypted at rest
    var url: String?
    var notes: String?
    var category: PasswordCategory = .login
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    var displayURL: String {
        guard let url = url, !url.isEmpty else { return "" }
        if let host = URL(string: url.contains("://") ? url : "https://\(url)")?.host {
            return host.replacingOccurrences(of: "www.", with: "")
        }
        return url
    }

    var initials: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "?" }
        let words = trimmed.split(separator: " ")
        if words.count >= 2 {
            let first = words[0].prefix(1)
            let second = words[1].prefix(1)
            return "\(first)\(second)".uppercased()
        }
        return String(trimmed.prefix(2)).uppercased()
    }
}
