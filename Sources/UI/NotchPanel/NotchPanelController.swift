// Sources/UI/NotchPanel/NotchPanelController.swift
import AppKit
import SwiftUI

class NotchPanelController {
    private var window: NotchWindow?
    private var currentScreen: NSScreen?
    private let store: ClipboardStore
    private let shortcutsViewModel: ShortcutsViewModel
    private let passwordsViewModel: PasswordsViewModel
    private let tunnelsViewModel: SSHTunnelsViewModel
    private var viewModel: PanelViewModel?
    private let dismissMonitor = PanelDismissMonitor()
    private var previousApp: NSRunningApplication?

    var onShowSettings: (() -> Void)?

    init(store: ClipboardStore, shortcutsViewModel: ShortcutsViewModel, passwordsViewModel: PasswordsViewModel, tunnelsViewModel: SSHTunnelsViewModel) {
        self.store = store
        self.shortcutsViewModel = shortcutsViewModel
        self.passwordsViewModel = passwordsViewModel
        self.tunnelsViewModel = tunnelsViewModel
    }

    private func screenUnderMouse() -> NSScreen {
        let loc = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(loc, $0.frame, false) }
            ?? NSScreen.main
            ?? NSScreen.screens[0]
    }

    func toggle() {
        if let w = window, w.isExpanded, w.isKeyWindow {
            hide()
        } else {
            show()
        }
    }

    func show() {
        let screen = screenUnderMouse()

        // remember the app that was active before we steal focus
        previousApp = NSWorkspace.shared.frontmostApplication

        // recreate window if active screen changed
        if window != nil && currentScreen !== screen {
            window?.orderOut(nil)
            window = nil
            viewModel = nil
        }

        if window == nil {
            currentScreen = screen
            let vm = PanelViewModel(store: store)
            viewModel = vm
            let w = NotchWindow(screen: screen)
            let content = NotchPanelContent(
                viewModel: vm,
                shortcutsViewModel: shortcutsViewModel,
                passwordsViewModel: passwordsViewModel,
                tunnelsViewModel: tunnelsViewModel,
                onSelect: { [weak self] item, isCommandClick in
                    self?.handleSelect(item: item, paste: isCommandClick)
                },
                onSelectText: { [weak self] text, isCommandClick in
                    self?.handleSelectText(text: text, paste: isCommandClick)
                },
                onSelectSensitiveText: { [weak self] text, paste in
                    self?.handleSelectText(text: text, paste: paste, sensitive: true)
                },
                onPin: { [weak self] item in
                    guard let self else { return }
                    do { try self.store.togglePin(id: item.id) }
                catch { showClippyError("Could not change the pin.") }
                    self.viewModel?.reload()
                },
                onDelete: { [weak self] item in
                    guard let self else { return }
                    do { try self.store.delete(id: item.id) }
                catch { showClippyError("Could not delete the history item.") }
                    self.viewModel?.reload()
                },
                onClearUnpinned: { [weak self] in
                    guard let self else { return }
                    do { try self.store.clearUnpinned() }
                catch { showClippyError("Could not clear unpinned history.") }
                    self.viewModel?.reload()
                },
                onClearAll: { [weak self] in
                    guard let self else { return }
                    do { try self.store.clearAll() }
                catch { showClippyError("Could not clear history.") }
                    self.viewModel?.reload()
                },
                onSettings: { [weak self] in
                    self?.onShowSettings?()
                },
                onRunShortcut: { shortcut in
                    ShortcutRunner.shared.run(shortcut)
                }
            )
            w.contentView = NSHostingView(rootView: content)
            window = w
        }

        viewModel?.reload()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        window?.animateExpand()

        dismissMonitor.start(
            window: window,
            frame: { [weak self] in self?.window?.frame },
            onDismiss: { [weak self] in self?.hide() }
        )
    }

    func reloadHistory() { viewModel?.reload() }

    func hide() {
        dismissMonitor.stop()
        window?.animateCollapse { [weak self] in
            self?.window?.orderOut(nil)
            self?.window = nil
            self?.viewModel = nil
            self?.currentScreen = nil
        }
    }

    private func handleSelect(item: ClipboardItemSummary, paste: Bool) {
        guard let count = ClipboardPasteboardWriter.write(item, store: store) else {
            showClippyError("Could not copy this history item.")
            return
        }
        hide()
        if paste {
            simulatePaste(into: previousApp, changeCount: count)
        }
    }

    private func handleSelectText(text: String, paste: Bool, sensitive: Bool = false) {
        guard let count = ClipboardPasteboardWriter.writeText(text, sensitive: sensitive) else {
            showClippyError("Could not write to the clipboard.")
            return
        }
        hide()
        if paste {
            simulatePaste(into: previousApp, changeCount: count)
        }
    }
}
