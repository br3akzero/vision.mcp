import Foundation
import MCP

let version = "3.0.0"

if CommandLine.arguments.contains("--version") {
	print("VisionMCP \(version)")
	exit(0)
}

let server = Server(
	name: "VisionMCP",
	version: version,
	capabilities: .init(
		tools: .init(listChanged: true)
	)
)

let registry = ToolRegistry(server: server)
await registry.registerAll()

let transport = StdioTransport()
try await server.start(transport: transport)

await server.waitUntilCompleted()
