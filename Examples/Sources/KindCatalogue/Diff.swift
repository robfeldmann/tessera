import Tessera
@_spi(Kinds) import TesseraWidgets

// The states of `diff` that its design page draws: Noor's first `draw.py` against her
// second, which fades each lamp over more steps and allows for a harbour with no lamp.

extension TextPage {
  /// A change to read before keeping it: it lets `Water` take back a glass. Two files are
  /// listed, and under them the diff of the chosen one, the only thing to copy.
  @MainActor
  package final class DrivenDiff: @MainActor Application {
    private var file = UndoChange.program
    private var isOneColumn = false
    private var isWrapped = false
    /// The cells the diff is drawn across, which say what `s` and `w` can do.
    private var columns = 0
    /// Whether the change has scrolled down, which takes the copy button out of sight.
    private var isScrolled = false
    package private(set) var isFinished = false

    /// Whether old and new fit side by side, which ``Diff`` draws from 80 columns.
    private var offersColumns: Bool {
      columns >= 80
    }

    /// Whether the last row names the key that wraps. A narrow one has no room for it
    /// beside a scroll key and copy, which is listed while the button is out of sight.
    private var listsWrap: Bool {
      columns >= 60 || !isScrolled
    }

    /// Whether a line is cut without wrapping. The sum holds for this patch only: its
    /// line numbers have two digits and each of its characters takes one cell.
    private var hasLongLine: Bool {
      // Beside a line stand its number of two digits, its sign and their blanks. Side by
      // side, each half has its own, and a divider between blanks parts the halves.
      let room =
        offersColumns && !isOneColumn ? (columns - 1) / 2 - 6 : columns - 5
      return file.longestLine > room
    }

    package var body: some View {
      DemoFrame(
        "Undo a glass", goal: "a change to read before you keep it", quit: finish
      ) {
        Card("Files") {
          files
        }
        .inset()
        FillingCard(file.path) {
          change
        }
        .keyBinding(
          "s", label: isOneColumn ? "side by side" : "one column",
          isEnabled: offersColumns
        ) {
          self.isOneColumn.toggle()
        }
        // A narrow row drops wrapping before copy, whose button may be out of sight.
        .keyBinding(
          "w", label: isWrapped ? "unwrap" : "wrap", priority: -1,
          isEnabled: hasLongLine && listsWrap
        ) {
          self.isWrapped.toggle()
        }
      }
      .syntaxHighlighter(DrawHighlighter())
    }

    private var files: some View {
      List(selection: file.rawValue) {
        ForEach(UndoChange.allCases, id: \.self) { file in
          Item(file.name)
            .value(file.lineCounts)
            .id(file.rawValue)
        }
      }
      .onSelect { self.show($0) }
      .prefersDefaultFocus()
      .tabStopName("files")
    }

    private var change: some View {
      Scroll {
        Diff(file.patch)
          .path(file.path)
          .mode(isOneColumn ? .unified : .split)
          .wrap(isWrapped)
          .copyable()
          .tabStopName("change")
      }
      // Another file starts at its first row and column.
      .id(file)
      .onScrollGeometryChange(for: Int.self, of: \.containerSize.columns) { _, columns in
        self.columns = columns
      }
      .onScrollGeometryChange(
        for: Bool.self, of: { $0.contentOffset.row > 0 },
        action: { self.isScrolled = $1 })
    }

    package init() {}

    package func apply(_ event: InputEvent) {
      // `w` while the last row does not name it.
      if case .key(let key) = event, key.kind != .release, key.modifiers.isEmpty,
        key.code == .character("w"), hasLongLine, !listsWrap
      {
        isWrapped.toggle()
      }
    }

    private func finish() {
      isFinished = true
    }

    private func show(_ id: String) {
      if let file = UndoChange(rawValue: id) {
        self.file = file
      }
    }
  }

  /// The states the page of `diff` draws, by name.
  static var diffStates: [KindState] {
    [
      KindState("diff", "copyable") {
        diffSample(Diff(DraftDiffs.tide).path(DraftDiffs.path).copyable())
      },
      KindState("diff", "empty") { diffSample(Diff("")) },
      KindState("diff", "new") {
        diffSample(Diff(DraftDiffs.sky2).path("labs/noor/sky.py"))
      },
      KindState("diff", "renamed") {
        diffSample(Diff(DraftDiffs.renamed).path("labs/noor/water.py"))
      },
      KindState("diff", "split") {
        diffSample(Diff(DraftDiffs.draw).path(DraftDiffs.path).mode(.split))
      },
      KindState("diff", "split-unwrapped") {
        Diff(DraftDiffs.sky)
          .path(DraftDiffs.path)
          .mode(.split)
          .wrap(false)
          .syntaxHighlighter(DrawHighlighter())
      },
      KindState("diff", "tries") {
        diffSample(Diff(DraftDiffs.draw).path(DraftDiffs.path))
      },
      KindState("diff", "unwrapped") {
        Diff(DraftDiffs.sky)
          .path(DraftDiffs.path)
          .wrap(false)
          .syntaxHighlighter(DrawHighlighter())
      },
    ]
  }

  /// `diff` as it stands without the focus.
  private static func diffSample(_ diff: some View) -> some View {
    diff.syntaxHighlighter(DrawHighlighter()).inert()
  }
}

/// The change that lets ``WaterProgram`` take back a glass, file by file.
private enum UndoChange: String, CaseIterable {
  case program
  case tests

  /// The hunks of the program, cut from ``WaterProgram`` as it stands after the change: a
  /// glass is drunk with `+` where it was the space bar, `-` takes it back, and what that
  /// calls.
  private static let programHunks: String = {
    let lines = WaterProgram.source.split(
      separator: "\n", omittingEmptySubsequences: false)
    let added: Set<Int> = [28, 37, 38, 39, 40]
    /// The one line that was there before and reads differently, as it was.
    let replaced = [27: lines[26].replacing(#""+""#, with: #""space""#)]
    func hunk(_ shown: ClosedRange<Int>) -> String {
      let start = shown.lowerBound - added.count { $0 < shown.lowerBound }
      let kept = shown.count { !added.contains($0) }
      let head = "@@ -\(start),\(kept) +\(shown.lowerBound),\(shown.count) @@\n"
      return head
        + shown.map { number in
          let line = "\(lines[number - 1])\n"
          if let old = replaced[number] {
            return "-\(old)\n+\(line)"
          }
          return (added.contains(number) ? "+" : " ") + line
        }
        .joined()
    }
    return hunk(26...30) + hunk(35...41)
  }()

  var name: String {
    String(path.split(separator: "/").last ?? "")
  }

  var path: String {
    switch self {
    case .program: WaterProgram.path
    case .tests: "Tests/WaterTests/WaterTests.swift"
    }
  }

  /// The file's change as a patch that `git apply` takes.
  var patch: String {
    "--- a/\(path)\n+++ b/\(path)\n" + hunks
  }

  /// The lines added, and those removed where there are any, as `+6 -1`.
  var lineCounts: String {
    let lines = hunks.split(separator: "\n")
    let added = "+\(lines.count { $0.hasPrefix("+") })"
    let removed = lines.count { $0.hasPrefix("-") }
    return removed == 0 ? added : "\(added) -\(removed)"
  }

  /// The cells of the widest line shown, without its sign.
  var longestLine: Int {
    hunks.split(separator: "\n")
      .filter { !$0.hasPrefix("@@") }
      .map { $0.count - 1 }
      .max() ?? 0
  }

  private var hunks: String {
    switch self {
    case .program: Self.programHunks
    case .tests:
      """
      @@ -5,6 +5,10 @@
       @MainActor
       @Test func `each glass counts`() {
         let water = Water()
         water.drink()
         #expect(water.glasses == 1)
      +  // Only the second is taken back.
      +  water.drink()
      +  water.undo()
      +  #expect(water.glasses == 1)
       }

      """
    }
  }
}

/// The changes between two of Noor's drafts, as patches.
private enum DraftDiffs {
  // swiftlint:disable no_print
  static let path = "labs/noor/draw.py"

  /// The changes to the lamp and to the loop over the harbours.
  static let draw = """
    @@ -8,3 +8,3 @@
     def lamp(colour):
    -    for step in range(5):
    -        glow(colour, 5 - step)
    +    for step in range(8):
    +        glow(colour, 8 - step)
    @@ -21,4 +21,5 @@ main()
         for harbour in harbours:
             sky(harbour["weather"])
    -        lamp(harbour["lamp"]["colour"])
    +        if harbour["lamp"]:
    +            lamp(harbour["lamp"]["colour"])
             water(harbour["tide"])
    """

  /// A short line, an empty one that came, and a changed line too long for a phone.
  static let sky = """
    @@ -1,4 +1,5 @@
     import json
    -SKY = "grey"
    +SKY = "clear"
    +
     def sky(weather):
    -    print("The sky over the harbour is", weather, "and the water is", SKY)
    +    print("The sky over the harbour is", weather, "and the water is calm")
    """

  /// A file that was not there before.
  static let sky2 = """
    --- /dev/null
    +++ b/labs/noor/sky.py
    @@ -0,0 +1,4 @@
    +import json
    +
    +def sky(weather):
    +    clear() if weather == "clear" else clouds()
    """

  /// A file given another name, with one line changed.
  static let renamed = """
    diff --git a/tide.py b/water.py
    similarity index 60%
    rename from tide.py
    rename to water.py
    --- a/tide.py
    +++ b/water.py
    @@ -10,2 +10,2 @@
     def water(tide):
    -    print("~" * tide)
    +    print("-" * tide)
    """

  /// One changed line.
  static let tide = """
    @@ -10,2 +10,2 @@
     def water(tide):
    -    print("~" * tide)
    +    print("-" * tide)
    """
  // swiftlint:enable no_print
}
