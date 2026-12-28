// Sources/UI/Tunnels/SSHTunnelsViewModel.swift
import Foundation
import Combine
import AppKit

class SSHTunnelsViewModel: ObservableObject {
    @Published var tunnels: [SSHTunnelItem] = []
    @Published var statuses: [String: TunnelStatus] = [:]

    let store: SSHTunnelStore
    let manager: SSHTunnelManager
    private var cancellables = Set<AnyCancellable>()

    init(store: SSHTunnelStore, manager: SSHTunnelManager = .shared) {
        self.store = store
        self.manager = manager

        manager.$statuses
            .receive(on: DispatchQueue.main)
            .assign(to: &$statuses)

        reload()
    }

    func reload() {
        do { tunnels = try store.fetchAll() }
        catch { showClippyError("Could not load SSH tunnels.") }
    }

    func save(_ item: SSHTunnelItem) throws {
        try store.save(item)
        let wasActive = manager.status(for: item.id).isActive
        if wasActive {
            manager.stop(id: item.id)
        }
        reload()
    }

    func delete(id: String) {
        do {
            try store.delete(id: id)
            manager.stop(id: id)
            reload()
        } catch {
            showClippyError("Could not delete the SSH tunnel.")
        }
    }

    func toggle(_ item: SSHTunnelItem) {
        manager.toggle(item)
    }

    func status(for id: String) -> TunnelStatus {
        statuses[id] ?? .disconnected
    }

    var activeCount: Int {
        statuses.values.filter { $0.isActive }.count
    }
}
