import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// A rectangle written as `x,y,wxh` in `expect node … frame`.
package struct FrameExpectation: CustomStringConvertible, Equatable, Sendable {
  package var column: Int
  package var row: Int
  package var columns: Int
  package var rows: Int

  package var description: String {
    "\(column),\(row),\(columns)x\(rows)"
  }
}

/// What `expect node SEL visible` and `expect node SEL clipped` say of a node's frame cut by
/// its clip.
package enum NodeShown: String, Equatable, Sendable {
  /// The node's clip cuts its frame: some cell of the frame is not shown, or none is.
  case clipped

  /// The node shows at least one cell.
  case visible
}

/// One bound of an `expect cost` statement: `bodies<=5`, or `bytes>=1`.
package struct CostBound: CustomStringConvertible, Equatable, Sendable {
  /// Which side of the limit the counter must stay on.
  package enum Side: String, Sendable {
    case maximum = "<="
    case minimum = ">="
  }

  /// The counter, one of ``StepCost/names``.
  package var counter: String

  /// The least or the most the counter may be, as `side` says.
  package var limit: Int

  package var side = Side.maximum

  package var description: String {
    "\(counter)\(side.rawValue)\(limit)"
  }
}

/// Where a pointer statement acts: a cell, written `X,Y` (column, then row), or the view a
/// selector selects.
package enum PointerTarget: CustomStringConvertible, Equatable, Sendable {
  case cell(column: Int, row: Int)
  case node(Locator)

  package var description: String {
    switch self {
    case .cell(let column, let row): "\(column),\(row)"
    case .node(let locator): locator.description
    }
  }
}

/// One executable scenario statement.
package enum Statement: Equatable, Sendable {
  case bytes([UInt8])

  /// `check [RULE...]`; an empty list runs every rule.
  case check(rules: [CheckRule])

  /// `click [MODIFIERS+][BUTTON] TARGET [at TIME]`: a press and a release of `button` on the
  /// target, with `modifiers` held.
  case click(
    button: MouseButton, modifiers: Modifiers, target: PointerTarget, time: Duration?)

  /// `double-click [MODIFIERS+][BUTTON] TARGET [at TIME]`: two clicks 100 ms apart on the
  /// target, the second press within the click interval of the first, so it carries click
  /// count 2.
  case clickTwice(
    button: MouseButton, modifiers: Modifiers, target: PointerTarget, time: Duration?)

  /// `drag [MODIFIERS+][BUTTON] TARGET to TARGET [at TIME]`: a press on the first target, a
  /// drag to the second, and a release there.
  case drag(
    button: MouseButton, modifiers: Modifiers, from: PointerTarget, to: PointerTarget,
    time: Duration?)
  case dump

  /// `event SEL NAME [VALUE]`: a described event for the one node the locator selects.
  case event(Locator, name: String, value: DescriptionValue?)

  /// `expect cell ROW,COL SPEC...`: the cell at `row`, `column` has every token of `style`,
  /// each `fg=ROLE`, `bg=ROLE`, or an attribute.
  case expectCell(row: Int, column: Int, style: [String])

  /// `expect clipboard "TEXT"`: the last text the application had the terminal sent for its
  /// clipboard, in the run so far, is `TEXT`; `""` when it had none sent.
  case expectClipboard(String)
  case expectCost([CostBound])
  /// `expect focused SEL` or `expect focused none`: the node the locator selects holds
  /// focus, or (with `nil`) no node does.
  case expectFocused(Locator?)

  /// `expect hit X,Y SEL`: a press at the cell reaches the view the locator selects, the
  /// innermost described view under the cell or the button pressed from the row beside it.
  case expectHit(column: Int, row: Int, Locator)

  /// `expect mouse-tracking none|buttons|motion`: the pointer reporting the application has
  /// asked the terminal for.
  case expectMouseTracking(PointerTracking)
  case expectNode(Locator, FrameExpectation)

  /// `expect node SEL visible` or `expect node SEL clipped`: the node the locator selects
  /// shows a cell, or its clip cuts its frame.
  case expectNodeShown(Locator, NodeShown)
  case expectScreen(rows: [String])

  /// `expect state SEL KEY VALUE`: the state `key` of the node the locator selects, which
  /// holds state its view owns, reads `value`, the rest of the line as the projection
  /// writes it (`2`, `[1, 2]`, `["a", "b"]`, `true`, `"a string"`), compared as printed.
  case expectState(Locator, key: String, value: String)
  case expectText(row: Int?, text: String)
  /// `expect ticks none|every DURATION|at DURATION`: what the earliest tick the views in
  /// sight ask for is.
  case expectTicks(TickRequirement)

  /// `expect wireframe PATH REF [at SEL]`: the screen, or the node's region, is the wireframe
  /// fence `ref` (an id or a 0-based position) of the design page at `path`.
  case expectWireframe(path: String, ref: String, locator: Locator?)

  /// `focus SEL`: move focus to the focusable view the locator selects.
  case focus(Locator)
  case key(Key)

  /// `move [MODIFIERS] TARGET [at TIME]`: the pointer moves to the target with no button
  /// held, and rests there.
  case move(modifiers: Modifiers, target: PointerTarget, time: Duration?)
  case paste(String)
  case resize(columns: Int, rows: Int)
  /// `settle`: move the views' clock from beat to beat until no view asks for a tick that
  /// comes to an end.
  case settle
  case shot(name: String)
  case tree
  case type(String)

  /// `wait DURATION`: move the views' clock on by `DURATION`, one step to each tick.
  case wait(Duration)

  /// `wheel [MODIFIERS+]up|down|left|right [N] TARGET [at TIME]`: `count` turns of the wheel
  /// over the target.
  case wheel(
    MouseScrollDirection, modifiers: Modifiers, count: Int, target: PointerTarget,
    time: Duration?)

  /// The verb as it appears in reports.
  package var verb: String {
    switch self {
    case .bytes: "bytes"
    case .check: "check"
    case .click: "click"
    case .clickTwice: "double-click"
    case .drag: "drag"
    case .dump: "dump"
    case .event: "event"
    case .expectCell: "expect cell"
    case .expectClipboard: "expect clipboard"
    case .expectCost: "expect cost"
    case .expectFocused: "expect focused"
    case .expectHit: "expect hit"
    case .expectMouseTracking: "expect mouse-tracking"
    case .expectNode, .expectNodeShown: "expect node"
    case .expectScreen: "expect screen"
    case .expectState: "expect state"
    case .expectText: "expect text"
    case .expectTicks: "expect ticks"
    case .expectWireframe: "expect wireframe"
    case .focus: "focus"
    case .key: "key"
    case .move: "move"
    case .paste: "paste"
    case .resize: "resize"
    case .settle: "settle"
    case .shot: "shot"
    case .tree: "tree"
    case .type: "type"
    case .wait: "wait"
    case .wheel: "wheel"
    }
  }
}

/// A line of a scenario file: its number (from 1) and its text, without the line ending.
package struct SourceLine: Equatable, Sendable {
  package var number: Int
  package var text: String
}

/// A statement with its source position.
package struct ScenarioLine: Equatable, Sendable {
  package var number: Int
  package var source: String
  package var statement: Statement
}

/// A parsed scenario: a header followed by an ordered list of statements.
package struct Scenario: Equatable, Sendable {
  /// The registered app name, from the `app NAME` header.
  package var app: String

  /// The `app` header's line, where a failure to set the app up is reported.
  package var appLine: SourceLine

  /// The size the app starts at, from the `size` header.
  package var viewport: Viewport

  /// The `size` header's line, if there is one; a size the app cannot take is reported there.
  package var sizeLine: SourceLine?

  /// The terminal the app runs on, from the `term` header.
  package var terminal: TerminalProfile

  /// The body, in order.
  package var lines: [ScenarioLine]

  package init(
    app: String,
    appLine: SourceLine = SourceLine(number: 1, text: ""),
    viewport: Viewport = .desktop,
    sizeLine: SourceLine? = nil,
    terminal: TerminalProfile = TerminalProfile(),
    lines: [ScenarioLine] = []
  ) {
    self.app = app
    self.appLine = appLine
    self.viewport = viewport
    self.sizeLine = sizeLine
    self.terminal = terminal
    self.lines = lines
  }
}

/// A fail-fast parse error that renders as `FILE:LINE: error: message`.
package struct ScenarioParseError: CustomStringConvertible, Equatable, Error, Sendable {
  package var file: String
  package var line: Int

  /// The offending line's text, empty when the error is about the file as a whole.
  package var source: String
  package var message: String

  package var description: String {
    "\(file):\(line): error: \(message)"
  }

  package init(file: String, line: Int, source: String = "", message: String) {
    self.file = file
    self.line = line
    self.source = source
    self.message = message
  }
}
