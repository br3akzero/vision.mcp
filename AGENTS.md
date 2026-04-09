# AGENTS.md

VisionMCP is a standalone MCP server that provides on-device Vision Framework access for PDF ingestion. It extracts text from PDFs using PDFKit + Vision OCR, reconciles sources, chunks text, and stores results in a SQLite database via GRDB.

## Build, Run, Test

### Build

Use the `/swift-build` skill. It outputs structured logs to `Agents/Builds/`.

```
/swift-build          # debug (default)
/swift-build release  # release
```

### Run

```bash
swift run VisionMCP --init          # initialize database at ./Data/visionmcp.sqlite
swift run VisionMCP                 # start MCP server over stdio
```

The database must be initialized with `--init` before the server can start.

### Test

Use the `/swift-test` skill. It outputs structured logs to `Agents/Tests/`.

```
/swift-test                    # run all tests
/swift-test PDFTests           # run a single test suite
/swift-test reconcilerBothEmpty  # run a single test by name
```

Tests use Swift Testing (`import Testing`, `@Test`, `#expect`) -- not XCTest.

### After changes

Always use `/swift-build` after modifying source. Use `/swift-test` after modifying tests or service/database logic.

## MCP Integration

The server is registered in `opencode.json` at the project root. After building, restart opencode to pick up the server. Tools available to the LLM:

- `ingest_document` -- ingests a PDF by file path, returns document ID + status
- `get_document_text` -- retrieves raw text and chunks for a document by ID

## Code Style

### Imports

Alphabetical, one per line. System frameworks first, then third-party, then `@testable`.

```swift
import CryptoKit
import Foundation
import GRDB

@testable import VisionMCP
```

### Formatting

- Tabs for indentation (not spaces)
- Trailing commas in multi-line collections
- Opening brace on same line
- `// MARK: - Section Name` to separate sections in extensions

### Types

- Structs by default. `final class` only when reference semantics needed (e.g., `DatabaseManager`)
- All types `Sendable` -- Swift 6 strict concurrency
- GRDB models: `Cododable, FetchableRecord, MutablePersistableRecord, Sendable`
- `public` only on types used cross-module in the Swift package (PDFParser, TextReconciler, TextChunker)

### Naming

- Types: `UpperCamelCase`
- Functions/properties: `lowerCamelCase`
- Database columns: `snake_case` in schema, auto-converted to `camelCase` via `databaseColumnDecodingStrategy`
- MCP tool names: `snake_case` (e.g., `ingest_document`, `get_document_text`)

### Database

- All models use `databaseColumnDecodingStrategy = .convertFromSnakeCase`
- Primary keys: `Int64?` with `didInsert(_ inserted: InsertionSuccess)` for auto-increment
- Timestamps: `String` stored as ISO 8601 via `ISO8601DateFormatter()`
- Migrations in `DatabaseManager+Migration.swift` as `DatabaseMigrator`

### Error handling

- Tool handlers return `CallTool.Result` with `isError: true` for user-facing errors
- Service layer throws and callers catch
- Non-critical failures use `try?` (e.g., status update after ingestion failure)

### Async

- `DatabaseQueue.read/write` closures use `await` in test context (Sendable)
- Service methods are `async throws`
- Tool handlers are `async throws`

### Testing

- Swift Testing framework: `import Testing`, `@Test("description")`, `#expect`
- Test helpers in `TestHelpers.swift` are module-level free functions (not in a class)
- Use `MockExtractor` (conforming to `DocumentExtractor`) for service-level tests
- Use in-memory `DatabaseManager()` via `makeDB()` for all DB tests
- `CallTool.Result` content uses `.text(text:)` (3-parameter variant) for match in tests

### MCP tool pattern

1. Define tool schema in `var tools: [Tool]` using `schema()` and `.object()` helpers
2. Route in `handle(_ params:)` via switch on `params.name`
3. Extract arguments with `stringArg()`, `intArg()` helpers
4. Return `CallTool.Result` with JSON-serialized response or error message
