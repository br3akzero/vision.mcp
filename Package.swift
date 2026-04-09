// swift-tools-version: 6.3

import PackageDescription

	let package = Package(
	name: "VisionMCP",
	platforms: [
		.macOS(.v26)
	],
	dependencies: [
		.package(
			url: "https://github.com/modelcontextprotocol/swift-sdk.git",
			from: "0.11.0"
		),
		.package(
			url: "https://github.com/groue/GRDB.swift.git",
			from: "7.10.0"
		),
	],
	targets: [
		.executableTarget(
			name: "VisionMCP",
			dependencies: [
				.product(name: "MCP", package: "swift-sdk"),
				.product(name: "GRDB", package: "GRDB.swift"),
			]
		),
		.testTarget(
			name: "VisionMCPTests",
			dependencies: ["VisionMCP"]
		),
	],
	swiftLanguageModes: [.v6]
)
