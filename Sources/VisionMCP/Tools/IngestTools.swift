import Foundation
import MCP

struct IngestTools {
	let storage: StorageManager

	var tools: [Tool] {
		[
			Tool(
				name: "ingest_pdf",
				description:
					"Extracts text from a PDF document using PDFKit and Vision OCR, reconciles sources, and chunks the result. Returns the full extracted text, chunks, and metadata immediately in the response — no database required. This is the primary way to read a PDF. To persist results for later retrieval, first call create_db, then save_db.",
				inputSchema: schema([
					"file_path": .object([
						"type": "string",
						"description": "Absolute path to the PDF file",
					]),
				])
			),
			Tool(
				name: "create_db",
				description:
					"Creates a persistent SQLite database. Must be called before save_db or read_db. Without a database, ingest_pdf still works but results are only returned in the response and not stored. Flow: create_db -> ingest_pdf -> save_db -> read_db.",
				inputSchema: schema([
					"path": .object([
						"type": "string",
						"description": "Absolute path for the SQLite database file. Omit for in-memory storage (data lost on exit).",
					]),
				])
			),
			Tool(
				name: "save_db",
				description:
					"Saves an ingested document to the database for later retrieval via read_db. Requires create_db to have been called first. Pass the fields returned by ingest_pdf. Returns the saved document ID. If no database exists, call create_db first.",
				inputSchema: schema([
					"file_path": .object([
						"type": "string",
						"description": "Original file path of the PDF that was ingested",
					]),
					"file_hash": .object([
						"type": "string",
						"description": "SHA-256 hash of the PDF file (from ingest_pdf result)",
					]),
					"file_name": .object([
						"type": "string",
						"description": "Name of the PDF file (from ingest_pdf result)",
					]),
					"page_count": .object([
						"type": "integer",
						"description": "Number of pages (from ingest_pdf result)",
					]),
					"raw_text": .object([
						"type": "string",
						"description": "Reconciled raw text (from ingest_pdf result)",
					]),
					"chunks": .object([
						"type": "string",
						"description": "JSON-encoded array of chunks (from ingest_pdf result)",
					]),
					"pages": .object([
						"type": "string",
						"description": "JSON-encoded array of pages (from ingest_pdf result)",
					]),
				])
			),
			Tool(
				name: "read_db",
				description:
					"Reads a previously saved document from the database. Returns the raw text and chunks. Requires create_db and save_db to have been called first. Flow: create_db -> ingest_pdf -> save_db -> read_db.",
				inputSchema: schema([
					"document_id": .object([
						"type": "integer",
						"description": "ID of the document to retrieve (from save_db result)",
					]),
				])
			),
		]
	}

	func handle(_ params: CallTool.Parameters) async throws -> CallTool.Result? {
		switch params.name {
		case "ingest_pdf":
			return try await ingestPDF(params)
		case "create_db":
			return try await createDB(params)
		case "save_db":
			return try await saveDB(params)
		case "read_db":
			return try await readDB(params)
		default:
			return nil
		}
	}
}

// MARK: - Tool Handlers

extension IngestTools {
	fileprivate func ingestPDF(_ params: CallTool.Parameters) async throws
		-> CallTool.Result
	{
		guard let args = params.arguments,
			let filePath = stringArg(args, "file_path")
		else {
			return .init(
				content: [
					.text(
						"Missing required parameter: file_path (string)"
					)
				],
				isError: true
			)
		}

		let fileURL = URL(fileURLWithPath: filePath)
		guard FileManager.default.fileExists(atPath: filePath) else {
			return .init(
				content: [.text("File not found: \(filePath)")],
				isError: true
			)
		}
		guard fileURL.pathExtension.lowercased() == "pdf" else {
			return .init(
				content: [.text("File is not a PDF: \(fileURL.lastPathComponent)")],
				isError: true
			)
		}
		if let attrs = try? FileManager.default.attributesOfItem(atPath: filePath),
			let size = attrs[FileAttributeKey.size] as? Int64, size > 250 * 1024 * 1024
		{
			return .init(
				content: [
					.text("File too large (\(size / 1024 / 1024) MB). Maximum is 250 MB.")
				],
				isError: true
			)
		}

		let service = IngestService()
		let result: IngestResult
		do {
			result = try await service.ingest(filePath: filePath)
		} catch {
			return .init(
				content: [.text("Ingestion failed: \(error)")],
				isError: true
			)
		}

		let chunkData: [[String: Any]] = result.chunks.map { chunk in
			var entry: [String: Any] = [
				"chunk_index": chunk.chunkIndex,
				"content": chunk.content,
				"token_count": chunk.tokenCount,
			]
			if let page = chunk.pageNumber { entry["page_number"] = page }
			if let heading = chunk.sectionHeading {
				entry["section_heading"] = heading
			}
			return entry
		}

		let pageData: [[String: Any]] = result.pages.map { page in
			[
				"page_number": page.raw.pageNumber,
				"reconciled_text": page.reconciled.text,
				"text_source": page.reconciled.textSource.rawValue,
				"quality_score": page.reconciled.qualityScore,
			]
		}

		let chunksJSON = (try? JSONSerialization.data(withJSONObject: chunkData, options: .withoutEscapingSlashes))
			.flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
		let pagesJSON = (try? JSONSerialization.data(withJSONObject: pageData, options: .withoutEscapingSlashes))
			.flatMap { String(data: $0, encoding: .utf8) } ?? "[]"

		let response: [String: Any] = [
			"file_name": result.fileName,
			"page_count": result.pageCount,
			"chunk_count": result.chunks.count,
			"file_hash": result.fileHash,
			"raw_text": result.rawText,
			"chunks": chunksJSON,
			"pages": pagesJSON,
			"status": "extracted",
		]

		let data = try JSONSerialization.data(
			withJSONObject: response,
			options: .prettyPrinted
		)
		let json = String(data: data, encoding: .utf8) ?? "{}"

		return .init(content: [.text(json)], isError: false)
	}

	fileprivate func createDB(_ params: CallTool.Parameters) async throws
		-> CallTool.Result
	{
		let path = params.arguments.flatMap { stringArg($0, "path") }

		do {
			try await storage.createDB(at: path)
		} catch {
			return .init(
				content: [.text("Failed to create database: \(error)")],
				isError: true
			)
		}

		let message: String
		if let path {
			message = "Database created at: \(path)"
		} else {
			message = "In-memory database created"
		}
		return .init(content: [.text(message)], isError: false)
	}

	fileprivate func saveDB(_ params: CallTool.Parameters) async throws
		-> CallTool.Result
	{
		guard let args = params.arguments,
			let filePath = stringArg(args, "file_path"),
			let fileHash = stringArg(args, "file_hash"),
			let fileName = stringArg(args, "file_name"),
			let pageCount = intArg(args, "page_count"),
			let rawText = stringArg(args, "raw_text")
		else {
			return .init(
				content: [
					.text(
						"Missing required parameters. Provide: file_path, file_hash, file_name, page_count, raw_text, chunks, pages"
					)
				],
				isError: true
			)
		}

		let chunksStr = stringArg(args, "chunks") ?? "[]"
		let pagesStr = stringArg(args, "pages") ?? "[]"

		var chunks: [TextChunk] = []
		if let data = chunksStr.data(using: .utf8),
			let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
		{
			chunks = arr.compactMap { dict in
				guard let content = dict["content"] as? String,
					let chunkIndex = dict["chunk_index"] as? Int,
					let tokenCount = dict["token_count"] as? Int
				else { return nil }
				return TextChunk(
					content: content,
					chunkIndex: chunkIndex,
					pageNumber: dict["page_number"] as? Int,
					sectionHeading: dict["section_heading"] as? String,
					tokenCount: tokenCount
				)
			}
		}

		var pages: [ExtractedPage] = []
		if let data = pagesStr.data(using: .utf8),
			let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
		{
			pages = arr.compactMap { dict in
				guard let pageNumber = dict["page_number"] as? Int,
					let reconciledText = dict["reconciled_text"] as? String,
					let textSourceStr = dict["text_source"] as? String,
					let textSource = TextSource(rawValue: textSourceStr),
					let qualityScore = dict["quality_score"] as? Double
				else { return nil }
				let reconciled = ReconciledPage(
					pageNumber: pageNumber,
					text: reconciledText,
					textSource: textSource,
					qualityScore: Float(qualityScore),
					ocrConfidence: 0,
					tables: [],
					lists: [],
					paragraphs: [],
					detectedData: []
				)
				let raw = PageExtraction(
					pageNumber: pageNumber,
					pdfKitText: "",
					ocrText: "",
					ocrConfidence: 0,
					tables: [],
					lists: [],
					paragraphs: [],
					detectedData: []
				)
				return ExtractedPage(raw: raw, reconciled: reconciled)
			}
		}

		let result = IngestResult(
			fileName: fileName,
			pageCount: Int(pageCount),
			chunks: chunks,
			pages: pages,
			rawText: rawText,
			fileHash: fileHash
		)

		let documentId: Int64
		do {
			documentId = try await storage.saveDocument(result: result, filePath: filePath)
		} catch let error as StorageError {
			return .init(
				content: [.text(error.description)],
				isError: true
			)
		}

		let response: [String: Any] = [
			"document_id": documentId,
			"status": "saved",
		]

		let data = try JSONSerialization.data(
			withJSONObject: response,
			options: .prettyPrinted
		)
		let json = String(data: data, encoding: .utf8) ?? "{}"

		return .init(content: [.text(json)], isError: false)
	}

	fileprivate func readDB(_ params: CallTool.Parameters) async throws
		-> CallTool.Result
	{
		guard let args = params.arguments,
			let docId = intArg(args, "document_id")
		else {
			return .init(
				content: [.text("Missing required parameter: document_id (integer)")],
				isError: true
			)
		}

		let document: Document
		let chunks: [DocumentChunk]
		do {
			document = try await storage.readDocument(documentId: docId)
			chunks = try await storage.readChunks(documentId: docId)
		} catch let error as StorageError {
			return .init(
				content: [.text(error.description)],
				isError: true
			)
		}

		var response: [String: Any] = [
			"document_id": docId,
			"file_name": document.fileName,
			"document_type": document.documentType,
			"processing_status": document.processingStatus,
			"page_count": document.pageCount,
		]

		if let rawText = document.rawText {
			response["raw_text"] = rawText
		}

		let chunkData: [[String: Any]] = chunks.map { chunk in
			var entry: [String: Any] = [
				"chunk_index": chunk.chunkIndex,
				"content": chunk.content,
				"token_count": chunk.tokenCount,
			]
			if let page = chunk.pageNumber { entry["page_number"] = page }
			if let heading = chunk.sectionHeading {
				entry["section_heading"] = heading
			}
			return entry
		}
		response["chunks"] = chunkData

		let data = try JSONSerialization.data(
			withJSONObject: response,
			options: .prettyPrinted
		)
		let json = String(data: data, encoding: .utf8) ?? "{}"

		return .init(content: [.text(json)], isError: false)
	}
}