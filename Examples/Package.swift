// swift-tools-version: 6.3

// swift-format-ignore-file: AlwaysUseLowerCamelCase

import PackageDescription

// MARK: - 📦 Manifest

let package = Package(
  name: "tessera-examples",
  platforms: [
    .macOS(.v26)
  ],
  products: [],  // see Products & Targets below
  dependencies: [],  // see Dependencies below
  targets: [],  // see Products & Targets below
  swiftLanguageModes: [.v6]
)

// MARK: - ⤵️ Dependencies

// MARK: CustomDump

package.dependencies.append(
  .package(
    url: "https://github.com/pointfreeco/swift-custom-dump",
    from: "1.0.0"
  )
)

let CustomDump: Target.Dependency = .product(
  name: "CustomDump",
  package: "swift-custom-dump"
)

// MARK: IssueReporting

package.dependencies.append(
  .package(
    url: "https://github.com/pointfreeco/xctest-dynamic-overlay",
    from: "1.4.0"
  )
)

// For the test targets alone: see Issue Reporting in Tests below.
let IssueReportingTestSupport: Target.Dependency = .product(
  name: "IssueReportingTestSupport",
  package: "xctest-dynamic-overlay",
  condition: .when(platforms: [.linux, .windows])
)

// MARK: SnapshotTesting

package.dependencies.append(
  .package(
    url: "https://github.com/pointfreeco/swift-snapshot-testing",
    exact: "1.19.7"
  )
)

let InlineSnapshotTesting: Target.Dependency = .product(
  name: "InlineSnapshotTesting",
  package: "swift-snapshot-testing"
)

let SnapshotTesting: Target.Dependency = .product(
  name: "SnapshotTesting",
  package: "swift-snapshot-testing"
)

let SnapshotTestingCustomDump: Target.Dependency = .product(
  name: "SnapshotTestingCustomDump",
  package: "swift-snapshot-testing"
)

// MARK: TernSDK

package.dependencies.append(
  .package(
    url: "https://github.com/robfeldmann/swift-tern-sdk",
    exact: "0.6.0"
  )
)

let TernWire: Target.Dependency = .product(
  name: "TernWire",
  package: "swift-tern-sdk"
)

// MARK: Tessera

package.dependencies.append(
  .package(name: "tessera", path: "..")
)

let Tessera: Target.Dependency = .product(
  name: "Tessera",
  package: "tessera"
)

let TesseraHarness: Target.Dependency = .product(
  name: "TesseraHarness",
  package: "tessera"
)

let TesseraLocales: Target.Dependency = .product(
  name: "TesseraLocales",
  package: "tessera"
)

let TesseraTerminal: Target.Dependency = .product(
  name: "TesseraTerminal",
  package: "tessera"
)

// The kind catalogue and the replay bench are compiled by the library's package, from the
// sources in this one: they use names only that package can see.
let _KindCatalogue: Target.Dependency = .product(
  name: "_KindCatalogue",
  package: "tessera"
)

let _ReplayBench: Target.Dependency = .product(
  name: "_ReplayBench",
  package: "tessera"
)

// MARK: - 🚛 Forward Module Declarations

let ANSIEncoderDemo: Target.Dependency = .byName(name: "ANSIEncoderDemo")
let DemoSupport: Target.Dependency = .byName(name: "DemoSupport")
let ExampleSupport: Target.Dependency = .byName(name: "ExampleSupport")
let HelloTessera: Target.Dependency = .byName(name: "HelloTessera")
let InputInspector: Target.Dependency = .byName(name: "InputInspector")
let LifecycleModesDemo: Target.Dependency = .byName(name: "LifecycleModesDemo")
let Phase3ProtocolsDemo: Target.Dependency = .byName(name: "Phase3ProtocolsDemo")
let Phase3ProtocolsDemoSupport: Target.Dependency = .byName(
  name: "Phase3ProtocolsDemoSupport"
)
let RendererDemo: Target.Dependency = .byName(name: "RendererDemo")
let SecondDraft: Target.Dependency = .byName(name: "SecondDraft")
let TesseraDev: Target.Dependency = .byName(name: "TesseraDev")

let AllTesseraExampleTargetNames: Set<String> = [
  "ANSIEncoderDemo",
  "DemoSupport",
  "ExampleSupport",
  "HelloTessera",
  "InputInspector",
  "LifecycleModesDemo",
  "Phase3ProtocolsDemo",
  "Phase3ProtocolsDemoSupport",
  "RendererDemo",
  "SecondDraft",
  "TesseraDev",
]

// MARK: - 🎯 Products & Targets

// MARK: ANSIEncoderDemo

package.products.append(
  .executable(name: "ANSIEncoderDemo", targets: ["ANSIEncoderDemo"]))

package.targets.append(
  .executableTarget(
    name: "ANSIEncoderDemo",
    dependencies: [
      TesseraTerminal
    ]
  )
)

// MARK: DemoSupport

package.targets.append(contentsOf: [
  .target(
    name: "DemoSupport",
    dependencies: [
      SecondDraft,
      Tessera,
      TesseraHarness,
      TesseraLocales,
      _KindCatalogue,
      _ReplayBench,
    ]
  ),
  .testTarget(
    name: "DemoSupportTests",
    dependencies: [
      CustomDump,
      DemoSupport,
      InlineSnapshotTesting,
      SnapshotTesting,
      SnapshotTestingCustomDump,
      Tessera,
      TesseraHarness,
      _KindCatalogue,
    ]
  ),
])

// MARK: ExampleSupport

package.targets.append(
  .target(name: "ExampleSupport")
)

// MARK: HelloTessera

package.products.append(.executable(name: "HelloTessera", targets: ["HelloTessera"]))

package.targets.append(
  .executableTarget(
    name: "HelloTessera",
    dependencies: [
      ExampleSupport,
      TesseraTerminal,
    ]
  )
)

// MARK: InputInspector

package.products.append(.executable(name: "InputInspector", targets: ["InputInspector"]))

package.targets.append(
  .executableTarget(
    name: "InputInspector",
    dependencies: [
      ExampleSupport,
      TesseraTerminal,
    ]
  )
)

// MARK: KindCatalogueTests

package.targets.append(
  .testTarget(
    name: "KindCatalogueTests",
    dependencies: [
      CustomDump,
      DemoSupport,
      Tessera,
      TesseraHarness,
      _KindCatalogue,
    ]
  )
)

// MARK: LifecycleModesDemo

package.products.append(
  .executable(name: "LifecycleModesDemo", targets: ["LifecycleModesDemo"])
)

package.targets.append(
  .executableTarget(
    name: "LifecycleModesDemo",
    dependencies: [
      ExampleSupport,
      TesseraTerminal,
    ]
  )
)

// MARK: Phase3ProtocolsDemo

package.products.append(
  .executable(name: "Phase3ProtocolsDemo", targets: ["Phase3ProtocolsDemo"])
)

package.targets.append(
  .executableTarget(
    name: "Phase3ProtocolsDemo",
    dependencies: [
      ExampleSupport,
      Phase3ProtocolsDemoSupport,
      TesseraTerminal,
    ]
  )
)

// MARK: Phase3ProtocolsDemoSupport

package.targets.append(
  .target(
    name: "Phase3ProtocolsDemoSupport",
    dependencies: [
      TesseraTerminal
    ]
  )
)

package.targets.append(
  .testTarget(
    name: "Phase3ProtocolsDemoSupportTests",
    dependencies: [
      Phase3ProtocolsDemoSupport,
      TesseraTerminal,
    ]
  )
)

// MARK: RendererDemo

package.products.append(.executable(name: "RendererDemo", targets: ["RendererDemo"]))

package.targets.append(
  .executableTarget(
    name: "RendererDemo",
    dependencies: [
      ExampleSupport,
      TesseraTerminal,
    ]
  )
)

// MARK: ReplayBenchTests

package.targets.append(
  .testTarget(
    name: "ReplayBenchTests",
    dependencies: [
      CustomDump,
      DemoSupport,
      InlineSnapshotTesting,
      SnapshotTesting,
      SnapshotTestingCustomDump,
      TernWire,
      Tessera,
      TesseraHarness,
      _ReplayBench,
    ],
    exclude: ["Recordings"]
  )
)

// MARK: SecondDraft

package.targets.append(contentsOf: [
  .target(
    name: "SecondDraft",
    dependencies: [
      Tessera
    ]
  ),
  .testTarget(
    name: "SecondDraftTests",
    dependencies: [
      CustomDump,
      SecondDraft,
    ]
  ),
])

// MARK: TesseraDev

package.products.append(.executable(name: "tessera", targets: ["TesseraDev"]))

package.targets.append(
  .executableTarget(
    name: "TesseraDev",
    dependencies: [
      DemoSupport,
      TesseraHarness,
    ]
  )
)

// MARK: - ⚙️ Shared Swift Settings

for target in package.targets {
  guard AllTesseraExampleTargetNames.contains(target.name) else {
    continue
  }
  var settings = target.swiftSettings ?? []
  settings.append(contentsOf: [
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("ForwardFromBuilder"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableExperimentalFeature("Lifetimes"),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
  ])
  target.swiftSettings = settings
}

// MARK: - 🧪 Issue Reporting in Tests

// On Linux and Windows, `reportIssue`, and so `expectNoDifference` and the other
// CustomDump assertions, fails a Swift Testing test only when the test bundle links
// IssueReportingTestSupport. Without it the issue is printed and the test passes. macOS
// needs no link in a debug build, and linking there draws deployment target warnings.
for target in package.targets where target.type == .test {
  target.dependencies.append(IssueReportingTestSupport)
}

// MARK: - 🚨 Warnings as Errors

// CI's jobs that compile the examples set TESSERA_WARNINGS_AS_ERRORS=1, so a Swift warning
// in any target here, tests included, fails them; without the variable a build only warns
// (CONTRIBUTING.md).
if Context.environment["TESSERA_WARNINGS_AS_ERRORS"] == "1" {
  for target in package.targets {
    target.swiftSettings = (target.swiftSettings ?? []) + [.treatAllWarnings(as: .error)]
  }
}

// MARK: - 🧱 Main Thread Stack on Windows

// A view graph reconciles one nesting level per pair of stack frames, and a debug build's
// frames hold the generic view values they pass down, so a demo as deep as the deploy
// dashboard needs more than a megabyte of the main thread's stack, where the main actor
// runs. Windows reserves one megabyte for it unless the executable asks for more; macOS and
// Linux give it eight, which every executable and test bundle here asks for too.
for target in package.targets where target.type == .executable || target.type == .test {
  var settings = target.linkerSettings ?? []
  settings.append(
    .unsafeFlags(["-Xlinker", "/STACK:8388608"], .when(platforms: [.windows]))
  )
  target.linkerSettings = settings
}
