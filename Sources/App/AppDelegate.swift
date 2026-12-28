// Sources/App/AppDelegate.swift
import AppKit
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
    private var store: ClipboardStore!
    private var monitor: ClipboardMonitor!
    private var hotkey: HotkeyManager!
    private var coordinator: PanelCoordinator!
    private var menuBar: MenuBarController!
    private var settingsWindow: NSWindow?
    private let prefs = AppPreferences.shared

    // Shortcuts
    private var shortcutStore: ShortcutStore!
    private var shortcutsViewModel: ShortcutsViewModel!
    private var shortcutHotkeyManager: ShortcutHotkeyManager!

    // Passwords
    private var passwordStore: PasswordStore!
    private var passwordsViewModel: PasswordsViewModel!

    // SSH Tunnels
    private var tunnelStore: SSHTunnelStore!
    private var tunnelsViewModel: SSHTunnelsViewModel!

    @AppStorage("sizeLimitMB") private var sizeLimitMB: Double = 500

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSRunningApplication
            .runningApplications(withBundleIdentifier: "com.clippy.app")
            .filter { $0 != NSRunningApplication.current }
            .forEach {
                $0.terminate()
                $0.forceTerminate()
            }

        NSApp.setActivationPolicy(.accessory)
        setupMainMenu()

        do {
            store = try ClipboardStore(
                maxItems: prefs.historyLimit,
                sizeLimitBytes: Int64(sizeLimitMB * 1_000_000)
            )
            shortcutStore = try ShortcutStore(db: store.db)
            passwordStore = try PasswordStore(db: store.db)
            tunnelStore = try SSHTunnelStore(db: store.db)
        } catch {
            let alert = NSAlert()
            alert.messageText = "Clippy could not open its database"
            alert.informativeText = error.localizedDescription
            alert.addButton(withTitle: "Quit")
            alert.addButton(withTitle: "Show Data Folder")
            if alert.runModal() == .alertSecondButtonReturn,
               let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
                NSWorkspace.shared.open(support.appendingPathComponent("Clippy"))
            }
            NSApp.terminate(nil)
            return
        }

        monitor = ClipboardMonitor(store: store)
        monitor.onHistoryChange = { [weak self] in
            DispatchQueue.main.async { self?.coordinator?.reloadHistory() }
        }
        monitor.start()

        // Passwords ViewModel
        passwordsViewModel = PasswordsViewModel(store: passwordStore)

        // SSH Tunnels ViewModel
        tunnelsViewModel = SSHTunnelsViewModel(store: tunnelStore)

        // Shortcuts ViewModel + hotkey manager
        shortcutsViewModel = ShortcutsViewModel(store: shortcutStore)
        shortcutHotkeyManager = ShortcutHotkeyManager()
        shortcutHotkeyManager.onTrigger = { [weak self] shortcut in
            DispatchQueue.main.async {
                self?.coordinator?.hide()
                ShortcutRunner.shared.run(shortcut)
            }
        }
        shortcutsViewModel.onReloadHotkeys = { [weak self] shortcuts in
            self?.shortcutHotkeyManager.reload(shortcuts: shortcuts)
        }
        shortcutHotkeyManager.reload(shortcuts: shortcutsViewModel.shortcuts)

        coordinator = PanelCoordinator(
            store: store,
            prefs: prefs,
            shortcutsViewModel: shortcutsViewModel,
            passwordsViewModel: passwordsViewModel,
            tunnelsViewModel: tunnelsViewModel
        )
        coordinator.onShowSettings = { [weak self] in self?.showSettings() }

        hotkey = HotkeyManager()
        hotkey.register { [weak self] in
            DispatchQueue.main.async { self?.coordinator.toggle() }
        }

        menuBar = MenuBarController()
        menuBar.start(onOpen: { [weak self] in
            DispatchQueue.main.async { self?.coordinator.toggle() }
        }, onSettings: { [weak self] in
            self?.showSettings()
        })
        menuBar.onAwakeIconClicked = { [weak self] in
            self?.prefs.preventSleep = false
        }
        PowerAssertionManager.shared.onStateChange = { [weak self] active in
            DispatchQueue.main.async { self?.menuBar.setAwakeIndicator(active: active) }
        }
        // Sync initial icon state in case preventSleep was already on at launch
        // (AppPreferences starts the assertion before menuBar exists).
        menuBar.setAwakeIndicator(active: PowerAssertionManager.shared.isActive)
    }

    func applicationWillTerminate(_ notification: Notification) {
        SSHTunnelManager.shared.stopAll()
    }

    private func showSettings() {
        coordinator?.hide()
        if settingsWindow == nil {
            let sizeLimitBinding = Binding<Double>(
                get: { self.sizeLimitMB },
                set: { self.sizeLimitMB = $0 }
            )
            let view = SettingsView(
                store: store,
                prefs: prefs,
                sizeLimitMB: sizeLimitBinding,
                onDismiss: { [weak self] in self?.settingsWindow?.close() }
            )
            let w = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 320, height: 340),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            w.isReleasedWhenClosed = false
            w.title = "Clippy Settings"
            w.contentView = NSHostingView(rootView: view)
            w.center()
            settingsWindow = w
        }
        settingsWindow?.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 2)
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // App Menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit Clippy", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // Edit Menu (Enables ⌘C, ⌘V, ⌘A, ⌘X, ⌘Z in all TextFields/TextEditors)
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")

        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redoItem = NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        redoItem.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(redoItem)
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        NSApp.mainMenu = mainMenu
    }
}
