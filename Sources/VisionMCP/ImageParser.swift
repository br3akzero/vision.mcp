import CoreGraphics
import Foundation
import ImageIO
import Vision

public enum ImageParserError: Error {
	case cannotOpenImage
	case unsupportedFormat
}

public struct ImageParser {
	public init() {}

	public func extract(from url: URL) async throws -> PageExtraction {
		guard let cgImage = loadCGImage(from: url) else {
			throw ImageParserError.cannotOpenImage
		}

		let request = VNRecognizeTextRequest()
		request.recognitionLevel = .accurate
		request.usesLanguageCorrection = true

		let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
		try handler.perform([request])

		guard let observations = request.results else {
			return PageExtraction(
				pageNumber: 1,
				pdfKitText: "",
				ocrText: "",
				ocrConfidence: 0,
				tables: [],
				lists: [],
				paragraphs: [],
				detectedData: []
			)
		}

		var paragraphs: [String] = []
		var fullText: [String] = []
		var totalConfidence: Float = 0

		for observation in observations {
			guard let candidate = observation.topCandidates(1).first else { continue }
			fullText.append(candidate.string)
			totalConfidence += candidate.confidence
		}

		let text = fullText.joined(separator: "\n")
		let confidence = observations.isEmpty ? Float(0) : totalConfidence / Float(observations.count)

		if !text.isEmpty {
			paragraphs = fullText
		}

		return PageExtraction(
			pageNumber: 1,
			pdfKitText: "",
			ocrText: text,
			ocrConfidence: confidence,
			tables: [],
			lists: [],
			paragraphs: paragraphs,
			detectedData: []
		)
	}

	private func loadCGImage(from url: URL) -> CGImage? {
		guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
			let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil)
		else { return nil }
		return cgImage
	}
}