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
	],
	targets: [
		.executableTarget(
			name: "VisionMCP",
			dependencies: [
				.product(name: "MCP", package: "swift-sdk"),
			]
		),
		.testTarget(
			name: "VisionMCPTests",
			dependencies: ["VisionMCP"]
		),
	],
	swiftLanguageModes: [.v6]
)