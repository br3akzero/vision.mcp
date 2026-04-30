import Foundation
import MCP
@testable import VisionMCP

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

func extractJSON(from result: CallTool.Result?) -> [String: Any]? {
	guard let result,
		case .text(let json, _, _) = result.content.first,
		let data = json.data(using: .utf8) else { return nil }
	return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
}