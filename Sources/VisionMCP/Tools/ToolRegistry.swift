import MCP

struct ToolRegistry {
	let server: Server
	let storage: StorageManager

	func registerAll() async {
		let ingestTools = IngestTools(storage: storage)

		await server.withMethodHandler(ListTools.self) { _ in
			return .init(tools: ingestTools.tools)
		}

		await server.withMethodHandler(CallTool.self) { params in
			if let result = try await ingestTools.handle(params) {
				return result
			}
			return .init(
				content: [.text("Unknown tool: \(params.name)")],
				isError: true
			)
		}
	}
}