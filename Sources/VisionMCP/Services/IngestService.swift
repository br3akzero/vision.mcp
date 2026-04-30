import CryptoKit
import Foundation

struct IngestService {
	func ingestPDF(filePath: String) async throws -> IngestResult {
		let url = URL(fileURLWithPath: filePath)
		let fileHash = try Self.computeHash(for: url)
		let parser = PDFParser()
		let pages = try await parser.extract(from: url)
		return Self.buildResult(pages: pages, fileName: url.lastPathComponent, fileHash: fileHash)
	}

	func ingestImage(filePath: String) async throws -> IngestResult {
		let url = URL(fileURLWithPath: filePath)
		let fileHash = try Self.computeHash(for: url)
		let parser = ImageParser()
		let page = try await parser.extract(from: url)
		return Self.buildResult(pages: [page], fileName: url.lastPathComponent, fileHash: fileHash)
	}

	private static func computeHash(for url: URL) throws -> String {
		let data = try Data(contentsOf: url)
		let digest = SHA256.hash(data: data)
		return digest.map { String(format: "%02x", $0) }.joined()
	}

	private static func buildResult(pages: [PageExtraction], fileName: String, fileHash: String) -> IngestResult {
		let chunks = TextChunker().chunk(pages: pages)
		let rawText = pages.map { $0.text }.joined(separator: "\n\n")
		return IngestResult(
			fileName: fileName,
			pageCount: pages.count,
			chunks: chunks,
			pages: pages,
			rawText: rawText,
			fileHash: fileHash
		)
	}
}
