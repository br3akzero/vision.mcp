import Foundation
import MCP

let storage = StorageManager()

let server = Server(
	name: "VisionMCP",
	version: "1.0.0",
	capabilities: .init(
		tools: .init(listChanged: true)
	)
)

let registry = ToolRegistry(server: server, storage: storage)
await registry.registerAll()

let transport = StdioTransport()
try await server.start(transport: transport)

await server.waitUntilCompleted()