import Foundation

struct IngestResult: Sendable {
	let fileName: String
	let pageCount: Int
	let chunks: [TextChunk]
	let pages: [ExtractedPage]
	let rawText: String
	let fileHash: String
}