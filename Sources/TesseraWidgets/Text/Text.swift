import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A run of text, from a plain string or from spans with their own styles.
///
/// A text draws in the theme's `primary` role under whatever style the views around it set
/// and its spans carry. It measures in terminal cells at grapheme boundaries. Under a nil
/// width proposal each source line is one row. At any finite width each source line wraps
/// at spaces: a word moves to the next row when it fits there whole, and a word wider than
/// the row breaks between graphemes, never inside one. The spaces at a break are dropped, so
/// a wrapped row neither ends nor starts with them; a source line's leading spaces stay while
/// its first word fits after them. A grapheme wider than the whole width draws as `…` on a
/// row of its own, and a zero width draws nothing on one row per source line. Text reports
/// its widest row.
///
/// The rows Text shows are bounded by a finite height and by a line limit, the smaller of
/// the two. When rows are hidden, the last shown row holds the rest of its source line
/// unwrapped and is cut and marked with `…` (`~` in the ASCII charset) where the truncation
/// mode says; when only later source lines are hidden, the row ends in the mark. Hidden lines
/// that are all empty, such as the row after a trailing newline, earn no mark. A tail cut
/// that falls inside a word ends after the last whole word before it, when that word fits a
/// row whole and has another word before it, and the mark stands against the words it joins.
/// Text lays out again at the size it is given, so a smaller final rectangle than the one it
/// measured gets a marked cut, not a silent clip.
///
/// `lineLimit(_:)` and `truncationMode(_:)` set the
/// limit and the cut for every text under a view; a text's own setting overrides them.
public struct Text: Equatable, KindView, LeafView {
  /// Text draws its cells itself.
  public typealias Body = Never

  package static var role: String { "text" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("wrap", \.wrap),
      KindProp("truncationMode", \.truncation),
      KindProp("lineLimit", \.lineLimit),
      KindProp("measure", \.measure),
      KindProp("cite", \.cite),
      KindProp("sources", \.showsSources),
    ]
  }

  /// The cells of a `measure: prose` line.
  private static let proseWidth = 80

  /// The text, in its spans.
  package var text: Spans
  /// How the text breaks into lines.
  package var wrap: TextWrap?
  /// Where characters are left out when the text is too long.
  package var truncation: TruncationMode?
  /// The most lines the text shows.
  package var lineLimit: Int?
  /// How long the text's lines may grow.
  package var measure: TextMeasure?
  /// How the sources the spans cite look.
  package var cite: TextCite?
  // swiftlint:disable discouraged_optional_boolean
  /// Whether the numbered list of cited sources is drawn under the text.
  package var showsSources: Bool?
  // swiftlint:enable discouraged_optional_boolean
  /// Whether the text takes the primary role where nothing around it set a style; a caller
  /// that styles every run it draws, blanks apart, turns it off.
  var inheritsPrimary = true
  /// Whether the spans are already as a text draws them, keycaps spelled and icons
  /// resolved, so that the text only lays them out; a caller that builds its own icon spans
  /// sets it.
  var isDrawn = false

  /// Whether the private-use characters of a run with no form stay outside a Nerd Font, as
  /// the text a program writes keeps them. A text made as a kind's words are made, from
  /// ``SpansConvertible``, loses them there.
  var keepsPrivateUse = true

  /// The source text: every span's content, joined in order.
  public var content: String { text.plainText }

  /// The styled spans the text is made of, in order.
  public var spans: [TextSpan] { text.runs }

  /// Whether each source line keeps one row.
  private var keepsLines: Bool { wrap == TextWrap.none }

  /// Creates text of one span, `content` drawn in `style`.
  public init(_ content: String, style: Style = Style()) {
    text = Spans([TextSpan(content, style: style)])
  }

  /// Creates text that draws `spans` in order as one line of styled runs.
  public init(_ spans: TextSpan...) {
    text = Spans(spans)
  }

  /// Creates text that draws `spans` in order as one line of styled runs.
  public init(_ spans: [TextSpan]) {
    text = Spans(spans)
  }

  /// Creates text of `text`: a substring, a span, or ``Spans``.
  public init(_ text: some SpansConvertible) {
    self.text = text.spans
  }

  /// Creates the text a kind draws for its own words, which lose the private-use
  /// characters no icon draws.
  @_spi(Kinds) public init(words: Spans) {
    text = words
    keepsPrivateUse = false
  }

  // MARK: Measuring

  /// Whether the style of `span` holds only what a run's tokens say: bold, italic, dim,
  /// struck through, and the underline of a link. A color of its own has no token.
  private static func isSaidByTokens(_ span: TextSpan) -> Bool {
    var rest = span.style
    rest.attributes.subtract([.bold, .italic, .dim, .strikethrough])
    if span.look?.role == .accent {
      rest.underlineStyle = .none
    }
    return rest == Style()
  }

  private static func width(of spans: [TextSpan]) -> Int {
    spans.reduce(0) { $0 + width(of: $1.content) }
  }

  private static func width(of text: String) -> Int {
    text.reduce(0) { $0 + terminalCellWidth(of: String($1)) }
  }

  /// `spans` with a line break wherever a row of `width` cells fills: breaking anywhere, a
  /// space that would open a row dropped, and a keycap moved whole to the next row.
  private static func broken(_ spans: [TextSpan], every width: Int) -> [TextSpan] {
    guard width > 0 else {
      return spans
    }
    var result = spans
    var column = 0
    for index in spans.indices {
      result[index].content = ""
      if spans[index].form == .keycap {
        let cap = Self.width(of: spans[index].content)
        if column + cap > width, column > 0 {
          result[index].content = "\n"
          column = 0
        }
        result[index].content += spans[index].content
        column += cap
        continue
      }
      for character in spans[index].content {
        if character.endsTextLine {
          result[index].content.append(character)
          column = 0
          continue
        }
        let cells = terminalCellWidth(of: String(character))
        if column + cells > width, column > 0 {
          result[index].content.append("\n")
          column = 0
          if character == " " {
            continue
          }
        }
        result[index].content.append(character)
        column += cells
      }
    }
    return result
  }

  /// The description as the text stands in `environment`: the limit and the cut set on the
  /// views around it, where it sets none of its own, and the need for its cells where it
  /// draws in a style that no token of a run says. What the kind around it sets itself is
  /// left to the surface that draws the kind, and a kind's own words are sent as the kind
  /// says them.
  package func viewDescription(in environment: EnvironmentValues) -> ViewDescription {
    var text = self
    let cuts = keepsLines || (lineLimit ?? environment.lineLimit ?? 0) > 0
    // A surface draws a text with a cut and nothing else on one line; this one wraps.
    if wrap == nil, !cuts {
      text.truncation = nil
    }
    guard keepsPrivateUse else {
      return text.viewDescription
    }
    if lineLimit == nil, environment.lineLimit != environment.kindLineLimit {
      text.lineLimit = environment.lineLimit
    } else if lineLimit == 0 {
      text.lineLimit = nil
    }
    if truncation == nil, cuts, environment.truncationMode != .tail {
      text.truncation = environment.truncationMode
    }
    var description = text.viewDescription
    description.needsCells =
      environment.defaultStyle != environment.kindStyle
      || spans.contains { !Self.isSaidByTokens($0) }
    return description
  }

  /// This text broken into lines by `wrap`: by word by default.
  public func wrap(_ wrap: TextWrap) -> Self {
    setting(\.wrap, wrap)
  }

  /// This text cut by `mode` where it does not fit: at the end by default. How the text
  /// breaks into lines stays as it is; for one line, add `lineLimit(1)`. A terminal that
  /// draws views itself has no `clip` and ends such a cut in `…`.
  public func truncationMode(_ mode: TruncationMode) -> Self {
    setting(\.truncation, mode)
  }

  /// This text clamped to `limit` lines, the last ending in an ellipsis. `nil`, or zero,
  /// shows every line, whatever limit is set around the text.
  public func lineLimit(_ limit: Int?) -> Self {
    setting(\.lineLimit, limit ?? 0)
  }

  /// This text with its lines capped by `measure`.
  public func measure(_ measure: TextMeasure) -> Self {
    setting(\.measure, measure)
  }

  /// This text asking for the sources its spans cite as `look`: a chip by default. A span
  /// carries no citation, so the text draws the same either way.
  @_spi(Kinds) public func cite(_ look: TextCite) -> Self {
    setting(\.cite, look)
  }

  /// This text asking for the numbered list of the sources its spans cite under it, or not.
  /// A span carries no citation, so the text draws no list either way.
  @_spi(Kinds) public func sources(_ show: Bool = true) -> Self {
    setting(\.showsSources, show)
  }

  /// The rows of `spans`, cut as a kind that shows words cuts: ending a clamped text
  /// after its last whole word, with the mark against the words it joins and in the style of
  /// the span it falls in. A text that breaks anywhere is cut anywhere too.
  private func rows(_ spans: [TextSpan]) -> TextRows {
    var text = TextRows(spans)
    text.cutsAtWords = wrap != .character
    text.breaksAnywhere = wrap == .character
    return text
  }

  /// The cells the text takes in `proposal`.
  public func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    let width = cells(offered: proposal.width)
    // A style takes no cells, so measuring leaves it as it is.
    let (blocks, environment) = layout(
      width: width, height: proposal.height, environment: environment)
    var size = TerminalSize(columns: 0, rows: 0)
    for block in blocks {
      let fitted = fit(block, width: width, height: proposal.height, environment)
      size = TerminalSize(
        columns: max(size.columns, fitted.columns), rows: size.rows + fitted.rows)
    }
    return size
  }

  /// Draws the text in the cells of `region`.
  public func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    let bounds = region.bounds.size
    let width = cells(offered: bounds.columns) ?? bounds.columns
    var (blocks, environment) = layout(
      width: width, height: bounds.rows, environment: environment)
    if inheritsPrimary {
      environment.defaultStyle = environment.styleRoles[.primary].merging(
        environment.defaultStyle)
    }
    // One block lays out in the whole region, so it is measured only where it is drawn.
    if blocks.count == 1, width == bounds.columns {
      var blockState: Void = ()
      blocks[0].render(in: &region, state: &blockState, environment: environment)
      return
    }
    var row = 0
    for block in blocks {
      guard row < bounds.rows else {
        break
      }
      let rows = fit(block, width: width, height: bounds.rows - row, environment).rows
      let area = Rect(
        origin: TerminalPosition(column: 0, row: row),
        size: TerminalSize(columns: width, rows: rows))
      region.with(area) { part in
        var blockState: Void = ()
        block.render(in: &part, state: &blockState, environment: environment)
      }
      row += rows
    }
  }

  // MARK: Environment

  /// The width the text lays out in when `offered` cells are on offer: capped at the prose
  /// measure when it has one.
  private func cells(offered: Int?) -> Int? {
    guard measure == .prose else {
      return offered
    }
    return min(offered ?? Self.proseWidth, Self.proseWidth)
  }

  private func fit(
    _ block: TextRows, width: Int?, height: Int?, _ environment: EnvironmentValues
  ) -> TerminalSize {
    var state: Void = ()
    return block.sizeThatFits(
      ProposedSize(width: width, height: height), state: &state, environment: environment)
  }

  // MARK: Blocks

  /// The rows a `lines` limit leaves: none for zero, and the environment's own when the
  /// text sets none.
  private func rowLimit(_ environment: EnvironmentValues) -> Int? {
    guard let lineLimit else {
      return environment.lineLimit
    }
    return lineLimit > 0 ? lineLimit : nil
  }

  /// The pieces the text lays out in `width` cells and `height` rows, and the environment
  /// each lays out in: the cut the text asks for and the rows a piece may take, which is
  /// one for a kept line. Only what differs is written, so that a text with nothing of its
  /// own copies nothing.
  private func layout(
    width: Int?, height: Int?, environment: EnvironmentValues
  ) -> ([TextRows], EnvironmentValues) {
    let limit = rowLimit(environment)
    var environment = environment
    if let truncation, truncation != environment.truncationMode {
      environment.truncationMode = truncation
    }
    let pieceLimit = keepsLines ? 1 : limit
    if pieceLimit != environment.lineLimit {
      environment.lineLimit = pieceLimit
    }
    let drawn = drawnSpans(environment)
    if keepsLines {
      var lines = lines(of: drawn)
        .map { directories(of: $0, within: width, environment) }
      let shown = max(min(limit ?? lines.count, height ?? lines.count), 1)
      if lines.count > shown {
        // The last piece holds the lines with no row too, so that it draws their mark.
        let hidden = lines[shown...].flatMap { [TextSpan("\n")] + $0 }
        lines.removeLast(lines.count - shown)
        lines[shown - 1] += hidden
      }
      return (lines.map(rows), environment)
    }
    var broken = drawn
    if wrap == .character, let width {
      broken = Self.broken(drawn, every: width)
    }
    if limit == 1 {
      broken = directories(of: broken, within: width, environment)
    }
    return ([rows(broken)], environment)
  }

  /// The spans split into one run of spans for each source line.
  private func lines(of spans: [TextSpan]) -> [[TextSpan]] {
    var lines: [[TextSpan]] = [[]]
    for span in spans {
      let parts = span.content.split(
        omittingEmptySubsequences: false, whereSeparator: \.endsTextLine)
      for (index, part) in parts.enumerated() {
        if index > 0 {
          lines.append([])
        }
        var piece = span
        piece.content = String(part)
        lines[lines.count - 1].append(piece)
      }
    }
    return lines
  }

  // MARK: Forms

  /// The spans as they draw: keycaps padded and spelled, icons followed by their gap, paths
  /// split at their last `/`, and, for a kind's words, a private-use character that no icon
  /// draws gone.
  private func drawnSpans(_ environment: EnvironmentValues) -> [TextSpan] {
    // A program's own runs with no form draw as they are, so they are not built again.
    guard !isDrawn, !keepsPrivateUse || spans.contains(where: { $0.form != nil }) else {
      return spans
    }
    return spans.drawnAsText(
      in: environment.charset, wording: environment.wording,
      keepsPrivateUse: keepsPrivateUse)
  }

  /// `line` with whole leading directories of its first path replaced by one `…/` while the
  /// line is wider than `width` and the cut is in the middle.
  private func directories(
    of line: [TextSpan], within width: Int?, _ environment: EnvironmentValues
  ) -> [TextSpan] {
    guard environment.truncationMode == .middle, let width,
      let index = line.firstIndex(where: { $0.form == .path }),
      Self.width(of: line) > width
    else {
      return line
    }
    let mark = environment.charset == .ascii ? "~/" : "…/"
    let parts = line[index].content.split(
      separator: "/", omittingEmptySubsequences: false
    )
    .dropLast()
    var result = line
    for dropped in parts.indices.map({ $0 + 1 }) {
      result[index].content = mark + parts.dropFirst(dropped).map { $0 + "/" }.joined()
      if Self.width(of: result) <= width {
        break
      }
    }
    return result
  }
}

extension Text: _CopyableTextView {
  package var copyableText: String { content }
}

/// A ``Text`` inside the drawing of another kind: it is not described, so a reader finds
/// the kind once, and like the kind's other words it shows no private-use character
/// outside a Nerd Font.
struct InnerText: Equatable, LeafView {
  private var text: Text

  init(_ text: Text) {
    self.text = text
    self.text.keepsPrivateUse = false
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    text.sizeThatFits(proposal, state: &state, environment: environment)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    text.render(in: &region, state: &state, environment: environment)
  }
}
