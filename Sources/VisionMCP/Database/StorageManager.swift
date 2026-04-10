import Foundation
import GRDB

actor StorageManager {
	private var db: DatabaseManager?

	var isInitialized: Bool {
		db != nil
	}

	func createDB(at path: String? = nil) throws {
		guard db == nil else { return }
		if let path {
			let dir = (path as NSString).deletingLastPathComponent
			if !FileManager.default.fileExists(atPath: dir) {
				try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
			}
			db = try DatabaseManager(at: path)
		} else {
			db = try DatabaseManager()
		}
	}

	func saveDocument(result: IngestResult, filePath: String) async throws -> Int64 {
		guard let db else {
			throw StorageError.databaseNotCreated
		}

		let documentId = try await db.dbQueue.write { db in
			let now = ISO8601DateFormatter().string(from: Date())
			let doc = Document(
				id: nil,
				filePath: filePath,
				fileHash: result.fileHash,
				fileName: result.fileName,
				documentDate: nil,
				documentType: "other",
				tags: nil,
				language: "en",
				pageCount: result.pageCount,
				processingStatus: "pending_review",
				processingError: nil,
				rawText: result.rawText,
				createdAt: now,
				updatedAt: now
			)
			return try doc.inserted(db).id!
		}

		let now = ISO8601DateFormatter().string(from: Date())

		try await db.dbQueue.write { db in
			for chunk in result.chunks {
				let record = DocumentChunk(
					id: nil,
					documentId: documentId,
					chunkIndex: chunk.chunkIndex,
					content: chunk.content,
					pageNumber: chunk.pageNumber,
					sectionHeading: chunk.sectionHeading,
					tokenCount: chunk.tokenCount,
					createdAt: now
				)
				_ = try record.inserted(db)
			}
		}

		try await db.dbQueue.write { db in
			for page in result.pages {
				let ingestType = switch page.reconciled.textSource {
				case .pdfKit: "pdfkit"
				case .ocr: "ocr"
				}

				let record = DocumentPage(
					id: nil,
					documentId: documentId,
					pageNumber: page.raw.pageNumber,
					pdfkitText: page.raw.pdfKitText,
					ocrText: page.raw.ocrText,
					reconciledText: page.reconciled.text,
					ingestType: ingestType,
					createdAt: now
				)
				_ = try record.inserted(db)
			}
		}

		return documentId
	}

	func readDocument(documentId: Int64) async throws -> Document {
		guard let db else {
			throw StorageError.databaseNotCreated
		}

		guard let document = try await db.dbQueue.read({ db in
			try Document.fetchOne(db, key: documentId)
		}) else {
			throw StorageError.documentNotFound(documentId)
		}

		return document
	}

	func readChunks(documentId: Int64) async throws -> [DocumentChunk] {
		guard let db else {
			throw StorageError.databaseNotCreated
		}

		return try await db.dbQueue.read { db in
			try DocumentChunk
				.filter(Column("document_id") == documentId)
				.order(Column("chunk_index"))
				.fetchAll(db)
		}
	}

	func findExistingDocument(hash: String) async throws -> Int64? {
		guard let db else {
			throw StorageError.databaseNotCreated
		}

		return try await db.dbQueue.read { db in
			try Document.filter(Column("file_hash") == hash).fetchOne(db)?.id
		}
	}
}

enum StorageError: Error, CustomStringConvertible {
	case databaseNotCreated
	case documentNotFound(Int64)

	var description: String {
		switch self {
		case .databaseNotCreated:
			"No database exists. Call create_db first to initialize persistent storage. Flow: create_db -> ingest_document -> save_document -> read_document"
		case .documentNotFound(let id):
			"Document not found: \(id)"
		}
	}
}