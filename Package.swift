// swift-tools-version: 6.3

// swift-format-ignore-file: AlwaysUseLowerCamelCase

import Foundation
import PackageDescription

// MARK: - 📦 Manifest

let package = Package(
  name: "tessera",
  platforms: [
    .macOS(.v26)
  ],
  products: [],  // see Products & Targets below
  dependencies: [],  // see Dependencies below
  targets: [],  // see Products & Targets below
  swiftLanguageModes: [.v6]
)

// MARK: - ⤵️ Dependencies

// MARK: ArgumentParser

package.dependencies.append(
  .package(
    url: "https://github.com/apple/swift-argument-parser",
    from: "1.8.2"
  )
)

let ArgumentParser: Target.Dependency = .product(
  name: "ArgumentParser",
  package: "swift-argument-parser"
)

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

// MARK: DisplayWidth

package.dependencies.append(
  .package(
    url: "https://github.com/ainame/swift-displaywidth",
    from: "0.1.0"
  )
)

let DisplayWidth: Target.Dependency = .product(
  name: "DisplayWidth",
  package: "swift-displaywidth"
)

// MARK: DocC

#if !os(Windows)
  package.dependencies.append(
    .package(
      url: "https://github.com/apple/swift-docc-plugin",
      from: "1.0.0"
    )
  )
#endif

// MARK: IssueReporting

package.dependencies.append(
  .package(
    url: "https://github.com/pointfreeco/xctest-dynamic-overlay",
    from: "1.4.0"
  )
)

let IssueReporting: Target.Dependency = .product(
  name: "IssueReporting",
  package: "xctest-dynamic-overlay"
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

// MARK: SystemPackage

package.dependencies.append(
  .package(
    url: "https://github.com/apple/swift-system",
    from: "1.0.0"
  )
)

let SystemPackage: Target.Dependency = .product(
  name: "SystemPackage",
  package: "swift-system"
)

// MARK: Tern

// swift-tern-sdk at one tag: a recording and the emitter read one `TernWire`, so the pin
// moves by hand.
package.dependencies.append(
  .package(
    url: "https://github.com/robfeldmann/swift-tern-sdk",
    exact: "0.6.0"
  )
)

let TernCore: Target.Dependency = .product(
  name: "TernCore",
  package: "swift-tern-sdk"
)

let TernWire: Target.Dependency = .product(
  name: "TernWire",
  package: "swift-tern-sdk"
)

// MARK: - 🚛 Forward Module Declarations

let CGhosttyVT: Target.Dependency = .byName(name: "CGhosttyVT")
let CTesseraTerminalPlatform: Target.Dependency = .byName(
  name: "CTesseraTerminalPlatform"
)
let Tessera: Target.Dependency = .byName(name: "Tessera")
let TesseraCore: Target.Dependency = .byName(name: "TesseraCore")
let TesseraHarness: Target.Dependency = .byName(name: "TesseraHarness")
let TesseraLayout: Target.Dependency = .byName(name: "TesseraLayout")
let TesseraLocales: Target.Dependency = .byName(name: "TesseraLocales")
let TesseraRuntime: Target.Dependency = .byName(name: "TesseraRuntime")
let TesseraTerminal: Target.Dependency = .byName(name: "TesseraTerminal")
let TesseraTerminalANSI: Target.Dependency = .byName(name: "TesseraTerminalANSI")
let TesseraTerminalBuffer: Target.Dependency = .byName(name: "TesseraTerminalBuffer")
let TesseraTerminalCore: Target.Dependency = .byName(name: "TesseraTerminalCore")
let TesseraTerminalInMemory: Target.Dependency = .byName(
  name: "TesseraTerminalInMemory"
)
let TesseraTerminalInput: Target.Dependency = .byName(name: "TesseraTerminalInput")
let TesseraTerminalIO: Target.Dependency = .byName(name: "TesseraTerminalIO")
let TesseraTerminalRendering: Target.Dependency = .byName(
  name: "TesseraTerminalRendering"
)
let TesseraTerminalSnapshotSupport: Target.Dependency = .byName(
  name: "TesseraTerminalSnapshotSupport"
)
let TesseraTerminalTestSupport: Target.Dependency = .byName(
  name: "TesseraTerminalTestSupport"
)
let TesseraTern: Target.Dependency = .byName(name: "TesseraTern")
let TesseraTestSupport: Target.Dependency = .byName(name: "TesseraTestSupport")
let TesseraWidgets: Target.Dependency = .byName(name: "TesseraWidgets")
let _KindCatalogue: Target.Dependency = .byName(name: "_KindCatalogue")
let _ReplayBench: Target.Dependency = .byName(name: "_ReplayBench")

let AllTesseraTargetNames: Set<String> = [
  "TerminalTestProgram",
  "Tessera",
  "TesseraCore",
  "TesseraHarness",
  "TesseraLayout",
  "TesseraLocales",
  "TesseraRuntime",
  "TesseraTerminal",
  "TesseraTerminalANSI",
  "TesseraTerminalBuffer",
  "TesseraTerminalCore",
  "TesseraTerminalInMemory",
  "TesseraTerminalInput",
  "TesseraTerminalIO",
  "TesseraTerminalRendering",
  "TesseraTerminalSnapshotSupport",
  "TesseraTerminalTestSupport",
  "TesseraTern",
  "TesseraTestSupport",
  "TesseraWidgets",
  "_KindCatalogue",
  "_ReplayBench",
]

// MARK: - 🎯 Products & Targets

// MARK: CGhosttyVT

package.targets.append(
  .target(
    name: "CGhosttyVT",
    dependencies: ["GhosttyVTLibrary"],
    path: "Sources/CGhosttyVT",
    publicHeadersPath: "include",
    linkerSettings: [
      // Zig's std library calls ntdll directly, and an artifact bundle cannot declare
      // the system libraries its static library needs.
      .linkedLibrary("ntdll", .when(platforms: [.windows]))
    ]
  )
)

// MARK: CTesseraTerminalPlatform

package.targets.append(
  .target(
    name: "CTesseraTerminalPlatform",
    path: "Sources/CTesseraTerminalPlatform",
    publicHeadersPath: "include"
  )
)

// MARK: GhosttyVTLibrary

// The libghostty-vt release named in scripts/ghostty-vt-version.txt, as an SE-0482
// static-library artifact bundle. .github/workflows/ghostty-vt.yml packs it and publishes
// it as the ghostty-vt-<version> prerelease, or ghostty-vt-<version>-r<N> when a version's
// bundle is republished (a published zip never changes). After a version bump,
// TESSERA_GHOSTTY_VT_BUNDLE=local selects the bundle that
// scripts/package-libghostty-vt-bundle.sh writes until the new release exists; see
// docs/guides/updating-ghostty-vt.md.

if ProcessInfo.processInfo.environment["TESSERA_GHOSTTY_VT_BUNDLE"] == "local" {
  package.targets.append(
    .binaryTarget(
      name: "GhosttyVTLibrary",
      path: ".build/ghostty-vt/GhosttyVTLibrary.artifactbundle"
    )
  )
} else {
  package.targets.append(
    .binaryTarget(
      name: "GhosttyVTLibrary",
      url:
        "https://github.com/robfeldmann/tessera/releases/download/ghostty-vt-1.1.0/GhosttyVTLibrary.artifactbundle.zip",
      checksum: "ef81cba8798369e2fc86381026a59ccc760dcb32a17ef643928920ce1f994929"
    )
  )
}

// MARK: Tessera

// The product lists every module that `import Tessera` gives. SwiftPM compiles a sample in
// `Snippets/` again only when a module of a library product changes, so a sample would link
// against the old form of a module that is missing here.
package.products.append(
  .library(
    name: "Tessera",
    targets: [
      "Tessera",
      "TesseraCore",
      "TesseraLayout",
      "TesseraRuntime",
      "TesseraTerminal",
      "TesseraTerminalANSI",
      "TesseraTerminalBuffer",
      "TesseraTerminalCore",
      "TesseraTerminalInput",
      "TesseraTerminalIO",
      "TesseraTerminalRendering",
      "TesseraWidgets",
    ]
  )
)

package.targets.append(
  .target(
    name: "Tessera",
    dependencies: [
      TesseraCore,
      TesseraLayout,
      TesseraRuntime,
      TesseraTerminal,
      TesseraWidgets,
    ]
  )
)

// MARK: TesseraArchitectureTests

package.targets.append(
  .testTarget(name: "TesseraArchitectureTests", dependencies: [CustomDump])
)

// MARK: TesseraCore

package.targets.append(contentsOf: [
  .target(
    name: "TesseraCore",
    dependencies: [
      TesseraTerminalANSI,
      TesseraTerminalBuffer,
      TesseraTerminalCore,
      TesseraTerminalInput,
    ]
  ),
  .testTarget(
    name: "TesseraCoreTests",
    dependencies: [
      CustomDump,
      InlineSnapshotTesting,
      TesseraCore,
      TesseraTerminalANSI,
      TesseraTerminalBuffer,
      TesseraTerminalCore,
      TesseraTerminalInput,
      TesseraTestSupport,
    ]
  ),
])

// MARK: TesseraHarness

package.products.append(.library(name: "TesseraHarness", targets: ["TesseraHarness"]))

package.targets.append(contentsOf: [
  .target(
    name: "TesseraHarness",
    dependencies: [
      ArgumentParser,
      TesseraCore,
      TesseraRuntime,
      TesseraTerminal,
      TesseraTerminalANSI,
      TesseraTerminalBuffer,
      TesseraTerminalCore,
      TesseraTerminalInMemory,
      TesseraTerminalInput,
      TesseraTerminalSnapshotSupport,
    ]
  ),
  .testTarget(
    name: "TesseraHarnessTests",
    dependencies: [
      CustomDump,
      InlineSnapshotTesting,
      SnapshotTesting,
      SnapshotTestingCustomDump,
      TesseraCore,
      TesseraHarness,
      TesseraLayout,
      TesseraRuntime,
      TesseraTerminal,
      TesseraTerminalANSI,
      TesseraTerminalCore,
      TesseraTerminalIO,
      TesseraTerminalInMemory,
      TesseraTerminalInput,
      TesseraTerminalSnapshotSupport,
      TesseraTerminalTestSupport,
      TesseraWidgets,
    ],
    exclude: ["Scenarios"]
  ),
  // The program the harness's tests run as a shell's job. It is no dependency of theirs:
  // they start it from beside their own binary, where building the tests puts it too.
  .executableTarget(
    name: "TerminalTestProgram",
    dependencies: [
      TesseraCore,
      TesseraHarness,
      TesseraLayout,
      TesseraRuntime,
      TesseraTerminalCore,
      TesseraTerminalInput,
      TesseraWidgets,
    ],
    path: "Tests/TerminalTestProgram"
  ),
])

// MARK: TesseraLayout

package.targets.append(contentsOf: [
  .target(
    name: "TesseraLayout",
    dependencies: [
      TesseraCore,
      TesseraTerminalANSI,
      TesseraTerminalBuffer,
      TesseraTerminalCore,
    ]
  ),
  .testTarget(
    name: "TesseraLayoutTests",
    dependencies: [
      InlineSnapshotTesting,
      TesseraCore,
      TesseraLayout,
      TesseraTerminalANSI,
      TesseraTerminalBuffer,
      TesseraTerminalCore,
      TesseraTestSupport,
    ]
  ),
])

// MARK: TesseraLocales

package.products.append(.library(name: "TesseraLocales", targets: ["TesseraLocales"]))

package.targets.append(contentsOf: [
  .target(
    name: "TesseraLocales",
    dependencies: [
      TesseraCore,
      TesseraWidgets,
    ]
  ),
  .testTarget(
    name: "TesseraLocalesTests",
    dependencies: [
      CustomDump,
      TesseraCore,
      TesseraLocales,
      TesseraTerminalCore,
      TesseraWidgets,
    ]
  ),
])

// MARK: TesseraRuntime

package.targets.append(contentsOf: [
  .target(
    name: "TesseraRuntime",
    dependencies: [
      TesseraCore,
      TesseraTerminalInput,
    ]
  ),
  .testTarget(
    name: "TesseraRuntimeTests",
    dependencies: [
      CustomDump,
      Tessera,
      TesseraCore,
      TesseraTerminalBuffer,
      TesseraTerminalCore,
      TesseraTerminalInput,
    ]
  ),
])

// MARK: TesseraTerminal

package.products.append(.library(name: "TesseraTerminal", targets: ["TesseraTerminal"]))

package.targets.append(contentsOf: [
  .target(
    name: "TesseraTerminal",
    dependencies: [
      TesseraTerminalANSI,
      TesseraTerminalBuffer,
      TesseraTerminalCore,
      TesseraTerminalInput,
      TesseraTerminalIO,
      TesseraTerminalRendering,
    ]
  ),
  .testTarget(
    name: "TesseraTerminalTests",
    dependencies: [
      CustomDump,
      TesseraTerminal,
      TesseraTerminalANSI,
      TesseraTerminalBuffer,
      TesseraTerminalCore,
      TesseraTerminalIO,
      TesseraTerminalInMemory,
      TesseraTerminalInput,
      TesseraTerminalSnapshotSupport,
      TesseraTerminalTestSupport,
    ]
  ),
])

// MARK: TesseraTerminalANSI

let TesseraTerminalANSITestDependencies: [Target.Dependency] = [
  CustomDump,
  InlineSnapshotTesting,
  SnapshotTesting,
  SnapshotTestingCustomDump,
  TesseraTerminalANSI,
  TesseraTerminalCore,
  TesseraTerminalSnapshotSupport,
]

package.targets.append(contentsOf: [
  .target(
    name: "TesseraTerminalANSI",
    dependencies: [
      TesseraTerminalCore
    ]
  ),
  .testTarget(
    name: "TesseraTerminalANSITests",
    dependencies: TesseraTerminalANSITestDependencies
  ),
])

// MARK: TesseraTerminalBuffer

package.targets.append(contentsOf: [
  .target(
    name: "TesseraTerminalBuffer",
    dependencies: [
      DisplayWidth,
      TesseraTerminalANSI,
      TesseraTerminalCore,
    ]
  ),
  .testTarget(
    name: "TesseraTerminalBufferTests",
    dependencies: [
      CustomDump,
      InlineSnapshotTesting,
      SnapshotTesting,
      SnapshotTestingCustomDump,
      TesseraTerminalANSI,
      TesseraTerminalBuffer,
      TesseraTerminalCore,
      TesseraTerminalTestSupport,
    ]
  ),
])

// MARK: TesseraTerminalCore

package.targets.append(contentsOf: [
  .target(
    name: "TesseraTerminalCore"
  ),
  .testTarget(
    name: "TesseraTerminalCoreTests",
    dependencies: [
      CustomDump,
      InlineSnapshotTesting,
      SnapshotTesting,
      SnapshotTestingCustomDump,
      TesseraTerminalCore,
    ]
  ),
])

// MARK: TesseraTerminalInMemory
package.products.append(
  .library(
    name: "TesseraTerminalInMemory",
    targets: ["TesseraTerminalInMemory"]
  )
)

package.targets.append(
  .target(
    name: "TesseraTerminalInMemory",
    dependencies: [
      TesseraTerminal,
      TesseraTerminalCore,
      TesseraTerminalIO,
    ]
  )
)

// MARK: TesseraTerminalInput

package.targets.append(contentsOf: [
  .target(
    name: "TesseraTerminalInput",
    dependencies: [
      TesseraTerminalCore
    ]
  ),
  .testTarget(
    name: "TesseraTerminalInputTests",
    dependencies: [
      CustomDump,
      InlineSnapshotTesting,
      SnapshotTesting,
      SnapshotTestingCustomDump,
      TesseraTerminalCore,
      TesseraTerminalInput,
      TesseraTerminalSnapshotSupport,
    ]
  ),
])

// MARK: TesseraTerminalIO

package.targets.append(contentsOf: [
  .target(
    name: "TesseraTerminalIO",
    dependencies: [
      CTesseraTerminalPlatform,
      SystemPackage,
      TesseraTerminalANSI,
      TesseraTerminalCore,
      TesseraTerminalInput,
    ]
  ),
  .testTarget(
    name: "TesseraTerminalIOTests",
    dependencies: [
      CTesseraTerminalPlatform,
      CustomDump,
      InlineSnapshotTesting,
      SnapshotTesting,
      SnapshotTestingCustomDump,
      SystemPackage,
      TesseraTerminalANSI,
      TesseraTerminalCore,
      TesseraTerminalIO,
      TesseraTerminalInput,
      TesseraTerminalSnapshotSupport,
      TesseraTerminalTestSupport,
    ]
  ),
])

// MARK: TesseraTerminalRendering

package.targets.append(contentsOf: [
  .target(
    name: "TesseraTerminalRendering",
    dependencies: [
      TesseraTerminalANSI,
      TesseraTerminalBuffer,
      TesseraTerminalCore,
    ]
  ),
  .testTarget(
    name: "TesseraTerminalRenderingTests",
    dependencies: [
      CustomDump,
      InlineSnapshotTesting,
      SnapshotTesting,
      SnapshotTestingCustomDump,
      TesseraTerminalANSI,
      TesseraTerminalBuffer,
      TesseraTerminalCore,
      TesseraTerminalRendering,
      TesseraTerminalSnapshotSupport,
      TesseraTerminalTestSupport,
    ]
  ),
])

// MARK: TesseraTerminalSnapshotSupport
package.products.append(
  .library(
    name: "TesseraTerminalSnapshotSupport",
    targets: ["TesseraTerminalSnapshotSupport"]
  )
)

package.targets.append(contentsOf: [
  .target(
    name: "TesseraTerminalSnapshotSupport",
    dependencies: [
      CGhosttyVT,
      IssueReporting,
      TesseraTerminalANSI,
      TesseraTerminalBuffer,
      TesseraTerminalCore,
      TesseraTerminalRendering,
    ]
  ),
  .testTarget(
    name: "TesseraTerminalSnapshotSupportTests",
    dependencies: [
      TesseraTerminal,
      TesseraTerminalANSI,
      TesseraTerminalBuffer,
      TesseraTerminalCore,
      TesseraTerminalIO,
      TesseraTerminalSnapshotSupport,
      TesseraTerminalTestSupport,
    ]
  ),
])

// MARK: TesseraTerminalTestSupport
package.products.append(
  .library(
    name: "TesseraTerminalTestSupport",
    targets: ["TesseraTerminalTestSupport"]
  )
)

package.targets.append(
  .target(
    name: "TesseraTerminalTestSupport",
    dependencies: [
      CustomDump,
      SnapshotTesting,
      TesseraTerminalANSI,
      TesseraTerminalBuffer,
      TesseraTerminalInMemory,
      TesseraTerminalIO,
      TesseraTerminalSnapshotSupport,
    ]
  )
)

// MARK: TesseraTern

package.products.append(.library(name: "TesseraTern", targets: ["TesseraTern"]))

package.targets.append(contentsOf: [
  .target(
    name: "TesseraTern",
    dependencies: [
      TernCore,
      TernWire,
      TesseraCore,
      TesseraLayout,
      TesseraRuntime,
      TesseraTerminalANSI,
      TesseraTerminalBuffer,
      TesseraTerminalCore,
      TesseraTerminalInput,
      TesseraTerminalRendering,
      TesseraWidgets,
    ]
  ),
  .testTarget(
    name: "TesseraTernTests",
    dependencies: [
      CustomDump,
      TernCore,
      TernWire,
      Tessera,
      TesseraCore,
      TesseraRuntime,
      TesseraTern,
      TesseraWidgets,
      _KindCatalogue,
      _ReplayBench,
    ]
  ),
])

// MARK: TesseraTestSupport
package.products.append(
  .library(
    name: "TesseraTestSupport",
    targets: ["TesseraTestSupport"]
  )
)

package.targets.append(
  .target(
    name: "TesseraTestSupport",
    dependencies: [
      SnapshotTesting,
      SnapshotTestingCustomDump,
      TesseraCore,
      TesseraTerminalTestSupport,
    ]
  )
)

// MARK: TesseraWidgets

package.targets.append(contentsOf: [
  .target(
    name: "TesseraWidgets",
    dependencies: [
      TesseraCore,
      TesseraLayout,
      TesseraTerminalANSI,
      TesseraTerminalBuffer,
      TesseraTerminalCore,
      TesseraTerminalInput,
    ]
  ),
  .testTarget(
    name: "TesseraWidgetsTests",
    dependencies: [
      CustomDump,
      InlineSnapshotTesting,
      Tessera,
      TesseraCore,
      TesseraHarness,
      TesseraLayout,
      TesseraRuntime,
      TesseraTerminalANSI,
      TesseraTerminalBuffer,
      TesseraTerminalCore,
      TesseraTerminalInput,
      TesseraTerminalRendering,
      TesseraTerminalSnapshotSupport,
      TesseraTestSupport,
      TesseraWidgets,
    ]
  ),
])

// MARK: _KindCatalogue

// The two products whose names start with an underscore are internal to this repository and
// carry no promise: they change or go in any release. They are here because the kind
// catalogue and the replay bench use names of the library that only this package can see,
// while the apps that show them are in `Examples/`, a package of its own. Their sources stay
// beside those apps. No other product depends on them, so an app that uses Tessera builds
// neither (scripts/check-package-boundaries.py).

package.products.append(.library(name: "_KindCatalogue", targets: ["_KindCatalogue"]))

package.targets.append(
  .target(
    name: "_KindCatalogue",
    dependencies: [
      Tessera,
      TesseraCore,
      TesseraHarness,
      TesseraWidgets,
    ],
    path: "Examples/Sources/KindCatalogue"
  )
)

// MARK: _ReplayBench

package.products.append(.library(name: "_ReplayBench", targets: ["_ReplayBench"]))

package.targets.append(
  .target(
    name: "_ReplayBench",
    dependencies: [
      TernWire,
      Tessera,
      TesseraWidgets,
      _KindCatalogue,
    ],
    path: "Examples/Sources/ReplayBench"
  )
)

// MARK: - ⚙️ Shared Swift Settings

for target in package.targets {
  guard AllTesseraTargetNames.contains(target.name) else {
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

// CI's `lint`, `test`, and static Linux library jobs set TESSERA_WARNINGS_AS_ERRORS=1, as
// do `mise run ci:gate`, `ci:check`, and `ci:build-test`, so a Swift warning they compile, in
// a test too, fails them. The DocC, Pages, and version consumer jobs do not set it, and the C
// targets are not covered. Without the variable a build only warns (CONTRIBUTING.md).
//
// A package that depends on Tessera by version or branch sees neither the warnings nor the
// errors, because SwiftPM suppresses such a dependency's warnings; one that depends on it
// by local path, as Examples does, gets both.
if Context.environment["TESSERA_WARNINGS_AS_ERRORS"] == "1" {
  for target in package.targets where target.type != .binary {
    target.swiftSettings = (target.swiftSettings ?? []) + [.treatAllWarnings(as: .error)]
  }
}
