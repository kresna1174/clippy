// Sources/UI/Passwords/PasswordsViewModel.swift
import SwiftUI

class PasswordsViewModel: ObservableObject {
    @Published var passwords: [PasswordItem] = []
    let store: PasswordStore

    init(store: PasswordStore) {
        self.store = store
        reload()
    }

    func reload() {
        do { passwords = try store.fetchAll() }
        catch { showClippyError("Could not load saved accounts.") }
    }

    func password(for item: PasswordItem) -> String? {
        do { return try store.fetchPassword(id: item.id) }
        catch {
            showClippyError("Could not read the password for “\(item.title)”.")
            return nil
        }
    }

    func save(_ item: PasswordItem) throws {
        try store.save(item)
        reload()
    }

    func confirmDelete(_ item: PasswordItem) {
        let alert = NSAlert()
        alert.messageText = "Delete “\(item.title)”?"
        alert.informativeText = "This removes the saved account and its password from Clippy."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Delete").hasDestructiveAction = true
        guard let window = NSApp.keyWindow else { return }
        alert.beginSheetModal(for: window) { response in
            guard response == .alertSecondButtonReturn else { return }
            do {
                try self.store.delete(id: item.id)
                self.reload()
            } catch {
                showClippyError("Could not delete the saved account.")
            }
        }
    }
}
