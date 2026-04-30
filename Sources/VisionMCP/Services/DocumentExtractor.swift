import Foundation

struct ExtractedPage: Sendable {
    let raw: PageExtraction
    let reconciled: ReconciledPage
}

protocol DocumentExtractor: Sendable {
    func extract(from url: URL) async throws -> [ExtractedPage]
}

struct PDFDocumentExtractor: DocumentExtractor {
	func extract(from url: URL) async throws -> [ExtractedPage] {
		let parser = PDFParser()
		let reconciler = TextReconciler()
		let stream = try parser.extract(from: url)

		var pages: [ExtractedPage] = []
		for try await extraction in stream {
			let reconciled = reconciler.reconcile(page: extraction)
			pages.append(ExtractedPage(raw: extraction, reconciled: reconciled))
		}

		return pages
	}
}

struct ImageExtractor: DocumentExtractor {
	func extract(from url: URL) async throws -> [ExtractedPage] {
		let parser = ImageParser()
		let reconciler = TextReconciler()
		let extraction = try await parser.extract(from: url)
		let reconciled = reconciler.reconcile(page: extraction)
		return [ExtractedPage(raw: extraction, reconciled: reconciled)]
	}
}

enum FileType: String, Sendable {
	case pdf
	case image

	static func from(extension ext: String) -> FileType? {
		switch ext.lowercased() {
		case "pdf": return .pdf
		case "png", "jpg", "jpeg", "tiff", "tif", "bmp", "gif", "heic", "heif", "webp":
			return .image
		default: return nil
		}
	}
}

struct DocumentExtractorFactory {
	static func makeExtractor(for url: URL) -> any DocumentExtractor {
		let ext = url.pathExtension
		switch FileType.from(extension: ext) {
		case .pdf: return PDFDocumentExtractor()
		case .image: return ImageExtractor()
		case nil: return PDFDocumentExtractor()
		}
	}
}
