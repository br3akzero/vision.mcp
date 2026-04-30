import Testing
import Foundation
import MCP
@testable import VisionMCP

@Test("ingest_pdf rejects missing file_path")
func ingestPDFMissingFilePath() async throws {
    let tools = IngestTools()

    let result = try await tools.handle(
        .init(name: "ingest_pdf", arguments: [:])
    )

    #expect(try #require(result).isError == true)
}

@Test("ingest_pdf rejects non-existent file")
func ingestPDFFileNotFound() async throws {
    let tools = IngestTools()

    let result = try await tools.handle(
        .init(name: "ingest_pdf", arguments: ["file_path": .string("/nonexistent/file.pdf")])
    )

    #expect(try #require(result).isError == true)
}

@Test("ingest_image rejects non-image file extension")
func ingestImageRejectsPDF() async throws {
    let tools = IngestTools()

    let result = try await tools.handle(
        .init(name: "ingest_image", arguments: ["file_path": .string("/tmp/test.pdf")])
    )

    #expect(try #require(result).isError == true)
}

@Test("ingest_image rejects missing file_path")
func ingestImageMissingFilePath() async throws {
    let tools = IngestTools()

    let result = try await tools.handle(
        .init(name: "ingest_image", arguments: [:])
    )

    #expect(try #require(result).isError == true)
}

@Test("FileType detects supported image extensions")
func fileTypeDetection() {
    #expect(FileType.from(extension: "pdf") == .pdf)
    #expect(FileType.from(extension: "png") == .image)
    #expect(FileType.from(extension: "jpg") == .image)
    #expect(FileType.from(extension: "jpeg") == .image)
    #expect(FileType.from(extension: "heic") == .image)
    #expect(FileType.from(extension: "txt") == nil)
    #expect(FileType.from(extension: "doc") == nil)
}