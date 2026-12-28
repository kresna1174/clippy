// Sources/Passwords/PasswordStore.swift
import Foundation
import GRDB

// MARK: - PasswordRecord (GRDB model)

struct PasswordRecord: FetchableRecord, PersistableRecord {
    static var databaseTableName: String { "passwords" }

    var id: String
    var title: String
    var username: String
    var encryptedPassword: Data
    var url: String?
    var notes: String?
    var category: String
    var createdAt: Double
    var updatedAt: Double

    enum Columns {
        static let id = Column("id")
        static let title = Column("title")
        static let username = Column("username")
        static let encryptedPassword = Column("encryptedPassword")
        static let url = Column("url")
        static let notes = Column("notes")
        static let category = Column("category")
        static let createdAt = Column("createdAt")
        static let updatedAt = Column("updatedAt")
    }

    init(
        id: String,
        title: String,
        username: String,
        encryptedPassword: Data,
        url: String? = nil,
        notes: String? = nil,
        category: String = "Login",
        createdAt: Double,
        updatedAt: Double
    ) {
        self.id = id
        self.title = title
        self.username = username
        self.encryptedPassword = encryptedPassword
        self.url = url
        self.notes = notes
        self.category = category
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    init(row: Row) throws {
        id = row[Columns.id]
        title = row[Columns.title]
        username = row[Columns.username]
        encryptedPassword = row[Columns.encryptedPassword]
        url = row[Columns.url]
        notes = row[Columns.notes]
        category = row[Columns.category]
        createdAt = row[Columns.createdAt]
        updatedAt = row[Columns.updatedAt]
    }

    func encode(to container: inout PersistenceContainer) throws {
        container[Columns.id] = id
        container[Columns.title] = title
        container[Columns.username] = username
        container[Columns.encryptedPassword] = encryptedPassword
        container[Columns.url] = url
        container[Columns.notes] = notes
        container[Columns.category] = category
        container[Columns.createdAt] = createdAt
        container[Columns.updatedAt] = updatedAt
    }
}

// MARK: - PasswordStore

class PasswordStore {
    private let db: DatabaseQueue
    private let encryption = PasswordEncryptionService.shared

    init(db: DatabaseQueue) throws {
        self.db = db
        try migrate()
    }

    private func migrate() throws {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1_passwords") { db in
            try db.create(table: "passwords", ifNotExists: true) { t in
                t.column("id", .text).primaryKey()
                t.column("title", .text).notNull()
                t.column("username", .text).notNull()
                t.column("encryptedPassword", .blob).notNull()
                t.column("url", .text)
                t.column("notes", .text)
                t.column("category", .text).notNull().defaults(to: "Login")
                t.column("createdAt", .double).notNull()
                t.column("updatedAt", .double).notNull()
            }
        }
        try migrator.migrate(db)
    }

    func fetchAll() throws -> [PasswordItem] {
        try db.read { db in
            let records = try PasswordRecord.order(PasswordRecord.Columns.updatedAt.desc).fetchAll(db)
            return records.map { rec in
                return PasswordItem(
                    id: rec.id,
                    title: rec.title,
                    username: rec.username,
                    password: "",
                    url: rec.url,
                    notes: rec.notes,
                    category: PasswordCategory(rawValue: rec.category) ?? .login,
                    createdAt: Date(timeIntervalSince1970: rec.createdAt),
                    updatedAt: Date(timeIntervalSince1970: rec.updatedAt)
                )
            }
        }
    }

    func fetchPassword(id: String) throws -> String {
        let record = try db.read { try PasswordRecord.fetchOne($0, key: id) }
        guard let record else { throw CocoaError(.fileReadNoSuchFile) }
        return try encryption.decrypt(record.encryptedPassword)
    }

    func save(_ item: PasswordItem) throws {
        let cipher = try encryption.encrypt(item.password)
        let record = PasswordRecord(
            id: item.id,
            title: item.title,
            username: item.username,
            encryptedPassword: cipher,
            url: item.url,
            notes: item.notes,
            category: item.category.rawValue,
            createdAt: item.createdAt.timeIntervalSince1970,
            updatedAt: Date().timeIntervalSince1970
        )
        try db.write { db in
            try record.save(db)
        }
    }

    func delete(id: String) throws {
        try db.write { db in
            _ = try PasswordRecord.deleteOne(db, key: id)
        }
    }
}
