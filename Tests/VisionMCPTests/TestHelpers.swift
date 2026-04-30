import Foundation
import MCP
@testable import VisionMCP

func makePageExtraction(
	pageNumber: Int = 1,
	text: String = "",
	confidence: Float = 0.9,
	paragraphs: [String] = []
) -> PageExtraction {
	PageExtraction(
		pageNumber: pageNumber,
		text: text,
		confidence: confidence,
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
