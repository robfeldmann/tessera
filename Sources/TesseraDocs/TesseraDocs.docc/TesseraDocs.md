# ``TesseraDocs``

@Metadata {
    @DisplayName("Tessera")
    @TitleHeading("Swift Package")
    @PageColor(orange)
    @PageImage(purpose: icon, source: "docs-icon", alt: "Swift icon.")
    @PageImage(purpose: card, source: "docs-card", alt: "Mosaic of a swift in flight.")
}

A Swift library for building apps that run in a terminal, from views like SwiftUI's.

## Overview

![A teacher's marking desk 100 columns wide, open on the run of a student's program that stopped: the lines it printed and the error with its line of code on the left, and the picture it drew and the data it was given on the right.](marking-desk)

The same program in a terminal of 40 columns, and beside it one version in a deploy dashboard:

@Row {
    @Column {
        ![The marking desk 40 columns wide: the error with its line of code fills the screen, and a scroll bar shows there is more.](marking-desk-narrow)
    }
    @Column {
        ![A deploy dashboard 40 columns wide: a menu bar, tabs, and the card of one version with its checks, three passed and one running, and buttons to roll back and see the logs.](deploy-dashboard-narrow)
    }
}

Tessera draws these pictures itself, from apps in [its repository](https://github.com/robfeldmann/tessera). <doc:/Tessera/Gallery> shows the views one by one.

> Important: Tessera is under development, and its API changes without notice. Some of the views in the pictures of whole apps are not public yet. Everything the program below uses is.

### Write an app

An app is a class that holds its state and describes its screen in `body`:

![A box titled Feeding round lists four animals, two fed in green and two hungry in yellow. A row under it names the keys: f to feed the next, q to quit.](feeding-round)

@Snippet(path: "tessera/Snippets/TesseraDocs/FirstApp")

This is the whole program, and the picture is what it draws.

### What sets it apart

- **One screen, any width.** The marking desk above has two columns of parts at 100 columns, and one that scrolls at 40. For smaller parts, an ``/TesseraLayout/HStack`` can wrap a row that has no room, and ``/TesseraLayout/ViewThatFits`` shows the first of several views that fits.
- **It adapts to the terminal.** Colors come from the terminal's own theme. Without color, or without Unicode, views draw a form made for it.
- **Keys explain themselves.** Give a key a label where you declare it, and ``/TesseraWidgets/KeyLegend`` lists it while it works.
- **You can test what people see.** ``/TesseraHarness`` runs an app without a terminal, presses its keys, and compares its screen, through the code that draws it live.
- **The terminal comes back as it was**, whether the app returns, throws, or is stopped by a signal.
- **macOS, Linux, and Windows** run the same code.

![The deploy dashboard 92 columns wide: the table of versions, and beside it a card with the checks and buttons of the selected one.](deploy-dashboard)

### Supported versions

Tessera supports the newest release of Swift and of each system, and the one before it:

| Supported      | Newest                          | Older |
| -------------- | ------------------------------- | ----- |
| Swift          | 6.4.4                           | 6.3.3 |
| Xcode          | 27.3                            | 26.6  |
| macOS          | 27                              | 26    |
| Ubuntu         | 26.04                           | 24.04 |
| Windows Server | 2025                            | 2022  |
| Windows 11     | 26H2 (not tested automatically) | 25H2  |

### Add Tessera to a package

Tessera needs Swift 6.3 or later, and macOS 26 or later on a Mac. There is no release yet, so depend on the `main` branch:

```swift
// swift-tools-version: 6.3
import PackageDescription

let package = Package(
  name: "FeedingRound",
  platforms: [.macOS(.v26)],
  dependencies: [
    .package(
      url: "https://github.com/robfeldmann/tessera.git",
      branch: "main")
  ],
  targets: [
    .executableTarget(
      name: "FeedingRound",
      dependencies: [
        .product(name: "Tessera", package: "tessera"),
        .product(name: "TesseraHarness", package: "tessera"),
      ]
    )
  ]
)
```

Save the program above as `Sources/FeedingRound/main.swift`, and start it by the name it registers:

```sh
swift run FeedingRound launch feeding-round
```

`import Tessera` gives you the views, the layouts, and the terminal. ``/TesseraHarness`` is the command line that starts the app. It is made for development, and is the only way to start one until Tessera has a runtime of its own.

## Topics

### Essentials

- ``/Tessera``
- <doc:/Tessera/Gallery>
- <doc:/Tessera/Settings>

### Building an app

- ``/TesseraCore``
- ``/TesseraLayout``
- ``/TesseraWidgets``
- ``/TesseraRuntime``
- ``/TesseraLocales``

### Running and testing an app

- ``/TesseraHarness``
- ``/TesseraTestSupport``

### Working with the terminal directly

- ``/TesseraTerminal``
- ``/TesseraTerminalInMemory``
- ``/TesseraTerminalSnapshotSupport``
- ``/TesseraTerminalTestSupport``

### Sending views to Tern

- ``/TesseraTern``
