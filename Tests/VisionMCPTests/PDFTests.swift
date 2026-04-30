import Testing
import Foundation
@testable import VisionMCP

private func makeMockPages() -> [PageExtraction] {
	[
		makePageExtraction(
			pageNumber: 1,
			text: "Patient blood pressure was 120/80 mmHg.",
			paragraphs: ["Patient blood pressure was 120/80 mmHg."]
		),
		makePageExtraction(
			pageNumber: 2,
			text: "Glucose level was 95 mg/dL within normal range.",
			paragraphs: ["Glucose level was 95 mg/dL within normal range."]
		),
	]
}

@Test("TextChunker produces chunks from multiple pages")
func chunkerMultiplePages() {
	let pages = makeMockPages()
	let chunks = TextChunker().chunk(pages: pages)

	#expect(chunks.count > 0)
	#expect(chunks[0].content.contains("blood pressure"))
}

@Test("Long content splits into multiple chunks under maxTokens")
func chunkerMultipleChunks() {
	let sentence = "The patient was examined and all vital signs were within normal range for the visit. "
	let paragraphs = (0..<6).map { _ in String(repeating: sentence, count: 5) }

	let page = makePageExtraction(text: paragraphs.joined(separator: "\n\n"), paragraphs: paragraphs)
	let chunker = TextChunker(maxTokens: 100, overlapTokens: 10)
	let chunks = chunker.chunk(pages: [page])

	#expect(chunks.count > 1)
	for (i, chunk) in chunks.enumerated() {
		#expect(chunk.chunkIndex == i)
	}
}

@Test("Overlap exists between consecutive chunks")
func chunkerOverlap() {
	let sentence = "The patient was examined and all vital signs were within normal range for the visit. "
	let paragraphs = (0..<6).map { _ in String(repeating: sentence, count: 5) }
	let longText = paragraphs.joined(separator: "\n\n")

	let page = makePageExtraction(text: longText, paragraphs: paragraphs)
	let chunker = TextChunker(maxTokens: 100, overlapTokens: 20)
	let chunks = chunker.chunk(pages: [page])

	#expect(chunks.count > 1)

	if chunks.count >= 2 {
		let firstChunkWords = chunks[0].content.split(whereSeparator: { $0.isWhitespace })
		let secondChunkWords = chunks[1].content.split(whereSeparator: { $0.isWhitespace })
		let lastWordsOfFirst = Set(firstChunkWords.suffix(15).map(String.init))
		let firstWordsOfSecond = Set(secondChunkWords.prefix(15).map(String.init))
		let overlap = lastWordsOfFirst.intersection(firstWordsOfSecond)
		#expect(!overlap.isEmpty, "Expected overlap between consecutive chunks")
	}
}

@Test("Multiple pages track correct page numbers")
func chunkerPageNumbers() {
	let sentence = "The patient was examined and all vital signs were within normal range for this visit. "
	let para1 = String(repeating: sentence, count: 5)
	let para2 = String(repeating: sentence, count: 5)

	let page1 = makePageExtraction(
		pageNumber: 1,
		text: para1,
		paragraphs: [para1]
	)
	let page2 = makePageExtraction(
		pageNumber: 2,
		text: para2,
		paragraphs: [para2]
	)

	let chunker = TextChunker(maxTokens: 50, overlapTokens: 5)
	let chunks = chunker.chunk(pages: [page1, page2])

	let page1Chunks = chunks.filter { $0.pageNumber == 1 }
	let page2Chunks = chunks.filter { $0.pageNumber == 2 }

	#expect(!page1Chunks.isEmpty, "Expected chunks from page 1")
	#expect(!page2Chunks.isEmpty, "Expected chunks from page 2")
}
