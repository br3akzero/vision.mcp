import Testing
import Foundation
import GRDB
@testable import VisionMCP

@Test("All 5 tables exist after migration")
func allTablesExist() throws {
    let manager = try makeDB()

    let expectedTables: Set<String> = [
        "document", "document_chunk", "document_page",
        "document_summary", "extracted_entity"
    ]

    let actualTables: Set<String> = try manager.dbQueue.read { db in
        let rows = try Row.fetchAll(db, sql: "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' AND name NOT LIKE 'grdb_%'")
        return Set(rows.map { $0["name"] as String })
    }

    for table in expectedTables {
        #expect(actualTables.contains(table), "Missing table: \(table)")
    }
}

@Test("Column validation for document table")
func documentColumns() throws {
    let manager = try makeDB()

    let expectedColumns: Set<String> = [
        "id", "file_path", "file_hash", "file_name", "document_date",
        "document_type", "tags", "language", "page_count", "processing_status",
        "processing_error", "raw_text", "created_at", "updated_at"
    ]

    let actualColumns: Set<String> = try manager.dbQueue.read { db in
        let rows = try Row.fetchAll(db, sql: "PRAGMA table_info(document)")
        return Set(rows.map { $0["name"] as String })
    }

    #expect(actualColumns == expectedColumns)
}

@Test("Column validation for document_chunk table")
func documentChunkColumns() throws {
    let manager = try makeDB()

    let expectedColumns: Set<String> = [
        "id", "document_id", "chunk_index", "content", "page_number",
        "section_heading", "token_count", "created_at"
    ]

    let actualColumns: Set<String> = try manager.dbQueue.read { db in
        let rows = try Row.fetchAll(db, sql: "PRAGMA table_info(document_chunk)")
        return Set(rows.map { $0["name"] as String })
    }

    #expect(actualColumns == expectedColumns)
}

@Test("Column validation for document_page table")
func documentPageColumns() throws {
    let manager = try makeDB()

    let expectedColumns: Set<String> = [
        "id", "document_id", "page_number", "pdfkit_text", "ocr_text",
        "reconciled_text", "ingest_type", "created_at"
    ]

    let actualColumns: Set<String> = try manager.dbQueue.read { db in
        let rows = try Row.fetchAll(db, sql: "PRAGMA table_info(document_page)")
        return Set(rows.map { $0["name"] as String })
    }

    #expect(actualColumns == expectedColumns)
}

@Test("file_hash UNIQUE constraint prevents duplicate documents")
func fileHashUnique() throws {
    let manager = try makeDB()

    try manager.dbQueue.write { db in
        _ = try makeDocument(fileHash: "same_hash").inserted(db)
    }

    #expect(throws: (any Error).self) {
        try manager.dbQueue.write { db in
            _ = try makeDocument(fileHash: "same_hash").inserted(db)
        }
    }
}

@Test("Foreign key enforcement rejects invalid document_id on chunk")
func foreignKeyEnforcement() throws {
    let manager = try makeDB()

    #expect(throws: (any Error).self) {
        try manager.dbQueue.write { db in
            _ = try DocumentChunk(
                id: nil,
                documentId: 999,
                chunkIndex: 0,
                content: "test",
                pageNumber: nil,
                sectionHeading: nil,
                tokenCount: 5,
                createdAt: timestamp()
            ).inserted(db)
        }
    }
}

@Test("Document insert and fetch round-trip")
func documentRoundTrip() throws {
    let manager = try makeDB()

    let inserted = try manager.dbQueue.write { db in
        try makeDocument().inserted(db)
    }

    let fetched = try manager.dbQueue.read { db in
        try Document.fetchOne(db, key: inserted.id)
    }

    let document = try #require(fetched)
    #expect(document.id == inserted.id)
    #expect(document.fileHash == "abc123")
    #expect(document.processingStatus == "processing")
}

@Test("Document with nullable fields preserves nils")
func documentNullableFields() throws {
    let manager = try makeDB()

    let doc = makeDocument()
    let inserted = try manager.dbQueue.write { db in
        try doc.inserted(db)
    }

    let fetched = try manager.dbQueue.read { db in
        try Document.fetchOne(db, key: inserted.id)
    }

    let document = try #require(fetched)
    #expect(document.documentDate == nil)
    #expect(document.tags == nil)
    #expect(document.processingError == nil)
    #expect(document.rawText == nil)
}

@Test("DocumentChunk insert and fetch by document_id")
func documentChunksByDocumentId() throws {
    let manager = try makeDB()

    let docId = try manager.dbQueue.write { db in
        try makeDocument().inserted(db).id!
    }

    try manager.dbQueue.write { db in
        for i in 0..<3 {
            _ = try DocumentChunk(
                id: nil,
                documentId: docId,
                chunkIndex: i,
                content: "Chunk \(i) content",
                pageNumber: 1,
                sectionHeading: nil,
                tokenCount: 50,
                createdAt: timestamp()
            ).inserted(db)
        }
    }

    let chunks = try manager.dbQueue.read { db in
        try DocumentChunk
            .filter(Column("document_id") == docId)
            .order(Column("chunk_index"))
            .fetchAll(db)
    }

    #expect(chunks.count == 3)
    #expect(chunks[0].chunkIndex == 0)
    #expect(chunks[1].chunkIndex == 1)
    #expect(chunks[2].chunkIndex == 2)
    #expect(chunks[0].content == "Chunk 0 content")
}

@Test("Snake_case to camelCase column mapping")
func snakeCaseToCamelCase() throws {
    let manager = try makeDB()

    let inserted = try manager.dbQueue.write { db in
        try makeDocument().inserted(db)
    }

    let row = try manager.dbQueue.read { db in
        try Row.fetchOne(db, sql: "SELECT file_hash, file_name, processing_status FROM document WHERE id = ?", arguments: [inserted.id])
    }

    let r = try #require(row)
    #expect((r["file_hash"] as String) == "abc123")
    #expect((r["file_name"] as String) == "test.pdf")
    #expect((r["processing_status"] as String) == "processing")
}
