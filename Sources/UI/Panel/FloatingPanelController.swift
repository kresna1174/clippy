// Sources/UI/Panel/FloatingPanelController.swift
import AppKit
import SwiftUI

class FloatingPanelController {
    private var window: FloatingPanelWindow?
    private var viewModel: PanelViewModel?
    private let dismissMonitor = PanelDismissMonitor()
    private var previousApp: NSRunningApplication?
    private let store: ClipboardStore
    private let shortcutsViewModel: ShortcutsViewModel
    private let passwordsViewModel: PasswordsViewModel
    private let tunnelsViewModel: SSHTunnelsViewModel

    var onShowSettings: (() -> Void)?
    private(set) var isVisible = false

    init(store: ClipboardStore, shortcutsViewModel: ShortcutsViewModel, passwordsViewModel: PasswordsViewModel, tunnelsViewModel: SSHTunnelsViewModel) {
        self.store = store
        self.shortcutsViewModel = shortcutsViewModel
        self.passwordsViewModel = passwordsViewModel
        self.tunnelsViewModel = tunnelsViewModel
    }

    func toggle() {
        if isVisible, let w = window, w.isKeyWindow {
            hide()
        } else {
            show()
        }
    }

    func show() {
        if isVisible && window?.isKeyWindow == true { return }
        if isVisible { hide() }
        previousApp = NSWorkspace.shared.frontmostApplication

        let origin = resolvePopupOrigin()
        let size = FloatingPanelWindow.panelSize
        let screen = screenContaining(origin)
        let frame = clampedFrame(origin: origin, size: size, screen: screen)

        let vm = PanelViewModel(store: store)
        viewModel = vm

        let w = FloatingPanelWindow(frame: frame)
        var content = NotchPanelContent(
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
        content.isFloating = true
        w.contentView = NSHostingView(rootView: content)
        window = w

        w.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        isVisible = true

        dismissMonitor.start(
            window: w,
            frame: { [weak self] in self?.window?.frame },
            onDismiss: { [weak self] in self?.hide() }
        )
    }

    func reloadHistory() { viewModel?.reload() }

    func hide() {
        dismissMonitor.stop()
        window?.orderOut(nil)
        window = nil
        viewModel = nil
        isVisible = false
    }

    // MARK: - Private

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

    private func resolvePopupOrigin() -> CGPoint {
        if let rect = axCaretRect() {
            // AX returns Quartz coords (Y from bottom of main screen); convert to AppKit
            let screen = screenContaining(CGPoint(x: rect.midX, y: rect.midY))
            let flippedY = screen.frame.maxY - rect.maxY
            return CGPoint(x: rect.minX, y: flippedY - 8)
        }
        return NSEvent.mouseLocation
    }

    private func axCaretRect() -> CGRect? {
        guard AXIsProcessTrusted() else { return nil }
        let system = AXUIElementCreateSystemWide()
        var focused: AnyObject?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              CFGetTypeID(focused as CFTypeRef) == AXUIElementGetTypeID() else { return nil }
        let el = focused as! AXUIElement
        var rangeVal: AnyObject?
        guard AXUIElementCopyAttributeValue(el, kAXSelectedTextRangeAttribute as CFString, &rangeVal) == .success,
              CFGetTypeID(rangeVal as CFTypeRef) == AXValueGetTypeID() else { return nil }
        var range = CFRange()
        AXValueGetValue(rangeVal as! AXValue, AXValueType.cfRange, &range)
        var rangeAXVal = range
        guard let rangeAX = AXValueCreate(AXValueType.cfRange, &rangeAXVal) else { return nil }
        var boundsVal: AnyObject?
        guard AXUIElementCopyParameterizedAttributeValue(el, kAXBoundsForRangeParameterizedAttribute as CFString, rangeAX, &boundsVal) == .success,
              CFGetTypeID(boundsVal as CFTypeRef) == AXValueGetTypeID() else { return nil }
        var rect = CGRect.zero
        AXValueGetValue(boundsVal as! AXValue, AXValueType.cgRect, &rect)
        return rect
    }

    private func screenContaining(_ point: CGPoint) -> NSScreen {
        NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) } ?? NSScreen.main ?? NSScreen.screens[0]
    }

    private func clampedFrame(origin: CGPoint, size: CGSize, screen: NSScreen) -> NSRect {
        let margin: CGFloat = 8
        let sf = screen.visibleFrame
        var x = origin.x
        var y = origin.y - size.height

        // flip above caret if would go below screen
        if y < sf.minY + margin { y = origin.y + 8 }
        // clamp right
        if x + size.width > sf.maxX - margin { x = sf.maxX - margin - size.width }
        // clamp left
        if x < sf.minX + margin { x = sf.minX + margin }
        // clamp top
        if y + size.height > sf.maxY - margin { y = sf.maxY - margin - size.height }

        return NSRect(origin: CGPoint(x: x, y: y), size: size)
    }
}
