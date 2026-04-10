import Testing
import Foundation
@testable import VisionMCP

private struct MockExtractor: DocumentExtractor {
    let pages: [ExtractedPage]

    func extract(from url: URL) async throws -> [ExtractedPage] {
        pages
    }
}

private func makeMockExtractor() -> MockExtractor {
    MockExtractor(pages: [
        ExtractedPage(
            raw: makePageExtraction(
                pageNumber: 1,
                pdfKitText: "Patient blood pressure was 120/80 mmHg.",
                ocrText: "Patient blood pressure was 120/80 mmHg.",
                paragraphs: ["Patient blood pressure was 120/80 mmHg."]
            ),
            reconciled: makeReconciledPage(
                pageNumber: 1,
                text: "Patient blood pressure was 120/80 mmHg.",
                paragraphs: ["Patient blood pressure was 120/80 mmHg."]
            )
        ),
        ExtractedPage(
            raw: makePageExtraction(
                pageNumber: 2,
                pdfKitText: "Glucose level was 95 mg/dL within normal range.",
                ocrText: "Glucose level was 95 mg/dL within normal range.",
                paragraphs: ["Glucose level was 95 mg/dL within normal range."]
            ),
            reconciled: makeReconciledPage(
                pageNumber: 2,
                text: "Glucose level was 95 mg/dL within normal range.",
                paragraphs: ["Glucose level was 95 mg/dL within normal range."]
            )
        ),
    ])
}

private func makeTempPDFFile() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".pdf")
    try Data().write(to: url)
    return url
}

@Test("Successful ingestion returns extracted result with text and chunks")
func successfulIngestion() async throws {
    let file = try makeTempPDFFile()
    let service = IngestService(extractor: makeMockExtractor())

    let result = try await service.ingest(filePath: file.path)

    #expect(result.pageCount == 2)
    #expect(result.chunks.count > 0)
    #expect(result.rawText.contains("blood pressure"))
    #expect(result.rawText.contains("Glucose"))
    #expect(result.fileName.hasSuffix(".pdf"))
    #expect(!result.fileHash.isEmpty)
}

@Test("Ingestion returns correct chunk data")
func ingestionReturnsChunks() async throws {
    let file = try makeTempPDFFile()
    let service = IngestService(extractor: makeMockExtractor())

    let result = try await service.ingest(filePath: file.path)

    #expect(result.chunks.count > 0)
    #expect(result.chunks[0].content.contains("blood pressure"))
    #expect(result.chunks[0].chunkIndex == 0)
}

@Test("Ingestion returns pages with reconciliation data")
func ingestionReturnsPages() async throws {
    let file = try makeTempPDFFile()
    let service = IngestService(extractor: makeMockExtractor())

    let result = try await service.ingest(filePath: file.path)

    #expect(result.pages.count == 2)
    #expect(result.pages[0].reconciled.text.contains("blood pressure"))
    #expect(result.pages[1].reconciled.text.contains("Glucose"))
}