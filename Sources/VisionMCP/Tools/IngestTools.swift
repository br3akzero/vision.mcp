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
					"Extracts text from a PDF document using PDFKit and Vision OCR, reconciles sources, and chunks the result. Returns the full extracted text, chunks, and metadata immediately in the response. No database required.",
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
					"Extracts text from an image file using Vision OCR (VNRecognizeTextRequest). Supports PNG, JPEG, TIFF, BMP, GIF, HEIC, and WebP. Returns the full extracted text and metadata in the response. No database required.",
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
			return try await ingestFile(params, expectedType: .pdf)
		case "ingest_image":
			return try await ingestFile(params, expectedType: .image)
		default:
			return nil
		}
	}
}

// MARK: - Tool Handlers

extension IngestTools {
	fileprivate func ingestFile(_ params: CallTool.Parameters, expectedType: FileType) async throws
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

		let ext = fileURL.pathExtension.lowercased()
		let typeLabel: String
		switch expectedType {
		case .pdf:
			guard ext == "pdf" else {
				return .init(
					content: [.text("File is not a PDF: \(fileURL.lastPathComponent)")],
					isError: true
				)
			}
			typeLabel = "PDF"
		case .image:
			guard supportedImageExtensions.contains(ext) else {
				let supported = supportedImageExtensions.sorted().joined(separator: ", ")
				return .init(
					content: [.text("File is not a supported image format: \(fileURL.lastPathComponent). Supported: \(supported)")],
					isError: true
				)
			}
			typeLabel = "image"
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
				content: [.text("\(typeLabel) ingestion failed: \(error)")],
				isError: true
			)
		}

		return buildIngestResponse(result: result)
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

		let data = try? JSONSerialization.data(
			withJSONObject: response,
			options: .prettyPrinted
		)
		let json = data.flatMap { String(data: $0, encoding: .utf8) } ?? "{}"

		return .init(content: [.text(json)], isError: false)
	}
}