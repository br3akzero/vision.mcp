import Foundation
import GRDB
import MCP
@testable import VisionMCP

func makeDB() throws -> DatabaseManager {
    try DatabaseManager()
}

func timestamp() -> String {
    ISO8601DateFormatter().string(from: .now)
}

func makePageExtraction(
    pageNumber: Int = 1,
    pdfKitText: String = "",
    ocrText: String = "",
    ocrConfidence: Float = 0.9,
    paragraphs: [String] = []
) -> PageExtraction {
    PageExtraction(
        pageNumber: pageNumber,
        pdfKitText: pdfKitText,
        ocrText: ocrText,
        ocrConfidence: ocrConfidence,
        tables: [],
        lists: [],
        paragraphs: paragraphs,
        detectedData: []
    )
}

func makeReconciledPage(
    pageNumber: Int = 1,
    text: String,
    paragraphs: [String] = []
) -> ReconciledPage {
    ReconciledPage(
        pageNumber: pageNumber,
        text: text,
        textSource: .pdfKit,
        qualityScore: 0.9,
        ocrConfidence: 0.9,
        tables: [],
        lists: [],
        paragraphs: paragraphs,
        detectedData: []
    )
}

func extractId(from result: CallTool.Result?) -> Int64? {
    guard let result,
          case .text(let json, _, _) = result.content.first else { return nil }
    guard let data = json.data(using: .utf8),
          let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let id = dict["id"] as? Int64 else { return nil }
    return id
}

func extractJSON(from result: CallTool.Result?) -> [String: Any]? {
    guard let result,
          case .text(let json, _, _) = result.content.first,
          let data = json.data(using: .utf8) else { return nil }
    return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
}

func makeDocument(fileHash: String = "abc123") -> Document {
    let ts = timestamp()
    return Document(
        id: nil,
        filePath: "/tmp/test.pdf",
        fileHash: fileHash,
        fileName: "test.pdf",
        documentDate: nil,
        documentType: "lab_report",
        tags: nil,
        language: "en",
        pageCount: 5,
        processingStatus: "processing",
        processingError: nil,
        rawText: nil,
        createdAt: ts,
        updatedAt: ts
    )
}
