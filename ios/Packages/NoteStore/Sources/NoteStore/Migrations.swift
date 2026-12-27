package import GRDB

package let migrator: DatabaseMigrator = {
    var migrator = DatabaseMigrator()
    migrator.registerMigration("v1") { db in
        try db.create(table: "note", options: .strict) { table in
            table.primaryKey("id", .blob)
            table.column("text", .text).notNull()
            table.column("createdAt", .text).notNull()
            table.column("modifiedAt", .text).notNull()
        }
    }
    migrator.registerMigration("v2") { db in
        try db.alter(table: "note") { table in
            table.add(column: "cursor", .integer).notNull().defaults(to: 0)
        }
        try db.create(indexOn: "note", columns: ["modifiedAt"])
    }
    migrator.registerMigration("v3") { db in
        try db.alter(table: "note") { table in
            table.add(column: "title", .text)
            table.add(column: "savedAt", .text)
            table.add(column: "trashedAt", .text)
        }
    }
    migrator.registerMigration("v4") { db in
        try db.create(virtualTable: "noteSearch", using: FTS5()) { table in
            table.synchronize(withTable: "note")
            table.tokenizer = .unicode61(diacritics: .remove)
            table.column("title")
            table.column("text")
        }
    }
    migrator.registerMigration("v5") { db in
        try db.execute(sql: "CREATE VIRTUAL TABLE noteSearchWords USING fts5vocab(noteSearch, row)")
    }
    migrator.registerMigration("v6") { db in
        try db.create(table: "drawer", options: .strict) { table in
            table.primaryKey("id", .blob)
            table.column("name", .text).notNull()
            table.column("position", .integer).notNull()
        }
        try db.alter(table: "note") { table in
            table.add(column: "drawerID", .blob).references("drawer", onDelete: .setNull)
        }
        try db.create(indexOn: "note", columns: ["drawerID", "savedAt", "trashedAt"])
    }
    migrator.registerMigration("v7") { db in
        try db.drop(indexOn: "note", columns: ["drawerID", "savedAt", "trashedAt"])
        try db.create(indexOn: "note", columns: ["drawerID", "trashedAt", "modifiedAt"])
    }
    return migrator
}()
