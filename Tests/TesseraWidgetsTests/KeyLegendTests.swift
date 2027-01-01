import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

// MARK: - Fixtures

private func key(_ code: KeyCode) -> KeyPattern {
  KeyPattern(code)
}

private func declare(
  _ code: KeyCode, _ label: String, priority: KeyLegendPriority = .standard,
  drawn: Bool = false
) -> KeyDeclaration {
  KeyDeclaration(
    key(code), label: label, event: DescribedEvent(name: label), priority: priority,
    isDrawn: drawn
  )
}

/// A view that declares keys and takes no part in drawing them, such as a tab strip.
private struct Declarer: InteractiveKind {
  static var role: String { "declarer" }
  static var cells: KindCells { .drawn }
  static var props: [KindProp<Self>] { [] }

  let text: String
  let takesFocus: Bool
  let keys: [KeyDeclaration]

  var keyBindings: [KeyDeclaration] { keys }

  var body: some View {
    TextRows(text)
  }

  func receive(_: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// A view that declares keys and holds a pane, such as a dialog.
private struct Holder<Content: View>: InteractiveKind {
  static var role: String { "holder" }
  static var cells: KindCells { .drawn }
  static var props: [KindProp<Self>] { [] }

  let keys: [KeyDeclaration]
  let content: Content
  var takesFocus = false

  var keyBindings: [KeyDeclaration] { keys }

  var body: some View {
    content
  }

  func receive(_: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// The keys of the key legend page's screen: move and change in the focused pane; next tab
/// and search in the dialog that holds it; close in a visible strip beside it, which
/// declares change again.
@MainActor
private func pageScreen() -> some View {
  VStack(alignment: .leading, spacing: 0) {
    Holder(
      keys: [
        declare(.tab, "next tab", priority: .high),
        declare(.character("/"), "search", priority: .low),
      ],
      content: Declarer(
        text: "pane", takesFocus: true,
        keys: [
          declare(.up, "move"), declare(.down, "move"),
          declare(.enter, "change", priority: .required),
        ]
      )
    )
    Declarer(
      text: "strip", takesFocus: false,
      keys: [declare(.enter, "open"), declare(.escape, "close", priority: .required)]
    )
    KeyLegend()
  }
}

private let probe = TerminalProfile(colors: .truecolor, theme: .probe)
private let ascii = TerminalProfile(colors: .none, glyphs: .ascii)

@MainActor
private final class LegendApp<Root: View>: @MainActor Application {
  private let root: @MainActor () -> Root
  private let onEvent: @MainActor (InputEvent) -> Void

  var body: some View { root() }

  init(
    _ root: @escaping @MainActor () -> Root,
    onEvent: @escaping @MainActor (InputEvent) -> Void = { _ in }
  ) {
    self.root = root
    self.onEvent = onEvent
  }

  func apply(_ event: InputEvent) {
    onEvent(event)
  }
}

@MainActor
private final class Seen {
  var grids: [ScreenGrid] = []
}

/// The screens `root` draws at `columns` by `rows`: before any key, and after each key of
/// `keys`.
@MainActor
private func screens(
  of root: @escaping @MainActor () -> some View,
  columns: Int,
  rows: Int = 3,
  profile: TerminalProfile = TerminalProfile(),
  keys: [KeyCode] = [],
  shifted: [KeyCode] = [],
  onEvent: @escaping @MainActor (InputEvent) -> Void = { _ in }
) async throws -> [ScreenGrid] {
  var registry = ApplicationRegistry()
  registry.register("legend", viewports: [.desktop]) {
    LegendApp(root, onEvent: onEvent)
  }
  let seen = Seen()
  try await registry.withHeadlessHost(
    "legend", at: .custom(TerminalSize(columns: columns, rows: rows)), terminal: profile
  ) { host in
    seen.grids.append(host.screen)
    for key in keys.map({ Key(code: $0) })
      + shifted.map({ Key(code: $0, modifiers: .shift) })
    {
      try await host.send(.key(key), queued: [])
      seen.grids.append(host.screen)
    }
  }
  return seen.grids
}

/// The legend row after Tab focused the pane.
@MainActor
private func focusedRow(
  of root: @escaping @MainActor () -> some View,
  columns: Int,
  profile: TerminalProfile = TerminalProfile()
) async throws -> String {
  let grids = try await screens(
    of: root, columns: columns, profile: profile, keys: [.tab]
  )
  return try #require(grids.last).textRows[2]
}

// MARK: - Tests

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct KeyLegendTests {
  @Test
  func `at 80 columns it draws the page's entries in declared order, leading aligned`()
    async throws
  {
    let grids = try await screens(
      of: pageScreen, columns: 80, profile: probe, keys: [.tab]
    )
    let focused = try #require(grids.last)
    try assertInlineSnapshot(of: focused.styledGridText(), as: .lines) {
      """
      ── chars ──
      pane
      strip
      ↑↓ move · ⏎ change · ⇥ next tab · / search · esc close
      ── style ──


      AABBBBBCCCABBBBBBBCCCABBBBBBBBBCCCABBBBBBBCCCAAABBBBBB
      ── legend ──
      .  default
      A  fg=secondary bold
      B  fg=secondary
      C  fg=border

      """
    }
  }

  @Test
  func `every word for a key is the one a legend spells that key with`() {
    let keys: [(word: WritableKeyPath<Wording.Keys, String>, key: KeyPattern)] = [
      (\.alt, KeyPattern(.end, modifiers: .alt)), (\.backspace, key(.backspace)),
      (\.command, KeyPattern(.end, modifiers: .super)),
      (\.control, KeyPattern(.end, modifiers: .control)), (\.delete, key(.delete)),
      (\.down, key(.down)), (\.end, key(.end)), (\.enter, key(.enter)),
      (\.escape, key(.escape)), (\.home, key(.home)), (\.left, key(.left)),
      (\.pageDown, key(.pageDown)), (\.pageUp, key(.pageUp)), (\.right, key(.right)),
      (\.shift, KeyPattern(.end, modifiers: .shift)), (\.space, key(.character(" "))),
      (\.tab, key(.tab)), (\.up, key(.up)),
    ]
    #expect(keys.count == Mirror(reflecting: Wording().keys).children.count)

    for (word, key) in keys {
      var words = Wording()
      words.keys[keyPath: word] = "mine"
      let entry = KeyLegendEntry(keys: [key], label: "go", priority: .standard)
      #expect(entry.keyText(in: .ascii, wording: words).contains("mine"), "\(key)")
    }
  }

  @Test
  func `keys with the same words are one entry, and keys without any are not`() {
    func entries(label: String) -> [KeyLegendEntry] {
      KeyLegendEntry.entries(
        from: [KeyCode.up, .enter].map {
          DeclaredKey(
            node: .root, declaration: declare($0, label), stage: .focused,
            requiresFocus: true)
        })
    }
    #expect(entries(label: "move").map(\.keys.count) == [2])
    #expect(entries(label: "").map(\.keys.count) == [1, 1])
  }

  @Test
  func `at 40 columns it drops move and search whole and keeps the rest`() async throws {
    let grids = try await screens(
      of: pageScreen, columns: 40, profile: probe, keys: [.tab]
    )
    let focused = try #require(grids.last)
    try assertInlineSnapshot(of: focused.styledGridText(), as: .lines) {
      """
      ── chars ──
      pane
      strip
      ⏎ change · ⇥ next tab · esc close
      ── style ──


      ABBBBBBBCCCABBBBBBBBBCCCAAABBBBBB
      ── legend ──
      .  default
      A  fg=secondary bold
      B  fg=secondary
      C  fg=border

      """
    }
  }

  @Test
  func `in ASCII it spells the keys out, separates with pipes, and drops search at 60`()
    async throws
  {
    let grids = try await screens(
      of: pageScreen, columns: 60, profile: ascii, keys: [.tab]
    )
    let focused = try #require(grids.last)
    try assertInlineSnapshot(of: focused.styledGridText(), as: .lines) {
      """
      ── chars ──
      pane
      strip
      up/down move | enter change | tab next tab | esc close
      ── style ──


      AAAAAAABBBBBBBBAAAAABBBBBBBBBBAAABBBBBBBBBBBBAAABBBBBB
      ── legend ──
      .  default
      A  bold dim
      B  dim

      """
    }
  }

  @Test
  func `in ASCII at 80 columns search is back and the row is 65 cells`() async throws {
    let row = try await focusedRow(of: pageScreen, columns: 80, profile: ascii)
    #expect(
      row == "up/down move | enter change | tab next tab | / search | esc close"
    )
    #expect(row.count == 65)
  }

  @Test
  func `keycaps draw each key on a keycap, entries two cells apart`() async throws {
    let capped = try await screens(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Declarer(
            text: "pane", takesFocus: true,
            keys: [
              declare(.up, "move"), declare(.down, "move"), declare(.enter, "change"),
            ]
          )
          Declarer(text: "strip", takesFocus: false, keys: [declare(.escape, "close")])
          KeyLegend().keyLegendStyle(.keycaps)
        }
      }, columns: 80, profile: probe, keys: [.tab]
    )
    let focused = try #require(capped.last)
    try assertInlineSnapshot(of: focused.styledGridText(), as: .lines) {
      """
      ── chars ──
      pane
      strip
       ↑↓  move   ⏎  change   esc  close
      ── style ──


      AAAABBBBB..AAABBBBBBB..AAAAABBBBBB
      ── legend ──
      .  default
      A  fg=primary bg=surface
      B  fg=secondary

      """
    }
  }

  @Test
  func `keycaps fall back to the automatic style where the terminal paints no fill`()
    async throws
  {
    let grids = try await screens(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Declarer(text: "pane", takesFocus: false, keys: [declare(.enter, "change")])
          KeyLegend().keyLegendStyle(.keycaps)
        }
      }, columns: 40, rows: 2,
      profile: TerminalProfile(colors: .none, environment: ["NO_COLOR": "1"])
    )
    #expect(try #require(grids.last).textRows[1] == "⏎ change")
  }

  @Test
  func `a key drawn on screen is left out and a key that is not drawn is listed`()
    async throws
  {
    let grids = try await screens(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Declarer(
            text: "[reset]", takesFocus: false,
            keys: [declare(.character("r"), "reset", drawn: true)]
          )
          Declarer(
            text: "[more]", takesFocus: false,
            keys: [
              declare(.character("x"), "extra"),
              declare(.character("r"), "reset again"),
            ]
          )
          KeyLegend()
        }
      }, columns: 40
    )
    #expect(try #require(grids.last).textRows[2] == "x extra")
  }

  @Test
  func `a capital drawn on screen hides the same key written with Shift`() async throws {
    func declaration(_ chord: [String], _ label: String, drawn: Bool) -> KeyDeclaration {
      KeyDeclaration(
        KeyPattern(chord: chord) ?? KeyPattern(.escape), label: label,
        event: DescribedEvent(name: label),
        isDrawn: drawn)
    }
    let grids = try await screens(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Declarer(
            text: "[redo]", takesFocus: false,
            keys: [declaration(["R"], "redo", drawn: true)])
          Declarer(
            text: "[again]", takesFocus: false,
            keys: [
              declaration(["shift", "r"], "again", drawn: false),
              declaration(["x"], "extra", drawn: false),
            ])
          KeyLegend()
        }
      }, columns: 40
    )
    #expect(try #require(grids.last).textRows[2] == "x extra")
  }

  @Test
  func `a key two views declare is listed once, at its first declaration`() async throws {
    let row = try await focusedRow(of: pageScreen, columns: 80)
    #expect(row.contains("⏎ change"))
    #expect(!row.contains("open"))
  }

  @Test
  func `at launch the pane has focus and the legend lists its keys before the rest`()
    async throws
  {
    let grids = try await screens(of: pageScreen, columns: 80)
    #expect(
      grids[0].textRows[2] == "↑↓ move · ⏎ change · ⇥ next tab · / search · esc close")
  }

  @Test
  func `views that hold the focused view are listed innermost first`() async throws {
    let grids = try await screens(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Holder(
            keys: [declare(.character("o"), "outer")],
            content: Holder(
              keys: [declare(.character("i"), "inner")],
              content: Declarer(
                text: "pane", takesFocus: true, keys: [declare(.character("p"), "pane")]
              )
            )
          )
          KeyLegend()
        }
      }, columns: 40, rows: 2, keys: [.tab]
    )
    #expect(try #require(grids.last).textRows[1] == "p pane · i inner · o outer")
  }

  @Test
  func `entries of equal priority drop as a unit`() async throws {
    let grids = try await screens(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Declarer(
            text: "a", takesFocus: false,
            keys: [
              declare(.character("a"), "alpha", priority: 550),
              declare(.character("b"), "beta"), declare(.character("c"), "gamma"),
            ]
          )
          KeyLegend()
        }
      }, columns: 22, rows: 2
    )
    // The full row is 26 cells and `alpha · beta` is 16; beta and gamma share priority 0,
    // so they drop together even though beta alone would fit beside alpha.
    #expect(try #require(grids.last).textRows[1] == "a alpha")
  }

  @Test
  func `at 20 columns only the required entries stay and below 20 nothing draws`()
    async throws
  {
    let atFloor = try await focusedRow(of: pageScreen, columns: 20)
    let below = try await focusedRow(of: pageScreen, columns: 19)
    #expect(atFloor == "⏎ change · esc close")
    #expect(below.isEmpty)
  }

  @Test
  func `the legend follows focus from one pane to the next`() async throws {
    let grids = try await screens(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Declarer(text: "a", takesFocus: true, keys: [declare(.character("a"), "first")])
          Declarer(
            text: "b", takesFocus: true, keys: [declare(.character("b"), "second")]
          )
          KeyLegend()
        }
      }, columns: 40, rows: 3, keys: [.tab, .tab]
    )
    let rows = grids.map { $0.textRows[2] }
    #expect(rows == ["a first", "b second", "a first"])
  }
}

// MARK: - Settling, sizing and routing

private func press(_ code: KeyCode) -> InputEvent {
  .key(Key(code: code))
}

/// What a test turns on and off while a screen runs.
private final class Switches {
  var hidesLegend = false
  var hidesField = false
  var declaresAgain = false
}

private final class Tally {
  var siblingBodies = 0
  var keyReads = 0

  func countSiblingBody() {
    siblingBodies += 1
  }
}

/// A view that is not equatable, so the graph evaluates its body on every update, and
/// counts each evaluation.
private struct Sibling: View {
  let tally: Tally

  var body: some View {
    // swiftlint:disable:next redundant_discardable_let
    let _ = tally.countSiblingBody()
    TextRows("sibling")
  }
}

/// A view that counts how often the graph reads the keys it declares.
private struct CountingDeclarer: InteractiveKind {
  static var role: String { "counting" }
  static var cells: KindCells { .drawn }
  static var props: [KindProp<Self>] { [] }

  let tally: Tally

  var takesFocus: Bool { true }

  var keyBindings: [KeyDeclaration] {
    tally.keyReads += 1
    return [declare(.character("x"), "act")]
  }

  var body: some View {
    TextRows("counting")
  }

  func receive(_: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// Two fields that declare the same key, a strip that declares another once `e` is
/// pressed, a legend, and a sibling that is not equatable.
private final class SettlingApp: Application {
  let tally = Tally()
  var showsExtra = false

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Sibling(tally: tally)
      Declarer(text: "a", takesFocus: true, keys: [declare(.character("x"), "act")])
      Declarer(text: "b", takesFocus: true, keys: [declare(.character("x"), "act")])
      Declarer(
        text: "c", takesFocus: false,
        keys: showsExtra ? [declare(.character("y"), "more")] : []
      )
      KeyLegend()
    }
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .character("e") {
      showsExtra.toggle()
    }
  }
}

/// A field that counts how often the graph reads its keys, and a legend that `l` removes
/// and puts back.
private final class RemovableLegendApp: Application {
  let tally = Tally()
  var showsLegend = true

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      CountingDeclarer(tally: tally)
      if showsLegend {
        KeyLegend()
      }
    }
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .character("l") {
      showsLegend.toggle()
    }
  }
}

@MainActor
private func emptyLegendScreen() -> some View {
  VStack(alignment: .leading, spacing: 0) {
    TextRows("a")
    KeyLegend()
    TextRows("b")
  }
}

/// A scroll area with a key declared on its second row, above a legend.
@MainActor
private func scrolledKeyScreen() -> some View {
  VStack(alignment: .leading, spacing: 0) {
    ScrollView(.horizontal) {
      VStack(alignment: .leading, spacing: 0) {
        TextRows("top")
        Declarer(
          text: "far", takesFocus: false, keys: [declare(.character("x"), "extra")])
      }
    }
    .scrollIndicators(.hidden)
    KeyLegend()
  }
}

/// A scroll area that scrolls the axis its content fits, whose last visible row holds a
/// focusable field, above a legend.
private final class ScrollFieldApp: Application {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ScrollView(.horizontal) {
        VStack(alignment: .leading, spacing: 0) {
          TextRows("top")
          Declarer(
            text: "field", takesFocus: true, keys: [declare(.character("x"), "act")]
          )
        }
      }
      .scrollIndicators(.hidden)
      KeyLegend()
    }
  }

  func apply(_: InputEvent) {}
}

/// A field that takes every key while it has focus, as an editor does.
private struct Editor: InteractiveKind {
  static var role: String { "editor" }
  static var cells: KindCells { .drawn }
  static var props: [KindProp<Self>] { [] }

  var takesFocus: Bool { true }
  var capturesKeys: Bool { true }

  var body: some View {
    TextRows("editor")
  }

  func receive(_: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// A named stop under an open dialog of two unnamed ones, which takes the keys.
private struct Dialog: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "program")
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      stop("field")
      stop("list").tabStopName("list")
      Spacer()
      KeyLegend()
    }
    .layer(
      isOpen: true, policy: .exclusive, placement: .screen(.top),
      closeEvent: { _ in DescribedEvent(name: "close") },
      content: {
        VStack(spacing: 0) {
          stop("one")
          stop("two")
        }
      })
  }

  func receive(_: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// The row of a popup that its keys go to, which takes Tab without declaring it.
private struct Suggestion: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "suggestion")
  }

  var isFocusable: Bool {
    true
  }

  var body: some View {
    TextRows("suggestion")
  }

  func describedEvent(for input: InputEvent) -> DescribedEvent? {
    guard case .key(let key) = input, key.code == .tab else {
      return nil
    }
    return DescribedEvent(name: "accept")
  }

  func receive(_: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// Two stops, the second named, under a popup that the focused one keeps open beside it.
private struct Completion: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "program")
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      stop("field")
      stop("list").tabStopName("list")
      Spacer()
      KeyLegend()
    }
    .layer(
      isOpen: true, policy: .companion, placement: .screen(.top),
      closeEvent: { _ in DescribedEvent(name: "close") },
      content: { Suggestion() })
  }

  func receive(_: DescribedEvent) -> EventDisposition {
    .handled
  }
}

private func stop(_ text: String, keys: [KeyDeclaration] = []) -> Declarer {
  Declarer(text: text, takesFocus: true, keys: keys)
}

private final class Panes {
  var panes: [SplitViewPane]

  var binding: Binding<[SplitViewPane]> {
    Binding(get: { self.panes }, set: { self.panes = $0 })
  }

  init(collapsed: Bool = false) {
    panes = [
      SplitViewPane(id: "a", sizing: SplitViewPaneSizing(ideal: 9)),
      SplitViewPane(
        id: "b", sizing: SplitViewPaneSizing(ideal: 9), isCollapsed: collapsed),
    ]
  }

}

/// Two panes side by side over a legend, each pane one stop.
@MainActor
private func splitScreen(_ panes: Binding<[SplitViewPane]>) -> some View {
  VStack(alignment: .leading, spacing: 0) {
    SplitView(panes: panes) {
      stop("a")
      stop("b")
    }
    KeyLegend()
  }
}

/// The legend row of each screen: before any key, and after each of `count` Tabs.
@MainActor
private func legendRows(
  tabs count: Int,
  columns: Int = 40,
  profile: TerminalProfile = TerminalProfile(),
  @ViewBuilder of root: @escaping @MainActor () -> some View
) async throws -> [String] {
  let grids = try await screens(
    of: root, columns: columns, rows: 4, profile: profile,
    keys: Array(repeating: .tab, count: count))
  return grids.map { grid in
    String(grid.textRows[3].reversed().drop { $0 == " " }.reversed())
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct KeyLegendTabStopTests {
  @Test
  func `tab is listed after the list's keys as the page draws it`() async throws {
    let panes = Panes()
    let fence = try Wireframe.fence("docs/design/widgets/key-legend.md", "tab-stop")

    let rows = try await legendRows(tabs: 0) {
      VStack(alignment: .leading, spacing: 0) {
        SplitView(panes: panes.binding) {
          stop(
            "a",
            keys: [declare(.up, "move"), declare(.down, "move"), declare(.enter, "open")])
          stop("b")
        }
        KeyLegend()
      }
    }

    #expect(rows == fence.rows)
  }

  @Test
  func `tab is listed while it leads to a split divider`() async throws {
    let panes = Panes()

    let rows = try await legendRows(tabs: 3) { splitScreen(panes.binding) }

    #expect(rows == ["⇥ divider", "←→ move · = reset", "", "⇥ divider"])
  }

  @Test
  func `tab is spelled in words where there are no glyphs`() async throws {
    let panes = Panes()

    let rows = try await legendRows(tabs: 0, profile: ascii) {
      splitScreen(panes.binding)
    }

    #expect(rows.last == "tab divider")
  }

  @Test
  func `tab is listed under the name the program gave the next stop`() async throws {
    let rows = try await legendRows(tabs: 2) {
      VStack(alignment: .leading, spacing: 0) {
        stop("field")
        stop("list").tabStopName("list")
        Spacer()
        KeyLegend()
      }
    }

    #expect(rows == ["⇥ list", "", "⇥ list"])
  }

  @Test
  func `a stop's name is not the name of the stops it holds`() async throws {
    let rows = try await legendRows(tabs: 2) {
      VStack(alignment: .leading, spacing: 0) {
        Holder(keys: [], content: stop("field"), takesFocus: true).tabStopName("list")
        Spacer()
        KeyLegend()
      }
    }

    #expect(rows == ["", "⇥ list", ""])
  }

  @Test
  func `tab is not listed while the only stop with a name has focus`() async throws {
    let rows = try await legendRows(tabs: 1) {
      VStack(alignment: .leading, spacing: 0) {
        stop("list").tabStopName("list")
        Spacer()
        KeyLegend()
      }
    }

    #expect(rows == ["", ""])
  }

  @Test
  func `tab passes the divider of a split that takes no input`() async throws {
    let rows = try await legendRows(tabs: 2) { splitScreen(.constant(Panes().panes)) }

    #expect(rows == ["", "", ""])
  }

  @Test
  func `tab leads neither to the divider nor into a collapsed pane`() async throws {
    let panes = Panes(collapsed: true)

    let rows = try await legendRows(tabs: 1) {
      VStack(alignment: .leading, spacing: 0) {
        SplitView(panes: panes.binding) {
          stop("a")
          stop("b").tabStopName("list")
        }
        .frame(height: 2)
        stop("field")
        KeyLegend()
      }
    }

    #expect(rows == ["", ""])
  }

  @Test
  func `tab is not listed for a stop behind a layer that takes the keys`() async throws {
    let rows = try await legendRows(tabs: 2) { Dialog() }

    #expect(rows == ["esc close", "esc close", "esc close"])
  }

  @Test
  func `tab is not listed while the focused view takes it`() async throws {
    let rows = try await legendRows(tabs: 1) {
      VStack(alignment: .leading, spacing: 0) {
        Editor()
        stop("list").tabStopName("list")
        Spacer()
        KeyLegend()
      }
    }

    #expect(rows == ["", ""])
  }

  @Test
  func `tab is not listed while a popup takes it`() async throws {
    let rows = try await legendRows(tabs: 0) { Completion() }

    #expect(rows == ["esc close"])
  }

  @Test
  func `tab comes after the views' keys and before the program's`() async throws {
    let panes = Panes()

    let rows = try await legendRows(tabs: 0) {
      VStack(alignment: .leading, spacing: 0) {
        SplitView(panes: panes.binding) {
          stop("a", keys: [declare(.character("j"), "page", priority: 530)])
          stop("b")
        }
        KeyLegend()
      }
      .keyBinding("q", label: "quit") {}
    }

    #expect(rows.last == "j page · ⇥ divider · q quit")
  }

  @Test
  func `tab is dropped after a key of no tier and before one of tier two`() async throws {
    let panes = Panes()
    var rows: [String] = []

    for columns in [40, 30, 24] {
      rows += try await legendRows(tabs: 0, columns: columns) {
        VStack(alignment: .leading, spacing: 0) {
          SplitView(panes: panes.binding) {
            stop(
              "a",
              keys: [
                declare(.character("m"), "move", priority: 550),
                declare(.character("o"), "open", priority: 520),
                declare(.character("v"), "viewing"),
              ])
            stop("b")
          }
          KeyLegend()
        }
      }.suffix(1)
    }

    #expect(
      rows == [
        "m move · o open · v viewing · ⇥ divider", "m move · o open · ⇥ divider",
        "m move · o open",
      ])
  }

  @Test
  func `tab never pushes a list's page or open key out`() async throws {
    let panes = Panes()
    var rows: [String] = []

    for columns in [48, 40, 36] {
      rows += try await legendRows(tabs: 0, columns: columns) {
        VStack(alignment: .leading, spacing: 0) {
          SplitView(panes: panes.binding) {
            List(selection: "a") {
              Item("a").id("a")
              Item("b").id("b")
              Item("c").id("c")
              Item("d").id("d")
              Item("e").id("e")
            }
            .max(.lines(2))
            .onSelect { _ in }
            .onActivate { _ in }
            stop("b")
          }
          KeyLegend()
        }
        .keyBinding("q", label: "quit", priority: 540) {}
      }
    }

    #expect(
      rows == [
        "↑↓ move · ⇞/⇟ page · ⏎ open · ⇥ divider · q quit",
        "↑↓ move · ⇞/⇟ page · ⏎ open · q quit", "↑↓ move · ⇞/⇟ page · ⏎ open · q quit",
      ])
  }

  @Test
  func `a button's tab is not listed while tab is listed for the next stop`() async throws
  {
    let rows = try await legendRows(tabs: 0) {
      VStack(alignment: .leading, spacing: 0) {
        stop("z")
        stop("y").tabStopName("y")
        Button("Next") {}.keyboardShortcut("tab")
        KeyLegend()
      }
    }

    #expect(rows == ["⇥ y"])
  }

  @Test
  func `a view's tab that the graph takes is not listed for the next stop`() async throws
  {
    let rows = try await legendRows(tabs: 0) {
      VStack(alignment: .leading, spacing: 0) {
        stop("z", keys: [declare(.tab, "indent")])
        stop("y").tabStopName("y")
        Spacer()
        KeyLegend()
      }
    }

    #expect(rows == ["⇥ y"])
  }

  @Test
  func `tab keeps an entry of its own beside a key with the stop's name`() async throws {
    let rows = try await legendRows(tabs: 1) {
      VStack(alignment: .leading, spacing: 0) {
        Holder(
          keys: [declare(.character("l"), "list")], content: stop("field"),
          takesFocus: true
        )
        .tabStopName("list")
        Spacer()
        KeyLegend()
      }
    }

    #expect(rows == ["l list", "l list · ⇥ list"])
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct KeyLegendSettlingTests {
  @Test
  func `a change in what the legend shows builds the legend again and no other view`() {
    let app = SettlingApp()
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 40, rows: 6))
    graph.layoutIfNeeded()

    // Tab to the first field adds its entry; Tab to the second changes no entry; `e`
    // adds one and `e` again removes it. Each step updates the sibling once, and settling
    // adds no evaluation of it.
    var evaluations: [Int] = []
    for code in [KeyCode.tab, .tab, .character("e"), .character("e")] {
      let before = app.tally.siblingBodies
      Step.run(app, graph: graph, event: press(code), isolation: MainActor.shared)
      graph.layoutIfNeeded()
      evaluations.append(app.tally.siblingBodies - before)
    }

    #expect(evaluations == [1, 1, 1, 1])
  }

  @Test
  func `a legend that was removed costs no walk over the declared keys`() {
    let app = RemovableLegendApp()
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 40, rows: 3))
    graph.layoutIfNeeded()
    Step.run(app, graph: graph, event: press(.tab), isolation: MainActor.shared)
    graph.layoutIfNeeded()
    let readsWithLegend = app.tally.keyReads
    Step.run(
      app, graph: graph, event: press(.character("l")), isolation: MainActor.shared)
    graph.layoutIfNeeded()
    app.tally.keyReads = 0

    for code in [KeyCode.tab, .tab] {
      Step.run(app, graph: graph, event: press(code), isolation: MainActor.shared)
      graph.layoutIfNeeded()
    }

    #expect(readsWithLegend > 0)
    #expect(app.tally.keyReads == 0)
  }

  @Test
  func `the legend takes its row before it has an entry, so it never pushes a view out`()
    async throws
  {
    // Two rows: the scroll area has the first, and its field is below it. The legend is
    // one row high with or without entries, so Tab changes nothing on screen.
    let grids = try await screens(
      of: { ScrollFieldApp().body }, columns: 40, rows: 2, keys: [.tab]
    )
    #expect(grids.map(\.textRows) == [["top", ""], ["top", ""]])
  }

  /// The legend `wrapped` draws in `columns` beside keys whose tiers leave `m move` alone in
  /// the narrower rooms, with the box-drawing and the blank cells its
  /// container adds, and `zz`, the segment beside it, left out, whole or cut to its mark.
  private func legendText(
    columns: Int, @ViewBuilder _ wrapped: @escaping @MainActor () -> some View
  ) async throws -> String {
    let grids = try await screens(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Declarer(
            text: "pane", takesFocus: true,
            keys: [
              declare(.character("m"), "move", priority: 550),
              declare(.character("v"), "viewing", priority: 510),
              declare(.character("q"), "quitting things", priority: 510),
            ])
          wrapped()
        }
      }, columns: columns, rows: 7, keys: [.tab])
    let chrome = Set("│╭╮╰╯─…")
    let rows = try #require(grids.last).textRows.dropFirst().map { row in
      String(row.replacing("zz", with: "").filter { !chrome.contains($0) })
    }
    return rows.map { row in
      String(row.drop { $0 == " " }.reversed().drop { $0 == " " }.reversed())
    }.filter { !$0.isEmpty }.joined(separator: "\n")
  }

  @Test(arguments: [20, 26, 30, 40, 44])
  func `a legend in a container draws what a bare legend draws in the room it is left`(
    columns: Int
  ) async throws {
    let inRow = try await legendText(columns: columns) { HStack { KeyLegend() } }
    let padded = try await legendText(columns: columns) { KeyLegend().padding(1) }
    let inCard = try await legendText(columns: columns) {
      Card(content: { KeyLegend() }, header: {})
    }
    // The strip measures the legend at its row, so it is left the row.
    let inStrip = try await legendText(columns: columns) {
      Status {
        StatusItem("zz")
        HStack { KeyLegend() }
      }
    }

    #expect(inRow == (try await legendText(columns: columns) { KeyLegend() }))
    #expect(padded == (try await legendText(columns: columns - 2) { KeyLegend() }))
    #expect(inCard == (try await legendText(columns: columns - 4) { KeyLegend() }))
    #expect(inStrip == (try await legendText(columns: columns) { KeyLegend() }))
  }

  @Test
  func `a legend in a container left less than 20 cells draws nothing`() async throws {
    let bare = try await legendText(columns: 19) { KeyLegend() }
    let inRow = try await legendText(columns: 19) { HStack { KeyLegend() } }
    let padded = try await legendText(columns: 21) { KeyLegend().padding(1) }
    let inCard = try await legendText(columns: 23) {
      Card(content: { KeyLegend() }, header: {})
    }
    let inStrip = try await legendText(columns: 19) {
      Status {
        StatusItem("zz")
        HStack { KeyLegend() }
      }
    }

    #expect([bare, inRow, padded, inCard, inStrip] == Array(repeating: "", count: 5))
  }

  @Test
  func `an empty legend keeps its row from 20 columns and takes none below`() async throws
  {
    let wide = try await screens(of: emptyLegendScreen, columns: 20)
    let narrow = try await screens(of: emptyLegendScreen, columns: 19)

    #expect(try #require(wide.last).textRows == ["a", "", "b"])
    #expect(try #require(narrow.last).textRows == ["a", "b", ""])
  }

  @Test
  func `a key declared by a view scrolled out of sight is not listed`() async throws {
    let clipped = try await screens(of: scrolledKeyScreen, columns: 40, rows: 2)
    let shown = try await screens(of: scrolledKeyScreen, columns: 40, rows: 3)

    #expect(try #require(clipped.last).textRows == ["top", ""])
    #expect(try #require(shown.last).textRows == ["top", "far", "x extra"])
  }

  @Test
  func `two legends both list the declared keys`() async throws {
    let grids = try await screens(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Declarer(text: "a", takesFocus: false, keys: [declare(.character("x"), "act")])
          KeyLegend()
          KeyLegend()
        }
      }, columns: 40
    )
    #expect(try #require(grids.last).textRows == ["a", "x act", "x act"])
  }

  @Test
  func `a legend put back after it was removed shows the keys declared now`() async throws
  {
    let model = Switches()
    let root = { @MainActor @Sendable in
      VStack(alignment: .leading, spacing: 0) {
        Declarer(
          text: "a", takesFocus: false,
          keys: [declare(.character("x"), model.declaresAgain ? "again" : "act")]
        )
        if !model.hidesLegend {
          KeyLegend()
        }
        TextRows("end")
      }
    }
    let grids = try await screens(
      of: root, columns: 40, keys: [.character("l"), .character("m")]
    ) { event in
      guard case .key(let key) = event else {
        return
      }
      if key.code == .character("l") {
        model.hidesLegend = true
        model.declaresAgain = true
      } else {
        model.hidesLegend = false
      }
    }
    #expect(
      grids.map(\.textRows) == [
        ["a", "x act", "end"], ["a", "end", ""], ["a", "x again", "end"],
      ]
    )
  }

  @Test
  func `when the focused view goes away the legend lists the keys left`() async throws {
    let model = Switches()
    let root = { @MainActor @Sendable in
      VStack(alignment: .leading, spacing: 0) {
        if !model.hidesField {
          Declarer(text: "f", takesFocus: true, keys: [declare(.character("f"), "field")])
        }
        Declarer(text: "s", takesFocus: false, keys: [declare(.character("x"), "strip")])
        KeyLegend()
      }
    }
    let keys: [KeyCode] = [.tab, .character("h")]
    let grids = try await screens(of: root, columns: 40, keys: keys) { event in
      if case .key(let key) = event, key.code == .character("h") {
        model.hidesField = true
      }
    }
    #expect(
      grids.map(\.textRows) == [
        ["f", "s", "f field · x strip"], ["f", "s", "f field · x strip"],
        ["s", "x strip", ""],
      ]
    )
  }

  @Test
  func `keys that share a description are one entry only within one view`() async throws {
    let grids = try await screens(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Declarer(
            text: "list", takesFocus: true,
            keys: [declare(.character("d"), "delete", priority: 600)]
          )
          Declarer(
            text: "draft", takesFocus: false,
            keys: [declare(.backspace, "delete"), declare(.delete, "delete")]
          )
          KeyLegend()
        }
      }, columns: 40, keys: [.tab]
    )
    #expect(try #require(grids.last).textRows[2] == "d delete · ⌫/⌦ delete")
  }

  @Test
  func `a drawn key is listed when the focused view declares the same key`() async throws
  {
    let grids = try await screens(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Declarer(text: "other", takesFocus: true, keys: [])
          Declarer(text: "field", takesFocus: true, keys: [declare(.enter, "submit")])
          Declarer(
            text: "[ok]", takesFocus: false, keys: [declare(.enter, "ok", drawn: true)])
          KeyLegend()
        }
      }, columns: 40, rows: 4, keys: [.tab]
    )
    #expect(grids.map { $0.textRows[3] } == ["", "⏎ submit"])
  }

  @Test
  func `a stack trace lists both arrows, and keeps its keys over the tabs`() async throws
  {
    func legend(columns: Int) async throws -> String? {
      let grids = try await screens(
        of: {
          VStack(alignment: .leading, spacing: 0) {
            Stacktrace(
              frames: [StackFrame(function: "main", file: "draw.py", line: 23)]
            )
            .onSelect { _ in }
            .onActivate { _ in }
            Declarer(
              text: "tabs", takesFocus: false,
              keys: [declare(.character("x"), "next page", priority: 540)])
            KeyLegend()
          }
        }, columns: columns, rows: 8, keys: [.tab]
      )
      return grids.last?.textRows.last { !$0.isEmpty }
    }
    #expect(try await legend(columns: 40) == "↑↓ move · ⏎ open · x next page")
    #expect(try await legend(columns: 22) == "↑↓ move · ⏎ open")
  }

  @Test
  func `a document drops selecting first and keeps commenting last`() async throws {
    func legend(
      columns: Int, shifted: [KeyCode] = []
    ) async throws -> String? {
      let grids = try await screens(
        of: {
          VStack(alignment: .leading, spacing: 0) {
            DocumentView("A lamp on the quay.").commentable()
            Declarer(
              text: "tabs", takesFocus: false,
              keys: [declare(.character("x"), "next page", priority: 540)])
            KeyLegend()
          }
        }, columns: columns, rows: 8, keys: [.tab], shifted: shifted
      )
      return grids.last?.textRows.last { !$0.isEmpty }
    }
    #expect(
      try await legend(columns: 50)
        == "↑↓←→ move · ⇧→ select · ⏎ comment · x next page")
    #expect(try await legend(columns: 40) == "↑↓←→ move · ⏎ comment · x next page")
    #expect(try await legend(columns: 25) == "⏎ comment · x next page")
    #expect(
      try await legend(columns: 40, shifted: [.right])
        == "⏎ comment · esc cancel · x next page")
  }
}
