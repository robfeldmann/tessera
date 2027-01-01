// swift-tools-version: 6.3

import PackageDescription

// A package of its own, so that an app that depends on Tessera never resolves it or the
// benchmark library. It reads only public API, and so measures what an app gets.
let package = Package(
  name: "tessera-benchmarks",
  platforms: [
    .macOS(.v26)
  ],
  dependencies: [
    .package(url: "https://github.com/ordo-one/benchmark", from: "1.47.1"),
    .package(name: "tessera", path: ".."),
  ],
  targets: [
    .target(
      name: "Workloads",
      dependencies: [
        .product(name: "Tessera", package: "tessera"),
        .product(name: "TesseraTerminal", package: "tessera"),
        .product(name: "TesseraTerminalInMemory", package: "tessera"),
      ],
      path: "Workloads"
    ),
    .executableTarget(
      name: "TesseraBenchmarks",
      dependencies: [
        "Workloads",
        .product(name: "Benchmark", package: "benchmark"),
      ],
      // The benchmark plugin finds only the targets in a folder of this name.
      path: "Benchmarks/TesseraBenchmarks",
      plugins: [
        .plugin(name: "BenchmarkPlugin", package: "benchmark")
      ]
    ),
    .executableTarget(
      name: "tessera-count", dependencies: ["Workloads"], path: "Tools/Count"),
  ],
  swiftLanguageModes: [.v6]
)
