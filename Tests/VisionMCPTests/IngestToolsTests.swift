import Testing
import Foundation
import GRDB
import MCP
@testable import VisionMCP

@Test("ingest_pdf rejects missing file_path")
func ingestPDFMissingFilePath() async throws {
    let storage = StorageManager()
    let tools = IngestTools(storage: storage)

    let result = try await tools.handle(
        .init(name: "ingest_pdf", arguments: [:])
    )

    #expect(try #require(result).isError == true)
}

@Test("ingest_pdf rejects non-existent file")
func ingestPDFFileNotFound() async throws {
    let storage = StorageManager()
    let tools = IngestTools(storage: storage)

    let result = try await tools.handle(
        .init(name: "ingest_pdf", arguments: ["file_path": .string("/nonexistent/file.pdf")])
    )

    #expect(try #require(result).isError == true)
}

@Test("read_db returns document data after create_db and save_db")
func readDBAfterSave() async throws {
    let storage = StorageManager()
    let tools = IngestTools(storage: storage)

    let createResult = try await tools.handle(
        .init(name: "create_db", arguments: [:])
    )
    #expect(try #require(createResult).isError == false)

    let saveResult = try await tools.handle(
        .init(name: "save_db", arguments: [
            "file_path": .string("/tmp/test.pdf"),
            "file_hash": .string("hash123"),
            "file_name": .string("test.pdf"),
            "page_count": .int(1),
            "raw_text": .string("Sample text content"),
            "chunks": .string("[{\"chunk_index\":0,\"content\":\"Chunk content\",\"token_count\":10}]"),
            "pages": .string("[{\"page_number\":1,\"reconciled_text\":\"Sample text\",\"text_source\":\"pdfKit\",\"quality_score\":0.9}]"),
        ])
    )

    let saveJSON = try #require(extractJSON(from: saveResult))
    let docId = try #require(saveJSON["document_id"] as? Int64)

    let readResult = try await tools.handle(
        .init(name: "read_db", arguments: ["document_id": .int(Int(docId))])
    )

    let readJSON = try #require(extractJSON(from: readResult))
    #expect(readJSON["file_name"] as? String == "test.pdf")
    #expect(readJSON["raw_text"] as? String == "Sample text content")
}

@Test("read_db rejects unknown document")
func readDBNotFound() async throws {
    let storage = StorageManager()
    let tools = IngestTools(storage: storage)

    let createResult = try await tools.handle(
        .init(name: "create_db", arguments: [:])
    )
    #expect(try #require(createResult).isError == false)

    let readResult = try await tools.handle(
        .init(name: "read_db", arguments: ["document_id": .int(999)])
    )

    #expect(try #require(readResult).isError == true)
}

@Test("save_db fails without create_db")
func saveDBWithoutCreate() async throws {
    let storage = StorageManager()
    let tools = IngestTools(storage: storage)

    let result = try await tools.handle(
        .init(name: "save_db", arguments: [
            "file_path": .string("/tmp/test.pdf"),
            "file_hash": .string("hash123"),
            "file_name": .string("test.pdf"),
            "page_count": .int(1),
            "raw_text": .string("text"),
        ])
    )

    #expect(try #require(result).isError == true)
}

@Test("read_db fails without create_db")
func readDBWithoutCreate() async throws {
    let storage = StorageManager()
    let tools = IngestTools(storage: storage)

    let result = try await tools.handle(
        .init(name: "read_db", arguments: ["document_id": .int(1)])
    )

    #expect(try #require(result).isError == true)
}