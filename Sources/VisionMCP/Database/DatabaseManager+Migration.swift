import GRDB

extension DatabaseManager {
    static func runMigrations(_ dbQueue: DatabaseQueue) throws {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1_document") { db in
            try db.create(table: "document") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("file_path", .text).notNull()
                t.column("file_hash", .text).notNull().unique()
                t.column("file_name", .text).notNull()
                t.column("document_date", .text)
                t.column("document_type", .text).notNull()
                t.column("tags", .text)
                t.column("language", .text).notNull().defaults(to: "en")
                t.column("page_count", .integer).notNull().defaults(to: 0)
                t.column("processing_status", .text).notNull().defaults(to: "pending")
                t.column("processing_error", .text)
                t.column("raw_text", .text)
                t.column("created_at", .text).notNull()
                t.column("updated_at", .text).notNull()
            }

            try db.create(table: "document_chunk") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("document_id", .integer).notNull()
                    .references("document", onDelete: .cascade)
                t.column("chunk_index", .integer).notNull()
                t.column("content", .text).notNull()
                t.column("page_number", .integer)
                t.column("section_heading", .text)
                t.column("token_count", .integer).notNull()
                t.column("created_at", .text).notNull()
            }

            try db.create(table: "document_summary") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("document_id", .integer).notNull()
                    .references("document", onDelete: .cascade)
                t.column("summary_type", .text).notNull()
                t.column("content", .text).notNull()
                t.column("created_at", .text).notNull()
            }

            try db.create(table: "extracted_entity") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("document_id", .integer).notNull()
                    .references("document", onDelete: .cascade)
                t.column("chunk_id", .integer)
                    .references("document_chunk", onDelete: .setNull)
                t.column("entity_type", .text).notNull()
                t.column("entity_table", .text)
                t.column("entity_id", .integer)
                t.column("raw_text", .text).notNull()
                t.column("confidence", .double).notNull()
                t.column("created_at", .text).notNull()
            }
        }

        migrator.registerMigration("v1_document_page") { db in
            try db.create(table: "document_page") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("document_id", .integer).notNull()
                    .references("document", onDelete: .cascade)
                t.column("page_number", .integer).notNull()
                t.column("pdfkit_text", .text)
                t.column("ocr_text", .text)
                t.column("reconciled_text", .text).notNull()
                t.column("ingest_type", .text).notNull().defaults(to: "unknown")
                t.column("created_at", .text).notNull()
                t.uniqueKey(["document_id", "page_number"])
            }
        }

        migrator.registerMigration("v1_indexes") { db in
            try db.create(
                index: "idx_document_chunk_doc_index",
                on: "document_chunk",
                columns: ["document_id", "chunk_index"]
            )
            try db.create(
                index: "idx_extracted_entity_document",
                on: "extracted_entity",
                columns: ["document_id"]
            )
            try db.create(
                index: "idx_extracted_entity_table_id",
                on: "extracted_entity",
                columns: ["entity_table", "entity_id"]
            )
            try db.create(
                index: "idx_document_status",
                on: "document",
                columns: ["processing_status"]
            )
        }

        try migrator.migrate(dbQueue)
    }
}
