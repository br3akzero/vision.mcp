import Testing
import Foundation
import GRDB
@testable import VisionMCP

private struct MockExtractor: DocumentExtractor {
    let pages: [ExtractedPage]

    func extract(from url: URL) async throws -> [ExtractedPage] {
        pages
    }
}

@Test("ingest_document rejects missing file_path")
func ingestDocumentMissingFilePath() async throws {
    let manager = try makeDB()
    let tools = IngestTools(db: manager)

    let result = try await tools.handle(
        .init(name: "ingest_document", arguments: [:])
    )

    #expect(try #require(result).isError == true)
}

@Test("ingest_document rejects non-existent file")
func ingestDocumentFileNotFound() async throws {
    let manager = try makeDB()
    let tools = IngestTools(db: manager)

    let result = try await tools.handle(
        .init(name: "ingest_document", arguments: ["file_path": .string("/nonexistent/file.pdf")])
    )

    #expect(try #require(result).isError == true)
}

@Test("get_document_text returns document data")
func getDocumentTextSuccess() async throws {
    let manager = try makeDB()

    let docId = try await manager.dbQueue.write { db in
        try Document(
            id: nil,
            filePath: "/tmp/test.pdf",
            fileHash: "hash123",
            fileName: "test.pdf",
            documentDate: nil,
            documentType: "lab_report",
            tags: nil,
            language: "en",
            pageCount: 1,
            processingStatus: "completed",
            processingError: nil,
            rawText: "Sample text content",
            createdAt: timestamp(),
            updatedAt: timestamp()
        ).inserted(db).id!
    }

    try await manager.dbQueue.write { db in
        _ = try DocumentChunk(
            id: nil,
            documentId: docId,
            chunkIndex: 0,
            content: "Chunk content",
            pageNumber: 1,
            sectionHeading: nil,
            tokenCount: 10,
            createdAt: timestamp()
        ).inserted(db)
    }

    let tools = IngestTools(db: manager)
    let result = try await tools.handle(
        .init(name: "get_document_text", arguments: ["document_id": .int(Int(docId))])
    )

    let json = try #require(extractJSON(from: result))
    #expect(json["file_name"] as? String == "test.pdf")
    #expect(json["raw_text"] as? String == "Sample text content")
    #expect(json["processing_status"] as? String == "completed")
}

@Test("get_document_text rejects unknown document")
func getDocumentTextNotFound() async throws {
    let manager = try makeDB()
    let tools = IngestTools(db: manager)

    let result = try await tools.handle(
        .init(name: "get_document_text", arguments: ["document_id": .int(999)])
    )

    #expect(try #require(result).isError == true)
}
