// Sources/UI/Tunnels/SSHTunnelsPanel.swift
import SwiftUI
import AppKit

// MARK: - Window Holder Helper

final class TunnelFormWindowHolder: NSObject, NSWindowDelegate {
    static let shared = TunnelFormWindowHolder()
    private var window: NSWindow?

    static var isOpen: Bool {
        shared.window != nil
    }

    static func show(window: NSWindow) {
        close()
        window.delegate = shared
        window.isReleasedWhenClosed = false
        shared.window = window
        window.center()
        window.level = .floating
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    static func close() {
        guard let w = shared.window else { return }
        shared.window = nil
        w.delegate = nil
        w.orderOut(nil)
        w.close()
    }

    func windowWillClose(_ notification: Notification) {
        window?.delegate = nil
        window = nil
    }
}

// MARK: - SSHTunnelsPanel

struct SSHTunnelsPanel: View {
    @ObservedObject var viewModel: SSHTunnelsViewModel
    @Binding var searchQuery: String

    private var displayed: [SSHTunnelItem] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return viewModel.tunnels }
        return viewModel.tunnels.filter { item in
            item.name.localizedCaseInsensitiveContains(q) ||
            item.host.localizedCaseInsensitiveContains(q) ||
            item.username.localizedCaseInsensitiveContains(q) ||
            item.forwardSummary.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            if viewModel.tunnels.isEmpty {
                emptyState
            } else if displayed.isEmpty {
                noResultsState
            } else {
                tunnelsList
            }

            Divider().opacity(0.4)

            // ── Footer: Add button ──
            Button(action: { showAddEditWindow(item: nil) }) {
                HStack(spacing: 6) {
                    Image(systemName: "plus.circle.fill")
                        .foregroundColor(.accentColor)
                    Text("Add SSH Tunnel")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.accentColor)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
        }
    }

    private var tunnelsList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(displayed) { item in
                    SSHTunnelRow(
                        item: item,
                        status: viewModel.status(for: item.id),
                        onToggle: { viewModel.toggle($0) },
                        onEdit: { showAddEditWindow(item: $0) },
                        onDelete: { viewModel.delete(id: $0.id) }
                    )
                    Divider().opacity(0.25)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "network")
                .font(.system(size: 36))
                .foregroundColor(.secondary.opacity(0.5))
            Text("No SSH tunnels yet")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.secondary)
            Text("Add an SSH tunnel configuration for local,\nremote, or SOCKS5 port forwarding.")
                .font(.system(size: 11))
                .foregroundColor(.secondary.opacity(0.7))
                .multilineTextAlignment(.center)
            Button(action: { showAddEditWindow(item: nil) }) {
                Label("Add SSH Tunnel", systemImage: "plus")
                    .font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
    }

    private var noResultsState: some View {
        VStack(spacing: 8) {
            Spacer()
            Text("No matching tunnels")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private func showAddEditWindow(item: SSHTunnelItem?) {
        TunnelFormWindowHolder.close()
        let view = AddSSHTunnelView(
            item: item,
            onSave: { updated in
                var toSave = updated
                if item == nil {
                    toSave.sortOrder = viewModel.tunnels.count
                }
                do {
                    try viewModel.save(toSave)
                    TunnelFormWindowHolder.close()
                } catch {
                    showClippyError("Could not save the tunnel. Your changes are still in the form.")
                }
            },
            onCancel: {
                TunnelFormWindowHolder.close()
            }
        )
        let w = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 470),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        w.title = item == nil ? "New SSH Tunnel" : "Edit SSH Tunnel"
        w.titlebarAppearsTransparent = true
        w.backgroundColor = .clear
        w.isOpaque = false
        w.contentView = NSHostingView(rootView: view)
        TunnelFormWindowHolder.show(window: w)
    }
}
