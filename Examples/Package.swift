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

let TesseraTerminal: Target.Dependency = .product(
  name: "TesseraTerminal",
  package: "tessera"
)

// MARK: - 🚛 Forward Module Declarations

let ANSIEncoderDemo: Target.Dependency = .byName(name: "ANSIEncoderDemo")
let DemoSupport: Target.Dependency = .byName(name: "DemoSupport")
let ExampleSupport: Target.Dependency = .byName(name: "ExampleSupport")
let HelloTessera: Target.Dependency = .byName(name: "HelloTessera")
let InputInspector: Target.Dependency = .byName(name: "InputInspector")
let KindCatalogue: Target.Dependency = .byName(name: "KindCatalogue")
let LifecycleModesDemo: Target.Dependency = .byName(name: "LifecycleModesDemo")
let LiveLog: Target.Dependency = .byName(name: "LiveLog")
let Phase3ProtocolsDemo: Target.Dependency = .byName(name: "Phase3ProtocolsDemo")
let Phase3ProtocolsDemoSupport: Target.Dependency = .byName(
  name: "Phase3ProtocolsDemoSupport"
)
let ProgramHost: Target.Dependency = .byName(name: "ProgramHost")
let RendererDemo: Target.Dependency = .byName(name: "RendererDemo")
let ReplayBench: Target.Dependency = .byName(name: "ReplayBench")
let SecondDraft: Target.Dependency = .byName(name: "SecondDraft")
let TesseraDev: Target.Dependency = .byName(name: "TesseraDev")

let AllTesseraExampleTargetNames: Set<String> = [
  "ANSIEncoderDemo",
  "DemoSupport",
  "ExampleSupport",
  "HelloTessera",
  "InputInspector",
  "KindCatalogue",
  "LifecycleModesDemo",
  "LiveLog",
  "Phase3ProtocolsDemo",
  "Phase3ProtocolsDemoSupport",
  "ProgramHost",
  "RendererDemo",
  "ReplayBench",
  "ScriptedProgram",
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
      KindCatalogue,
      LiveLog,
      ProgramHost,
      ReplayBench,
      Tessera,
      TesseraHarness,
    ]
  ),
  .testTarget(
    name: "DemoSupportTests",
    dependencies: [
      CustomDump,
      DemoSupport,
      InlineSnapshotTesting,
      KindCatalogue,
      SnapshotTesting,
      SnapshotTestingCustomDump,
      Tessera,
      TesseraHarness,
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

// MARK: KindCatalogue

package.targets.append(contentsOf: [
  .target(
    name: "KindCatalogue",
    dependencies: [
      Tessera
    ]
  ),
  .testTarget(
    name: "KindCatalogueTests",
    dependencies: [
      CustomDump,
      DemoSupport,
      KindCatalogue,
      Tessera,
      TesseraHarness,
    ]
  ),
])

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

// MARK: LiveLog

package.targets.append(contentsOf: [
  .target(
    name: "LiveLog",
    dependencies: [
      Tessera
    ]
  ),
  .testTarget(
    name: "LiveLogTests",
    dependencies: [
      CustomDump,
      InlineSnapshotTesting,
      LiveLog,
      SnapshotTesting,
    ]
  ),
])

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

// MARK: ProgramHost

package.targets.append(contentsOf: [
  .target(
    name: "ProgramHost",
    dependencies: [
      ReplayBench,
      TernWire,
      Tessera,
    ]
  ),
  // The program the tests run in the host's pty: it plays a recording and says what comes back.
  .executableTarget(
    name: "ScriptedProgram",
    dependencies: [
      TernWire
    ],
    path: "Tests/ScriptedProgram"
  ),
  .testTarget(
    name: "ProgramHostTests",
    dependencies: [
      CustomDump,
      ProgramHost,
      ReplayBench,
      TernWire,
      Tessera,
      TesseraDev,
      .byName(name: "ScriptedProgram"),
    ],
    exclude: ["Recordings"]
  ),
])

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

// MARK: ReplayBench

package.targets.append(contentsOf: [
  .target(
    name: "ReplayBench",
    dependencies: [
      Tessera,
      TernWire,
      TesseraHarness,
    ]
  ),
  .testTarget(
    name: "ReplayBenchTests",
    dependencies: [
      CustomDump,
      DemoSupport,
      InlineSnapshotTesting,
      ReplayBench,
      SnapshotTesting,
      SnapshotTestingCustomDump,
      TernWire,
      Tessera,
      TesseraHarness,
    ],
    exclude: ["Recordings"]
  ),
])

// MARK: SecondDraft

package.targets.append(contentsOf: [
  .target(name: "SecondDraft"),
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
