import PDFKit
import Vision

public struct PDFParser {
	public init() {}

	public func extract(from url: URL) async throws -> [PageExtraction] {
		guard let document = PDFDocument(url: url) else {
			throw PDFParserError.cannotOpenDocument
		}

		let actor = PDFDocumentActor(document)
		let pageCount = await actor.pageCount
		var pages: [PageExtraction] = []

		for i in 0..<pageCount {
			let cgImage = try await actor.renderPageToImage(at: i)
			let page = try await Self.performDocumentOCR(on: cgImage, pageNumber: i + 1)
			pages.append(page)
		}

		return pages
	}

	private static func performDocumentOCR(on cgImage: CGImage, pageNumber: Int) async throws -> PageExtraction {
		let request = RecognizeDocumentsRequest()
		let observations = try await request.perform(on: cgImage)

		guard let doc = observations.first?.document else {
			return PageExtraction(
				pageNumber: pageNumber,
				text: "",
				confidence: 0,
				tables: [],
				lists: [],
				paragraphs: [],
				detectedData: []
			)
		}

		let text = doc.paragraphs.map { $0.transcript }.joined(separator: "\n")
		let paragraphs = doc.paragraphs.map { $0.transcript }

		let tables: [DocumentTable] = doc.tables.map { table in
			let rows = table.rows.map { row in
				row.map { $0.content.paragraphs.map { $0.transcript }.joined(separator: " ") }
			}
			return DocumentTable(rows: rows)
		}

		let lists: [DocumentList] = doc.lists.map { list in
			DocumentList(items: list.items.map { $0.content.paragraphs.map { $0.transcript }.joined(separator: " ") })
		}

		return PageExtraction(
			pageNumber: pageNumber,
			text: text,
			confidence: 1.0,
			tables: tables,
			lists: lists,
			paragraphs: paragraphs,
			detectedData: []
		)
	}
}
