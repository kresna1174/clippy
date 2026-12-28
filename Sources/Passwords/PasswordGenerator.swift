// Sources/Passwords/PasswordGenerator.swift
import Foundation
import SwiftUI

struct PasswordStrength {
    let score: Int // 0..4
    let label: String
    let color: Color

    static func evaluate(_ text: String) -> PasswordStrength {
        guard !text.isEmpty else {
            return PasswordStrength(score: 0, label: "Empty", color: .gray)
        }

        var score = 0
        if text.count >= 8 { score += 1 }
        if text.count >= 14 { score += 1 }

        let hasUpper = text.contains(where: { $0.isUppercase })
        let hasLower = text.contains(where: { $0.isLowercase })
        let hasDigits = text.contains(where: { $0.isNumber })
        let hasSymbols = text.contains(where: { !$0.isLetter && !$0.isNumber })

        let varietyCount = [hasUpper, hasLower, hasDigits, hasSymbols].filter { $0 }.count
        if varietyCount >= 3 { score += 1 }
        if varietyCount >= 4 && text.count >= 12 { score += 1 }

        score = min(score, 4)

        switch score {
        case 0, 1:
            return PasswordStrength(score: score, label: "Weak", color: .red)
        case 2:
            return PasswordStrength(score: score, label: "Fair", color: .orange)
        case 3:
            return PasswordStrength(score: score, label: "Good", color: .blue)
        case 4:
            return PasswordStrength(score: score, label: "Strong", color: .green)
        default:
            return PasswordStrength(score: 0, label: "Weak", color: .red)
        }
    }
}

struct PasswordGenerator {
    static let uppercaseChars = "ABCDEFGHJKLMNPQRSTUVWXYZ"
    static let lowercaseChars = "abcdefghijkmnopqrstuvwxyz"
    static let numberChars = "23456789"
    static let symbolChars = "!@#$%^&*()-_=+[]{}|;:,.<>?"

    static func generate(
        length: Int = 16,
        includeUpper: Bool = true,
        includeLower: Bool = true,
        includeNumbers: Bool = true,
        includeSymbols: Bool = true
    ) -> String {
        var pool = ""
        var guaranteed: [Character] = []

        if includeUpper {
            pool += uppercaseChars
            if let c = uppercaseChars.randomElement() { guaranteed.append(c) }
        }
        if includeLower {
            pool += lowercaseChars
            if let c = lowercaseChars.randomElement() { guaranteed.append(c) }
        }
        if includeNumbers {
            pool += numberChars
            if let c = numberChars.randomElement() { guaranteed.append(c) }
        }
        if includeSymbols {
            pool += symbolChars
            if let c = symbolChars.randomElement() { guaranteed.append(c) }
        }

        if pool.isEmpty {
            pool = lowercaseChars + numberChars
        }

        let targetLength = max(length, guaranteed.count)
        var result = guaranteed

        for _ in 0..<(targetLength - guaranteed.count) {
            if let char = pool.randomElement() {
                result.append(char)
            }
        }

        return String(result.shuffled())
    }
}
