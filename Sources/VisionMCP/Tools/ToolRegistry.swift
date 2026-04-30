import MCP

struct ToolRegistry {
	let server: Server

	func registerAll() async {
		let ingestTools = IngestTools()

		await server.withMethodHandler(ListTools.self) { _ in
			return .init(tools: ingestTools.tools)
		}

		await server.withMethodHandler(CallTool.self) { params in
			if let result = try await ingestTools.handle(params) {
				return result
			}
			return .init(
				content: [.text(text: "Unknown tool: \(params.name)", annotations: nil, _meta: nil)],
				isError: true
			)
		}
	}
}