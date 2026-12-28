// Sources/UI/Passwords/PasswordRow.swift
import SwiftUI
import AppKit

struct PasswordRow: View {
    let item: PasswordItem
    var isSelected: Bool = false
    let onSelect: (PasswordItem, Bool) -> Void // (item, paste: Bool)
    let onCopyUsername: (String, Bool) -> Void
    let readPassword: () -> String?
    let onEdit: (PasswordItem) -> Void
    let onDelete: (PasswordItem) -> Void

    @State private var isHovered = false
    @State private var revealedPassword: String?
    private var isRevealed: Bool { revealedPassword != nil }
    @State private var copiedLabel: String? = nil

    var body: some View {
        HStack(spacing: 10) {
            // ── Category Icon Badge ──
            ZStack {
                RoundedRectangle(cornerRadius: 6)
                    .fill(item.category.color.opacity(0.15))
                    .frame(width: 28, height: 28)

                Image(systemName: item.category.sfSymbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(item.category.color)
            }

            // ── Info (Title, Username, Domain) ──
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)

                    if !item.displayURL.isEmpty {
                        Text(item.displayURL)
                            .font(.system(size: 9))
                            .foregroundColor(.secondary.opacity(0.8))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Color.white.opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                            .lineLimit(1)
                    }
                }

                HStack(spacing: 6) {
                    if !item.username.isEmpty {
                        Text(item.username)
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .textSelection(.enabled)
                    }

                    // Password preview / dots
                    Text(revealedPassword ?? "••••••••")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary.opacity(0.7))
                        .lineLimit(1)
                }
            }

            Spacer()

            // ── Copied notification badge ──
            if let label = copiedLabel {
                HStack(spacing: 3) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .bold))
                    Text(label)
                        .font(.system(size: 10, weight: .medium))
                }
                .foregroundColor(.green)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.green.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }

            // ── Action Buttons ──
            if isHovered || isSelected {
                HStack(spacing: 4) {
                    // Peek toggle
                    Button(action: {
                        revealedPassword = isRevealed ? nil : readPassword()
                    }) {
                        Image(systemName: isRevealed ? "eye.slash" : "eye")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .frame(width: 20, height: 20)
                    }
                    .buttonStyle(.plain)
                    .help(isRevealed ? "Hide Password" : "Show Password")

                    // Copy Username
                    if !item.username.isEmpty {
                        Button(action: {
                            onCopyUsername(item.username, false)
                            showCopied("Username")
                        }) {
                            Image(systemName: "person.crop.circle")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                                .frame(width: 20, height: 20)
                        }
                        .buttonStyle(.plain)
                        .help("Copy Username")
                    }

                    // Copy Password
                    Button(action: {
                        onSelect(item, false)
                    }) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .frame(width: 20, height: 20)
                    }
                    .buttonStyle(.plain)
                    .help("Copy Password (⌘↵)")

                    // Paste Password
                    Button(action: {
                        onSelect(item, true)
                    }) {
                        Image(systemName: "arrow.right.doc.on.clipboard")
                            .font(.system(size: 11))
                            .foregroundColor(.accentColor)
                            .frame(width: 20, height: 20)
                    }
                    .buttonStyle(.plain)
                    .help("Paste Password directly (↵)")

                    // Edit
                    Button(action: { onEdit(item) }) {
                        Image(systemName: "pencil")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .frame(width: 20, height: 20)
                    }
                    .buttonStyle(.plain)
                    .help("Edit")

                    // Delete
                    Button(action: { onDelete(item) }) {
                        Image(systemName: "trash")
                            .font(.system(size: 11))
                            .foregroundColor(.red.opacity(0.8))
                            .frame(width: 20, height: 20)
                    }
                    .buttonStyle(.plain)
                    .help("Delete")
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            isSelected
                ? Color.accentColor.opacity(0.18)
                : (isHovered ? Color.white.opacity(0.07) : Color.clear)
        )
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .onTapGesture {
            onSelect(item, true)
        }
        .contextMenu {
            Button("Paste Password") {
                onSelect(item, true)
            }
            if !item.username.isEmpty {
                Button("Paste Username") {
                    onCopyUsername(item.username, true)
                }
            }
            Divider()
            Button("Copy Password") {
                onSelect(item, false)
            }
            if !item.username.isEmpty {
                Button("Copy Username") {
                    onCopyUsername(item.username, false)
                    showCopied("Username")
                }
            }
            if let url = item.url, !url.isEmpty, let targetURL = URL(string: url.contains("://") ? url : "https://\(url)") {
                Button("Open Website") {
                    NSWorkspace.shared.open(targetURL)
                }
            }
            Divider()
            Button("Edit...") {
                onEdit(item)
            }
            Button("Delete", role: .destructive) {
                onDelete(item)
            }
        }
    }

    private func showCopied(_ label: String) {
        withAnimation(.easeIn(duration: 0.15)) {
            copiedLabel = label
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            withAnimation(.easeOut(duration: 0.2)) {
                if copiedLabel == label {
                    copiedLabel = nil
                }
            }
        }
    }
}
