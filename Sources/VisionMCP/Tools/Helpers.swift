import MCP

func schema(_ properties: [String: Value]) -> Value {
    .object(["type": .string("object"), "properties": .object(properties)])
}

func stringArg(_ args: [String: Value], _ key: String) -> String? {
    if case .string(let v) = args[key] { v } else { nil }
}

func intArg(_ args: [String: Value], _ key: String) -> Int64? {
    if case .int(let v) = args[key] { Int64(v) }
    else if case .double(let v) = args[key] { Int64(v) }
    else if case .string(let v) = args[key] { Int64(v) }
    else { nil }
}

func doubleArg(_ args: [String: Value], _ key: String) -> Double? {
    if case .double(let v) = args[key] { v }
    else if case .int(let v) = args[key] { Double(v) }
    else if case .string(let v) = args[key] { Double(v) }
    else { nil }
}

func boolArg(_ args: [String: Value], _ key: String) -> Bool? {
    if case .bool(let v) = args[key] { v } else { nil }
}
