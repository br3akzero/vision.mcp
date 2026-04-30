import Testing
import Foundation
@testable import VisionMCP

@Test("IngestResult builds correctly from mock pages")
func ingestResultBuildsFromPages() {
	let pages = [
		makePageExtraction(
			pageNumber: 1,
			text: "Hello world",
			paragraphs: ["Hello world"]
		),
	]

	let chunks = TextChunker().chunk(pages: pages)
	let result = IngestResult(
		fileName: "test.pdf",
		pageCount: pages.count,
		chunks: chunks,
		pages: pages,
		rawText: pages.map { $0.text }.joined(separator: "\n\n"),
		fileHash: "abc123"
	)

	#expect(result.pageCount == 1)
	#expect(result.rawText == "Hello world")
	#expect(result.chunks.count > 0)
	#expect(result.fileHash == "abc123")
}
