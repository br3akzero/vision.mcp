public struct PageExtraction: Sendable {
	public let pageNumber: Int
	public let text: String
	public let confidence: Float
	public let tables: [DocumentTable]
	public let lists: [DocumentList]
	public let paragraphs: [String]
	public let detectedData: [DetectedDataItem]

	public static let empty = PageExtraction(
		pageNumber: 0,
		text: "",
		confidence: 0,
		tables: [],
		lists: [],
		paragraphs: [],
		detectedData: []
	)
}

public struct DocumentTable: Sendable {
	public let rows: [[String]]
}

public struct DocumentList: Sendable {
	public let items: [String]
}

public struct DetectedDataItem: Sendable {
	public let kind: String
	public let value: String
}
