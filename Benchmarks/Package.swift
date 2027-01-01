// swift-tools-version: 6.3

import PackageDescription

// A package of its own, so that an app that depends on Tessera never resolves it. It reads
// only public API, and so measures what an app gets.
let package = Package(
  name: "tessera-benchmarks",
  platforms: [
    .macOS(.v26)
  ],
  products: [
    .executable(name: "tessera-benchmarks", targets: ["TesseraBenchmarks"])
  ],
  dependencies: [
    .package(name: "tessera", path: "..")
  ],
  targets: [
    .executableTarget(
      name: "TesseraBenchmarks",
      dependencies: [
        .product(name: "Tessera", package: "tessera"),
        .product(name: "TesseraTerminal", package: "tessera"),
        .product(name: "TesseraTerminalInMemory", package: "tessera"),
      ]
    )
  ],
  swiftLanguageModes: [.v6]
)
