// Sources/UI/Panel/PanelCoordinator.swift
import Foundation
import Combine

class PanelCoordinator {
    private let store: ClipboardStore
    private let prefs: AppPreferences
    private let shortcutsViewModel: ShortcutsViewModel
    private let passwordsViewModel: PasswordsViewModel
    private let tunnelsViewModel: SSHTunnelsViewModel

    private var notchController: NotchPanelController?
    private var floatingController: FloatingPanelController?
    private var prefsCancellable: AnyCancellable?

    var onShowSettings: (() -> Void)? {
        didSet {
            notchController?.onShowSettings = onShowSettings
            floatingController?.onShowSettings = onShowSettings
        }
    }

    init(store: ClipboardStore, prefs: AppPreferences, shortcutsViewModel: ShortcutsViewModel, passwordsViewModel: PasswordsViewModel, tunnelsViewModel: SSHTunnelsViewModel) {
        self.store = store
        self.prefs = prefs
        self.shortcutsViewModel = shortcutsViewModel
        self.passwordsViewModel = passwordsViewModel
        self.tunnelsViewModel = tunnelsViewModel
        prefsCancellable = prefs.$panelMode.sink { [weak self] _ in
            self?.hideAll()
        }
    }

    func toggle() {
        switch prefs.panelMode {
        case .notch:
            floatingController?.hide()
            floatingController = nil
            if notchController == nil {
                let c = NotchPanelController(
                    store: store,
                    shortcutsViewModel: shortcutsViewModel,
                    passwordsViewModel: passwordsViewModel,
                    tunnelsViewModel: tunnelsViewModel
                )
                c.onShowSettings = onShowSettings
                notchController = c
            }
            notchController?.toggle()
        case .cursorFollow:
            notchController?.hide()
            notchController = nil
            if floatingController == nil {
                let c = FloatingPanelController(
                    store: store,
                    shortcutsViewModel: shortcutsViewModel,
                    passwordsViewModel: passwordsViewModel,
                    tunnelsViewModel: tunnelsViewModel
                )
                c.onShowSettings = onShowSettings
                floatingController = c
            }
            floatingController?.toggle()
        }
    }

    func reloadHistory() {
        notchController?.reloadHistory()
        floatingController?.reloadHistory()
    }

    func hide() { hideAll() }

    private func hideAll() {
        notchController?.hide()
        floatingController?.hide()
    }
}
