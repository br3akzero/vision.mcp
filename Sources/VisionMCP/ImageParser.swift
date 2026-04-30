import CoreGraphics
import Foundation
import ImageIO
import Vision

public enum ImageParserError: Error {
	case cannotOpenImage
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

		guard let observations = request.results, !observations.isEmpty else {
			return PageExtraction.empty
		}

		var fullText: [String] = []
		var totalConfidence: Float = 0

		for observation in observations {
			guard let candidate = observation.topCandidates(1).first else { continue }
			fullText.append(candidate.string)
			totalConfidence += candidate.confidence
		}

		let text = fullText.joined(separator: "\n")
		let confidence = totalConfidence / Float(observations.count)

		return PageExtraction(
			pageNumber: 1,
			text: text,
			confidence: confidence,
			tables: [],
			lists: [],
			paragraphs: fullText,
			detectedData: []
		)
	}

	private func loadCGImage(from url: URL) -> CGImage? {
		if let source = CGImageSourceCreateWithURL(url as CFURL, nil),
			let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
		{
			return image
		}
		guard let data = try? Data(contentsOf: url),
			let source = CGImageSourceCreateWithData(data as CFData, nil),
			let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
		else { return nil }
		return image
	}
}
