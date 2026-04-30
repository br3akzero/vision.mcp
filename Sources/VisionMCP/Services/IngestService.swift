import CryptoKit
import Foundation

struct IngestService {
	let extractor: (any DocumentExtractor)?

	init(extractor: any DocumentExtractor = PDFDocumentExtractor()) {
		self.extractor = extractor
	}

	func ingest(filePath: String) async throws -> IngestResult {
		let url = URL(fileURLWithPath: filePath)
		let fileHash = try computeHash(for: url)
		let resolvedExtractor = extractor ?? DocumentExtractorFactory.makeExtractor(for: url)
		let pages = try await resolvedExtractor.extract(from: url)
		let reconciled = pages.map { $0.reconciled }
		let chunks = chunkPages(reconciled)
		let rawText = reconciled.map { $0.text }.joined(separator: "\n\n")

		return IngestResult(
			fileName: url.lastPathComponent,
			pageCount: pages.count,
			chunks: chunks,
			pages: pages,
			rawText: rawText,
			fileHash: fileHash
		)
	}

	private func computeHash(for url: URL) throws -> String {
		let data = try Data(contentsOf: url)
		let digest = SHA256.hash(data: data)
		return digest.map { String(format: "%02x", $0) }.joined()
	}

	private func chunkPages(_ pages: [ReconciledPage]) -> [TextChunk] {
		let chunker = TextChunker()
		return chunker.chunk(pages: pages)
	}
}