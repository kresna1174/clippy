// Sources/UI/Passwords/PasswordsPanel.swift
import SwiftUI
import AppKit

// MARK: - EditableFormWindow

final class EditableFormWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.contains(.command) {
            switch event.charactersIgnoringModifiers {
            case "x":
                if NSApp.sendAction(#selector(NSText.cut(_:)), to: nil, from: self) { return true }
            case "c":
                if NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: self) { return true }
            case "v":
                if NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: self) { return true }
            case "a":
                if NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: self) { return true }
            case "z":
                let action = event.modifierFlags.contains(.shift) ? Selector(("redo:")) : Selector(("undo:"))
                if NSApp.sendAction(action, to: nil, from: self) { return true }
            default:
                break
            }
        }
        return super.performKeyEquivalent(with: event)
    }
}

// MARK: - Window Holder Helper

final class PasswordFormWindowHolder: NSObject, NSWindowDelegate {
    static let shared = PasswordFormWindowHolder()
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

// MARK: - PasswordsPanel

struct PasswordsPanel: View {
    @ObservedObject var viewModel: PasswordsViewModel
    @Binding var searchQuery: String
    var selectedIndex: Int? = nil
    let onSelect: (PasswordItem, Bool) -> Void
    let onSelectSensitiveText: (String, Bool) -> Void
    let onSelectText: (String, Bool) -> Void

    // MARK: - Filtering

    var displayed: [PasswordItem] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return viewModel.passwords }
        return viewModel.passwords.filter { item in
            item.title.localizedCaseInsensitiveContains(q) ||
            item.username.localizedCaseInsensitiveContains(q) ||
            (item.url?.localizedCaseInsensitiveContains(q) ?? false) ||
            (item.notes?.localizedCaseInsensitiveContains(q) ?? false) ||
            item.category.rawValue.localizedCaseInsensitiveContains(q)
        }
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            if viewModel.passwords.isEmpty {
                emptyState
            } else if displayed.isEmpty {
                noMatchState
            } else {
                passwordsList
            }

            Divider().opacity(0.4)

            // ── Footer actions ──
            HStack(spacing: 12) {
                // Add Password button
                Button(action: { showAddEditWindow(item: nil) }) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus.circle.fill")
                            .foregroundColor(.accentColor)
                        Text("Add Password")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.accentColor)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }
                .buttonStyle(.plain)

                Divider()
                    .frame(height: 16)
                    .opacity(0.4)

                // Standalone Generator button
                Button(action: { showGeneratorWindow() }) {
                    HStack(spacing: 6) {
                        Image(systemName: "wand.and.stars")
                            .foregroundColor(.secondary)
                        Text("Generator")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                }
                .buttonStyle(.plain)
                .help("Open Password Generator")
            }
        }
    }

    // MARK: - List Subview

    private var passwordsList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(displayed.enumerated()), id: \.element.id) { idx, item in
                        PasswordRow(
                            item: item,
                            isSelected: selectedIndex == idx,
                            onSelect: { selectedItem, paste in
                                onSelect(selectedItem, paste)
                            },
                            onCopyUsername: onSelectText,
                            readPassword: { viewModel.password(for: item) },
                            onEdit: { editItem in
                                guard let password = viewModel.password(for: editItem) else { return }
                                var editableItem = editItem
                                editableItem.password = password
                                showAddEditWindow(item: editableItem)
                            },
                            onDelete: { deleteItem in
                                viewModel.confirmDelete(deleteItem)
                            }
                        )
                        .id(idx)
                        Divider().opacity(0.25)
                    }
                }
            }
            .onChange(of: selectedIndex) { _, idx in
                if let idx { withAnimation { proxy.scrollTo(idx, anchor: .center) } }
            }
        }
    }

    // MARK: - Empty States

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "key.fill")
                .font(.system(size: 36))
                .foregroundColor(.secondary.opacity(0.5))

            Text("No passwords yet")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.secondary)

            Text("Store logins, secure notes, and credentials.\nEncrypted securely and accessible instantly.")
                .font(.system(size: 11))
                .foregroundColor(.secondary.opacity(0.7))
                .multilineTextAlignment(.center)

            HStack(spacing: 10) {
                Button(action: { showAddEditWindow(item: nil) }) {
                    Label("Add Password", systemImage: "plus")
                        .font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button(action: { showGeneratorWindow() }) {
                    Label("Generator", systemImage: "wand.and.stars")
                        .font(.system(size: 12, weight: .medium))
                }
                .controlSize(.small)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding()
    }

    private var noMatchState: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: "magnifyingglass")
                .font(.system(size: 28))
                .foregroundColor(.secondary.opacity(0.5))

            Text("No matching passwords")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.secondary)

            Text("No credentials found for \"\(searchQuery)\"")
                .font(.system(size: 11))
                .foregroundColor(.secondary.opacity(0.6))

            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding()
    }

    // MARK: - Window Presentation Helpers

    private func showAddEditWindow(item: PasswordItem? = nil, initialPassword: String? = nil) {
        PasswordFormWindowHolder.close()

        let view = AddPasswordView(
            item: item,
            initialPassword: initialPassword,
            onSave: { updatedItem in
                do {
                    try viewModel.save(updatedItem)
                    PasswordFormWindowHolder.close()
                } catch {
                    showClippyError("Could not save the account. Your changes are still in the form.")
                }
            },
            onCancel: {
                PasswordFormWindowHolder.close()
            }
        )

        let w = EditableFormWindow(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 430),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        w.title = item == nil ? "New Password" : "Edit Password"
        w.contentView = NSHostingView(rootView: view)
        PasswordFormWindowHolder.show(window: w)
    }

    private func showGeneratorWindow() {
        PasswordFormWindowHolder.close()

        let view = PasswordGeneratorModal(
            onCopy: { generated in
                onSelectSensitiveText(generated, false)
            },
            onSaveAsItem: { generated in
                showAddEditWindow(item: nil, initialPassword: generated)
            },
            onClose: {
                PasswordFormWindowHolder.close()
            }
        )

        let w = EditableFormWindow(
            contentRect: NSRect(x: 0, y: 0, width: 340, height: 320),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        w.title = "Password Generator"
        w.contentView = NSHostingView(rootView: view)
        PasswordFormWindowHolder.show(window: w)
    }
}
