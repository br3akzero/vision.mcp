import MCP

struct ToolRegistry {
    let server: Server
    let db: DatabaseManager

    func registerAll() async {
        let ingestTools = IngestTools(db: db)

        await server.withMethodHandler(ListTools.self) { _ in
            return .init(tools: ingestTools.tools)
        }

        await server.withMethodHandler(CallTool.self) { params in
            if let result = try await ingestTools.handle(params) {
                return result
            }
            return .init(
                content: [.text(text: "Unknown tool: \(params.name)")],
                isError: true
            )
        }
    }
}
