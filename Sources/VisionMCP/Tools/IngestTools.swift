import Foundation
import MCP

private let supportedImageExtensions: Set<String> = [
	"png", "jpg", "jpeg", "tiff", "tif", "bmp", "gif", "heic", "heif", "webp",
]

struct IngestTools {
	var tools: [Tool] {
		[
			Tool(
				name: "ingest_pdf",
				description:
					"Extracts text from a PDF document by rendering pages and applying Vision OCR. Returns extracted text, chunks, and metadata immediately. No database required.",
				inputSchema: schema([
					"file_path": .object([
						"type": "string",
						"description": "Absolute path to the PDF file",
					]),
				])
			),
			Tool(
				name: "ingest_image",
				description:
					"Extracts text from an image file using Vision OCR (VNRecognizeTextRequest). Supports PNG, JPEG, TIFF, BMP, GIF, HEIC, and WebP. Returns extracted text and metadata immediately. No database required.",
				inputSchema: schema([
					"file_path": .object([
						"type": "string",
						"description": "Absolute path to the image file",
					]),
				])
			),
		]
	}

	func handle(_ params: CallTool.Parameters) async throws -> CallTool.Result? {
		switch params.name {
		case "ingest_pdf":
			return try await ingestPDF(params)
		case "ingest_image":
			return try await ingestImage(params)
		default:
			return nil
		}
	}
}

// MARK: - Tool Handlers

extension IngestTools {
	private func ingestPDF(_ params: CallTool.Parameters) async throws -> CallTool.Result {
		guard let args = params.arguments,
			let filePath = stringArg(args, "file_path")
		else {
			return .init(
				content: [.text(text: "Missing required parameter: file_path (string)", annotations: nil, _meta: nil)],
				isError: true
			)
		}

		guard FileManager.default.fileExists(atPath: filePath) else {
			return .init(
				content: [.text(text: "File not found: \(filePath)", annotations: nil, _meta: nil)],
				isError: true
			)
		}

		let ext = URL(fileURLWithPath: filePath).pathExtension.lowercased()
		guard ext == "pdf" else {
			return .init(
				content: [.text(text: "File is not a PDF: \(URL(fileURLWithPath: filePath).lastPathComponent)", annotations: nil, _meta: nil)],
				isError: true
			)
		}

		if let size = fileSize(filePath), size > 250 * 1024 * 1024 {
			return .init(
				content: [.text(text: "File too large (\(size / 1024 / 1024) MB). Maximum is 250 MB.", annotations: nil, _meta: nil)],
				isError: true
			)
		}

		let service = IngestService()
		do {
			let result = try await service.ingestPDF(filePath: filePath)
			return buildIngestResponse(result: result)
		} catch {
			return .init(
				content: [.text(text: "PDF ingestion failed: \(error)", annotations: nil, _meta: nil)],
				isError: true
			)
		}
	}

	private func ingestImage(_ params: CallTool.Parameters) async throws -> CallTool.Result {
		guard let args = params.arguments,
			let filePath = stringArg(args, "file_path")
		else {
			return .init(
				content: [.text(text: "Missing required parameter: file_path (string)", annotations: nil, _meta: nil)],
				isError: true
			)
		}

		guard FileManager.default.fileExists(atPath: filePath) else {
			return .init(
				content: [.text(text: "File not found: \(filePath)", annotations: nil, _meta: nil)],
				isError: true
			)
		}

		let ext = URL(fileURLWithPath: filePath).pathExtension.lowercased()
		guard supportedImageExtensions.contains(ext) else {
			let supported = supportedImageExtensions.sorted().joined(separator: ", ")
			return .init(
				content: [.text(text: "File is not a supported image format. Supported: \(supported)", annotations: nil, _meta: nil)],
				isError: true
			)
		}

		if let size = fileSize(filePath), size > 250 * 1024 * 1024 {
			return .init(
				content: [.text(text: "File too large (\(size / 1024 / 1024) MB). Maximum is 250 MB.", annotations: nil, _meta: nil)],
				isError: true
			)
		}

		let service = IngestService()
		do {
			let result = try await service.ingestImage(filePath: filePath)
			return buildIngestResponse(result: result)
		} catch {
			return .init(
				content: [.text(text: "Image ingestion failed: \(error)", annotations: nil, _meta: nil)],
				isError: true
			)
		}
	}
}

// MARK: - Response Helpers

extension IngestTools {
	private func buildIngestResponse(result: IngestResult) -> CallTool.Result {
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
				"page_number": page.pageNumber,
				"text": page.text,
				"confidence": page.confidence,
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

		let data = try? JSONSerialization.data(
			withJSONObject: response,
			options: .prettyPrinted
		)
		let json = data.flatMap { String(data: $0, encoding: .utf8) } ?? "{}"

		return .init(content: [.text(text: json, annotations: nil, _meta: nil)], isError: false)
	}

	private func fileSize(_ path: String) -> Int64? {
		(try? FileManager.default.attributesOfItem(atPath: path))?[FileAttributeKey.size] as? Int64
	}
}
