import AppKit

class MenuBarController: NSObject {
    private var statusItem: NSStatusItem?
    private var mouseMonitor: Any?
    private var onOpen: (() -> Void)?
    private var onSettings: (() -> Void)?
    var onAwakeIconClicked: (() -> Void)?

    func start(onOpen: @escaping () -> Void, onSettings: @escaping () -> Void) {
        self.onOpen = onOpen
        self.onSettings = onSettings
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        setAwakeIndicator(active: false)

        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { _ in
            let location = NSEvent.mouseLocation
            if NSScreen.screens.contains(where: {
                $0.safeAreaInsets.top > 0 && NSMouseInRect(location, NotchWindow.notchFrame(on: $0), false)
            }) {
                onOpen()
            }
        }
    }

    func setAwakeIndicator(active: Bool) {
        guard let statusItem else { return }
        let symbol = active ? "cup.and.saucer.fill" : "doc.on.clipboard"
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Clippy")
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.button?.toolTip = active ? "Clippy is keeping your Mac awake" : "Clippy (⌘⇧V)"

        let menu = NSMenu()
        for (title, action, key) in [
            ("Open Clippy", #selector(openClippy), ""),
            ("Settings…", #selector(openSettings), ",")
        ] {
            menu.addItem(withTitle: title, action: action, keyEquivalent: key).target = self
        }
        if active {
            menu.addItem(withTitle: "Stop Keeping Mac Awake", action: #selector(stopKeepingAwake), keyEquivalent: "").target = self
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Clippy", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q").target = NSApp
        statusItem.menu = menu
    }

    @objc private func openClippy() { DispatchQueue.main.async { self.onOpen?() } }
    @objc private func openSettings() { DispatchQueue.main.async { self.onSettings?() } }
    @objc private func stopKeepingAwake() { onAwakeIconClicked?() }
}
