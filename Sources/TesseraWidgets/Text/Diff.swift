@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput

/// The changes between two versions of a text, shown in one column or with old and
/// new next to each other. Code is syntax colored, a changed line is filled, and within it
/// the words that differ stand on a stronger fill.
///
/// Long lines wrap, unless ``longLines(_:)`` cuts them or has them scroll sideways, over a bar
/// that says how far, and the two columns move together. With ``copyable(_:)`` a button puts
/// the diff on the clipboard. The diff takes the focus while its lines can be moved, and
/// whenever it can be copied, so `c` copies the diff that has the focus. Its Copy button
/// then shows that focus, and Enter and Space press it when no other view and no
/// `keyBinding` takes them.
///
/// ``TesseraCore/View/diffStyle(_:)`` picks the one column or the two. The file is not
/// named anywhere: wrap the diff in a ``Card`` titled with it.
public struct Diff: CopyNotingView, InteractiveKind, SizeAwareView, StyledView {
  package static var role: String { "diff" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("hunks", \.hunks),
      KindProp("path", \.path),
      KindProp("language", \.language),
      KindProp("mode", \.mode),
      KindProp("wrap", \.wraps),
      KindProp("scrollsSideways", \.scrollsSideways),
      KindProp("copyable", \.isCopyable),
    ]
  }

  /// The unified diff.
  @_spi(Kinds) public var text: String?
  /// The hunks, given directly; they win over the text.
  @_spi(Kinds) public var hunks: [DiffHunk] = []
  /// The file the diff is of, whose name picks the grammar. It is not drawn.
  @_spi(Kinds) public var path: String?
  /// The grammar that highlights the diff, which wins over the path's.
  @_spi(Kinds) public var language: String?
  /// How the diff is laid out.
  @_spi(Kinds) public var mode = DiffMode.auto
  /// Whether long lines wrap instead of leaving the edge.
  @_spi(Kinds) public var wraps = true
  // swiftlint:disable discouraged_optional_boolean
  /// Whether lines too long for the width scroll sideways when they do not wrap; they do
  /// without a value.
  @_spi(Kinds) public var scrollsSideways: Bool?
  // swiftlint:enable discouraged_optional_boolean
  /// Whether a button puts the diff on the clipboard.
  @_spi(Kinds) public var isCopyable = false

  package var viewState = DiffState()
  /// The words of the environment the view sits in.
  var wording = Wording()
  /// Where the graph last laid the diff out.
  package var laidOut: LaidOutGeometry?
  /// The state is brought to the width the diff has, which decides whether it takes the
  /// keys that scroll it.
  package var bodyReadsLaidOutSize: Bool { true }

  /// Whether the button stands over the diff: there is something to copy.
  package var hasCopyButton: Bool { isCopyable && hasCopyableText }

  /// With a button, what is in sight decides which of its keys act and whether the left
  /// edge shows the focus.
  package var bodyReadsLaidOutSight: Bool { hasCopyButton }

  /// Whether the button's row, the first, is out of sight.
  private var isButtonAway: Bool {
    hasCopyButton
      && laidOut.map { $0.visible.size.rows == 0 || $0.visible.origin.row > 0 } ?? false
  }

  public var body: some View {
    EnvironmentReader { environment in
      VStack(alignment: .leading, spacing: 0) {
        if hasCopyButton {
          HStack(spacing: 1) {
            Spacer()
            CopyButton(
              label: environment.wording.diff.copy,
              done: environment.wording.diff.copyDone,
              text: viewState.source,
              confirmation: viewState.copyConfirmation.legend(
                environment.wording.diff.copyDone, in: environment.wording),
              room: (laidOut?.size.columns ?? .max) - 1,
              laidOut: laidOut, before: 1,
              isFocused: environment.isFocused)
          }
        }
        DiffRows(
          diff: self, tabWidth: tabWidth(in: environment),
          isFocused: environment.isFocused,
          isMarked: environment.isFocused && takesFocus
            && (!hasCopyButton || isButtonAway))
      }
    }
  }

  /// A diff read from `text` in unified format. Each `@@` line range starts a hunk; file
  /// header lines are accepted and supply the name. A text with no `@@` line is taken as a
  /// single hunk, its lines marked `+`, `-` or space.
  public init(_ text: String) {
    self.text = text
  }

  /// A diff of `hunks`, given directly.
  public init(hunks: [DiffHunk]) {
    self.hunks = hunks
  }

  /// This diff as changes to the file `path`. Without a language, that name decides the
  /// syntax coloring; the path itself is not shown.
  ///
  /// A diff of hunks you give names the file in what ``copyable(_:)`` copies, so that
  /// `git apply` takes it: a `---` and a `+++` line in the form git writes, with
  /// `/dev/null` for the side that does not exist when the hunks add or remove the whole
  /// file. Give the path from the root of the repository. A diff read from a text is
  /// copied as that text.
  public func path(_ path: String) -> Self {
    setting(\.path, path)
  }

  /// This diff highlighted with the grammar named `language`, which wins over the path's.
  public func language(_ language: String) -> Self {
    setting(\.language, language)
  }

  /// This diff doing `longLines` with a line too long for its width. Absent this, it
  /// wraps.
  public func longLines(_ longLines: LongLines) -> Self {
    var copy = self
    copy.wraps = longLines == .wrap
    copy.scrollsSideways =
      switch longLines {
      case .cut: false
      case .scroll: true
      case .wrap: nil
      }
    return copy
  }

  /// This diff with a button over it that puts it on the clipboard, or not.
  public func copyable(_ copyable: Bool = true) -> Self {
    setting(\.isCopyable, copyable)
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
    // A style that names no layout leaves the diff's own, which a host may have sent.
    if let mode = environment.diffStyle.mode {
      self.mode = mode
    }
  }

  /// The width of a tab, which the language of the first file named decides.
  private func tabWidth(in environment: EnvironmentValues) -> Int {
    var code = Code("")
    code.language = language
    code.path = path
    return environment.codeTabWidth.cells(for: code.grammar)
  }
}

extension Diff: _CopyableTextView {
  /// The patch, as the button of ``copyable(_:)`` copies it.
  package var copyableText: String {
    hunks.isEmpty ? text ?? "" : DiffState.text(of: hunks, path: path)
  }

  package var hasCopyableText: Bool {
    hunks.isEmpty ? text?.isEmpty == false : hunks.contains { !$0.lines.isEmpty }
  }
}

// MARK: - State

extension Diff {
  package var stateDescription: [String: DescriptionValue] {
    [
      "rows": .integer(viewState.rowCount),
      "sideways": .integer(viewState.sideways.offset),
      "sidewaysMaximum": .integer(viewState.sideways.maximum),
    ]
  }

  package func makeViewState() -> DiffState {
    DiffState()
  }

  package func reconcile(
    _ state: inout DiffState, isFocused: Bool, in environment: EnvironmentValues
  ) {
    state.reconcile(
      with: self, highlighter: environment.syntaxHighlighter,
      tabWidth: tabWidth(in: environment), width: laidOut?.size.columns)
    state.copyConfirmation.expire(at: environment.now, of: state.source)
  }
}

extension Diff {
  package func noteCopy(_ state: inout DiffState, at now: Duration) {
    state.copyConfirmation.note(at: now, of: state.source)
  }

  package func tickRequirement(
    state: DiffState, in environment: EnvironmentValues
  ) -> TickRequirement {
    state.copyConfirmation.tickRequirement(in: environment)
  }
}

// MARK: - Events

extension Diff: _StaysUnderPress {}

extension Diff {
  package var takesFocus: Bool {
    hasCopyButton || viewState.sideways.canMove
  }

  package var pointerEvents: PointerInterest {
    [.wheel]
  }

  package var keyBindings: [KeyDeclaration] {
    let sideways = viewState.sideways
    var keys = sideways.keys(in: wording, isListed: false)
    // The legend has an arrow that has somewhere to go, ahead of the unweighted keys of
    // the views around.
    let arrow = KeyPattern(sideways.offset < sideways.maximum ? .right : .left)
    if let index = keys.firstIndex(where: { $0.key == arrow }) {
      keys[index].isListed = true
      keys[index].priority = 510
    }
    if hasCopyButton {
      // The legend lists `c` only while the button is out of sight.
      keys.append(
        KeyDeclaration(
          KeyPattern(.character("c")),
          label: wording.legend.buttonTitle(wording.diff.copy), event: Button.click,
          isListed: isButtonAway,
          confirmation: viewState.copyConfirmation.legend(
            wording.diff.copyDone, in: wording)))
      // The button shows the focus, so while it is in sight Enter and Space press it,
      // unless another view or the program has a use for them.
      for code in isButtonAway ? [] : [KeyCode.enter, .character(" ")] {
        keys.append(
          KeyDeclaration(
            KeyPattern(code), label: wording.legend.buttonTitle(wording.diff.copy),
            event: Button.click, isListed: false,
            isFallback: true))
      }
    }
    return keys
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard case .scroll(let direction) = pointer.kind else {
      return nil
    }
    return viewState.sideways.event(for: direction)
  }

  /// Takes a `scroll` to the left or the right, and the click of the button that copies.
  package func receive(
    _ event: DescribedEvent, state: inout DiffState, asking host: inout HostRequests
  ) -> EventDisposition {
    if event == Button.click, hasCopyButton {
      host.copy(state.source)
      return .handled
    }
    return state.moveSideways(event) ?? .ignored
  }
}

// MARK: - Cells

/// The rows of a ``Diff`` and its bar.
private struct DiffRows: Equatable, LeafView {
  /// The program's values and the state in them.
  var diff: Diff
  var tabWidth: Int
  var isFocused: Bool
  /// Whether the left edge shows the focus, as the button that does is out of sight.
  var isMarked: Bool

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.diff.viewState == rhs.diff.viewState && lhs.tabWidth == rhs.tabWidth
      && lhs.isFocused == rhs.isFocused && lhs.isMarked == rhs.isMarked
  }

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    let size = diff.viewState.size(
      of: diff, highlighter: environment.syntaxHighlighter, tabWidth: tabWidth,
      charset: environment.charset, width: proposal.width)
    return TerminalSize(
      columns: size.columns, rows: min(size.rows, proposal.height ?? .max))
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    var placed = diff.viewState
    if !placed.isPlaced(width: columns) {
      placed.reconcile(
        with: diff, highlighter: environment.syntaxHighlighter, tabWidth: tabWidth,
        width: columns)
    }
    // A bar in sight shows the focus itself.
    let isBarInSight =
      placed.hasBar && region.visibleBounds?.rowRange.contains(placed.rowCount) == true
    let drawing = DiffDrawing(
      state: placed, isMarked: isMarked && !isBarInSight, environment: environment)
    // A diff in a scroll view is as tall as its patch, and only what is in sight is drawn.
    if let seen = region.visibleBounds {
      let first = max(seen.origin.row, 0)
      let end = min(seen.origin.row + seen.size.rows, placed.rowCount)
      for row in stride(from: first, to: end, by: 1) {
        drawing.draw(row, to: &region, line: row)
      }
      if drawing.isMarked, end > first {
        region.with(Rect(column: 0, row: first, columns: 1, rows: end - first)) {
          $0.underfill(environment.styleRoles.currentRowFill(isFocused: true))
        }
      }
    }
    if placed.hasBar, placed.rowCount < region.bounds.size.rows {
      drawing.drawBar(isFocused: isFocused, to: &region, line: placed.rowCount)
    }
  }
}
