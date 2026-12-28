// Sources/UI/Tunnels/SSHTunnelRow.swift
import SwiftUI
import AppKit

struct SSHTunnelRow: View {
    let item: SSHTunnelItem
    let status: TunnelStatus
    let onToggle: (SSHTunnelItem) -> Void
    let onEdit: (SSHTunnelItem) -> Void
    let onDelete: (SSHTunnelItem) -> Void

    @State private var isHovered = false
    @State private var copiedCommand = false

    private var statusColor: Color {
        switch status {
        case .disconnected: return .secondary.opacity(0.45)
        case .connecting:   return .orange
        case .connected:    return .green
        case .error:        return .red
        }
    }

    private var typeBadgeColor: Color {
        switch item.forwardType {
        case .local:   return .blue
        case .remote:  return .purple
        case .dynamic: return .teal
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            // ── Status Indicator ──
            ZStack {
                Circle()
                    .fill(statusColor.opacity(0.2))
                    .frame(width: 24, height: 24)
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
            }

            // ── Tunnel Info ──
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.name)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)

                    Text(item.forwardType.shortFlag)
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(typeBadgeColor)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(typeBadgeColor.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                }

                HStack(spacing: 5) {
                    Text(item.username.isEmpty ? item.host : "\(item.username)@\(item.host)")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                        .lineLimit(1)

                    Text("•")
                        .font(.system(size: 9))
                        .foregroundColor(.secondary.opacity(0.5))

                    Text(item.forwardSummary)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary.opacity(0.85))
                        .lineLimit(1)
                }

                if case .error(let msg) = status {
                    Text(msg)
                        .font(.system(size: 10))
                        .foregroundColor(.red)
                        .lineLimit(1)
                }
            }

            Spacer()

            // ── Action Buttons ──
            if isHovered {
                HStack(spacing: 6) {
                    Button(action: copyCommand) {
                        Image(systemName: copiedCommand ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 11))
                            .foregroundColor(copiedCommand ? .green : .secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Copy SSH command")

                    Button(action: { onEdit(item) }) {
                        Image(systemName: "pencil")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Edit tunnel")

                    Button(action: { onDelete(item) }) {
                        Image(systemName: "trash")
                            .font(.system(size: 11))
                            .foregroundColor(.red.opacity(0.8))
                    }
                    .buttonStyle(.plain)
                    .help("Delete tunnel")
                }
            }

            // ── Connect / Disconnect Button ──
            Button(action: { onToggle(item) }) {
                HStack(spacing: 4) {
                    Image(systemName: status.isActive ? "stop.fill" : "play.fill")
                        .font(.system(size: 9))
                    Text(status.isActive ? "Stop" : "Start")
                        .font(.system(size: 10, weight: .medium))
                }
                .foregroundColor(status.isActive ? .red : .green)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background((status.isActive ? Color.red : Color.green).opacity(0.14))
                .clipShape(RoundedRectangle(cornerRadius: 5))
            }
            .buttonStyle(.plain)
            .help(status.isActive ? "Disconnect tunnel" : "Connect tunnel")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(isHovered ? Color.white.opacity(0.06) : Color.clear)
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
    }

    private func copyCommand() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(item.commandPreview, forType: .string)
        copiedCommand = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            copiedCommand = false
        }
    }
}
