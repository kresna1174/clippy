// Sources/Tunnels/SSHTunnelStore.swift
import Foundation
import GRDB

class SSHTunnelStore {
    private let db: DatabaseQueue

    init(db: DatabaseQueue) throws {
        self.db = db
        try migrate()
    }

    private func migrate() throws {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v5_ssh_tunnels") { db in
            try db.create(table: "ssh_tunnels", ifNotExists: true) { t in
                t.column("id", .text).primaryKey()
                t.column("name", .text).notNull()
                t.column("host", .text).notNull()
                t.column("port", .integer).notNull().defaults(to: 22)
                t.column("username", .text).notNull().defaults(to: "")
                t.column("identityFile", .text).notNull().defaults(to: "")
                t.column("forwardType", .text).notNull().defaults(to: "local")
                t.column("localBindAddress", .text).notNull().defaults(to: "127.0.0.1")
                t.column("localPort", .integer).notNull().defaults(to: 5432)
                t.column("remoteHost", .text).notNull().defaults(to: "127.0.0.1")
                t.column("remotePort", .integer).notNull().defaults(to: 5432)
                t.column("extraOptions", .text).notNull().defaults(to: "")
                t.column("sortOrder", .integer).notNull().defaults(to: 0)
            }
        }
        try migrator.migrate(db)
    }

    func fetchAll() throws -> [SSHTunnelItem] {
        try db.read { db in
            try SSHTunnelItem.order(SSHTunnelItem.Columns.sortOrder.asc).fetchAll(db)
        }
    }

    func save(_ item: SSHTunnelItem) throws {
        try db.write { db in
            try item.save(db)
        }
    }

    func delete(id: String) throws {
        try db.write { db in
            _ = try SSHTunnelItem.deleteOne(db, key: id)
        }
    }
}
