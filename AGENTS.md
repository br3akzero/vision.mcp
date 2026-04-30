# AGENTS.md

VisionMCP is a standalone MCP server that provides on-device Vision Framework access for PDF and image ingestion. It uses Vision OCR exclusively for text extraction (no PDFKit text extraction). PDFKit is used only to render PDF pages to images for OCR. The server is read-only -- it extracts and returns data with no persistence.

## Build, Run, Test

### Build

Use the `/swift-build` skill. It outputs structured logs to `Agents/Builds/`.

```
/swift-build          # debug (default)
/swift-build release  # release
```

### Run

```bash
swift run VisionMCP                 # start MCP server over stdio
```

The server starts immediately with no setup required. It is read-only -- no database, no persistence.

### Test

Use the `/swift-test` skill. It outputs structured logs to `Agents/Tests/`.

```
/swift-test                    # run all tests
/swift-test PDFTests           # run a single test suite
/swift-test chunkerOverlap     # run a single test by name
```

Tests use Swift Testing (`import Testing`, `@Test`, `#expect`) -- not XCTest.

### After changes

Always use `/swift-build` after modifying source. Use `/swift-test` after modifying tests or service logic.

## Architecture

Two independent parsers, each producing `[PageExtraction]`:

- `PDFParser` -- renders PDF pages to CGImages via PDFKit, runs `RecognizeDocumentsRequest` (macOS 26 Vision API) for structured document OCR
- `ImageParser` -- loads image via `CGImageSource`, runs `VNRecognizeTextRequest` for text OCR

`IngestService` has two methods: `ingestPDF(filePath:)` and `ingestImage(filePath:)`. Each creates the appropriate parser, runs extraction, computes hash, chunks text, returns `IngestResult`.

`IngestTools` routes MCP tool calls directly: `ingest_pdf` -> `IngestService.ingestPDF`, `ingest_image` -> `IngestService.ingestImage`.

No shared protocol, no factory, no reconciliation. Single OCR source per parser.

## MCP Integration

The server is registered in `opencode.json` at the project root. After building, restart opencode to pick up the server. Tools available to the LLM:

- `ingest_pdf` -- ingests a PDF by file path, returns extracted text, chunks, and metadata
- `ingest_image` -- ingests an image by file path, returns OCR-extracted text and metadata

## Code Style

### Imports

Alphabetical, one per line. System frameworks first, then third-party, then `@testable`.

```swift
import CryptoKit
import Foundation

@testable import VisionMCP
```

### Formatting

- Tabs for indentation (not spaces)
- Trailing commas in multi-line collections
- Opening brace on same line
- `// MARK: - Section Name` to separate sections in extensions

### Types

- Structs by default. `final class` only when reference semantics needed
- All types `Sendable` -- Swift 6 strict concurrency
- `public` only on types used cross-module in the Swift package (PDFParser, ImageParser, TextChunker, PageExtraction)

### Naming

- Types: `UpperCamelCase`
- Functions/properties: `lowerCamelCase`
- MCP tool names: `snake_case` (e.g., `ingest_pdf`, `ingest_image`)

### Error handling

- Tool handlers return `CallTool.Result` with `isError: true` for user-facing errors
- Service layer throws and callers catch
- Non-critical failures use `try?`

### Async

- Service methods are `async throws`
- Tool handlers are `async throws`
- `PDFDocumentActor` wraps `PDFDocument` for Sendable safety

### Testing

- Swift Testing framework: `import Testing`, `@Test("description")`, `#expect`
- Test helpers in `TestHelpers.swift` are module-level free functions (not in a class)
- `CallTool.Result` content uses `.text(text:annotations:_meta:)` (3-parameter variant)

### MCP tool pattern

1. Define tool schema in `var tools: [Tool]` using `schema()` and `.object()` helpers
2. Route in `handle(_ params:)` via switch on `params.name`
3. Extract arguments with `stringArg()`, `intArg()` helpers
4. Return `CallTool.Result` with JSON-serialized response or error message
