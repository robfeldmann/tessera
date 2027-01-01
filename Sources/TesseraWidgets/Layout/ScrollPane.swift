@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// What a ``ScrollView`` or the pane of a split asks of the scroll view under it, and where its
/// parts lie over the rows in sight.
struct ScrollPane: Equatable {
  /// A part drawn over the rows in sight.
  enum Part {
    case bottom
    case gap
    case tag
    case top
  }

  /// The layout value that marks a part among the scroll view's subviews.
  enum PartKey: LayoutValueKey {
    static let defaultValue: Part? = nil
  }

  /// Whether the rows at the edges beyond which content goes on are quiet.
  let fades: Bool
  /// Whether the view follows its end, and says so with the pill once it let go.
  let sticks: Bool
  let noun: ScrollNoun?
  /// The most rows the view takes, whatever it is offered.
  let mostRows: Int?
  /// Whether a greatest height, in rows or as a fraction, holds the view to its content.
  var isLimited = false
  /// Whether the view offers its content the height it is offered, as the pane of a split
  /// does. Content that keeps to that height does not scroll, and a
  /// scroll view inside it then has the edge of the box to itself.
  var fillsOffer = false
  /// The words of the tag over the rows. A pane that neither fades nor sticks has none.
  var wording = Wording()

  /// Where `part` lies over the viewport of `port`, from its first cell, or `nil` where it
  /// has nothing to show.
  func frame(of part: Part, over port: ScrollPort) -> Rect? {
    let size = port.viewportSize
    guard size.columns > 0, size.rows > 0 else {
      return nil
    }
    let isAbove = port.offset.row > 0
    let isBelow = port.offset.row < port.maximumOffset.row
    switch part {
    case .bottom:
      return isBelow
        ? Rect(column: 0, row: size.rows - 1, columns: size.columns, rows: 1) : nil
    case .tag:
      return ScrollTag(over: port, in: self).map { tag in
        Rect(
          column: size.columns - tag.blankAfter - tag.columns, row: size.rows - 1,
          columns: tag.columns, rows: 1)
      }
    case .gap:
      return ScrollTag(over: port, in: self).flatMap { tag in
        tag.blankAfter > 0
          ? Rect(
            column: size.columns - tag.blankAfter, row: size.rows - 1,
            columns: tag.blankAfter, rows: 1) : nil
      }
    case .top:
      // In a view of one row, one recolour is enough for both edges.
      return isAbove && !(isBelow && size.rows == 1)
        ? Rect(column: 0, row: 0, columns: size.columns, rows: 1) : nil
    }
  }
}

/// What the end of the last row in sight says of the content below it: the pill of a view
/// that let go of its end, or the chip of one with fading edges.
struct ScrollTag: Equatable {
  /// The least columns the row under the tag keeps for its own text beside a noun.
  private static let leastText = 5

  /// Whether the tag leads back to an end the view follows.
  let isPill: Bool
  /// What stands beside the arrow; `nil` for the arrow alone.
  let words: String?
  /// What a press does, for one who hears the screen.
  let label: String

  /// The cells blank between the tag and the right side of the view: one for a pill beside
  /// a ring. A chip ends in a blank of its own.
  let blankAfter: Int

  /// The cells the tag takes: the arrow, its words a blank beside it, and a cap or a blank
  /// at each end.
  var columns: Int {
    3 + (words.map { cellWidth(of: $0) + 1 } ?? 0)
  }

  /// The tag over the viewport of `port`; `nil` where there is none.
  init?(over port: ScrollPort, in pane: ScrollPane) {
    let count: Int
    if pane.sticks {
      guard let anchor = port.anchor, !anchor.isFollowing else {
        return nil
      }
      count = anchor.newBelow
    } else {
      guard pane.fades, port.offset.row < port.maximumOffset.row else {
        return nil
      }
      count = port.childrenBelow
    }
    self.init(
      isPill: pane.sticks, count: count, noun: pane.noun?.name(of: count),
      size: port.viewportSize, blankAfter: pane.sticks && port.isBesideRing ? 1 : 0,
      wording: pane.wording.scroll)
  }

  /// The tag counting `count` things called `noun`, over a view of `size`; `nil` where the
  /// view is too small to hold one.
  init?(
    isPill: Bool, count: Int, noun: String?, size: TerminalSize, blankAfter: Int,
    wording: Wording.Scroll
  ) {
    // What the tag and the row under it have to share.
    let columns = size.columns - blankAfter
    guard columns >= 6, size.rows > 0 else {
      return nil
    }
    self.blankAfter = blankAfter
    self.isPill = isPill
    label = (isPill ? wording.goToNewest : wording.pageDown)(count, noun)
    // The chip's leading blank is one of the columns its row keeps.
    let lead = isPill ? 0 : 1
    let counted = isPill ? wording.newBelow : wording.moreBelow
    /// Whether `words` leave `text` cells of their row to what is under them.
    func fits(_ words: String, leaving text: Int) -> Bool {
      columns - (cellWidth(of: words) + 4) + lead >= text
    }
    guard size.rows > 1, columns >= 12 else {
      words = nil
      return
    }
    if count > 0, let noun, columns >= 20 {
      let long = counted(count, noun)
      if fits(long, leaving: Self.leastText) {
        words = long
        return
      }
    }
    let short = count > 0 ? counted(count, nil) : isPill ? nil : wording.more
    words = short.flatMap { fits($0, leaving: 0) ? $0 : nil }
  }

  /// The tag's cells, its words underlined while the pointer is over it.
  func line(isHovered: Bool, in environment: EnvironmentValues) -> RowLine {
    let arrow = IconName.chevronDown.glyph(in: environment.charset)
    let hover = Style(underlineStyle: .single)
    if isPill {
      let text = words.map { arrow.beforeLabel + $0 } ?? arrow.text
      var line = RowLine.capped(
        text, fill: .solid(.accent), role: .accent, in: environment)
      // The caps share the words' run where they share their style.
      if isHovered, let words,
        let index = line.runs.firstIndex(where: {
          $0.text.contains(words)
        })
      {
        let run = line.runs[index]
        let parts = run.text.split(
          separator: words, maxSplits: 1, omittingEmptySubsequences: false)
        line.runs.replaceSubrange(
          index...index,
          with: [
            RowRun(text: String(parts[0]), style: run.style),
            RowRun(text: words, style: run.style.merging(hover)),
            RowRun(text: String(parts[1]), style: run.style),
          ])
      }
      return line
    }
    let style = environment.styleRoles[.secondary]
    var line = RowLine()
    line.append(" ", style)
    if let words {
      line.append(words, isHovered ? style.merging(hover) : style)
      line.append(" ", style)
    }
    line.append(arrow.beforeLabel, style)
    return line
  }
}

/// The row at an edge of a ``ScrollView`` beyond which its content goes on, in `secondary`.
struct ScrollFade: Equatable, _BlankLeafView, _LayoutValueProvider {
  typealias Body = Never

  let part: ScrollPane.Part

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    Recolor(.secondary).sizeThatFits(proposal, state: &state, environment: environment)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    Recolor(.secondary).render(in: &region, state: &state, environment: environment)
  }

  func _layoutValue(for key: ObjectIdentifier) -> Any? {
    key == ObjectIdentifier(ScrollPane.PartKey.self) ? part : nil
  }
}

/// The blank cell between a pill and the ring beside its view, over whatever the row
/// reaches there. A press on it goes to what is under it.
struct ScrollTagGap: Equatable, _BlankLeafView, _LayoutValueProvider {
  typealias Body = Never

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    region.write(" ", at: TerminalPosition(column: 0, row: 0), style: Style())
  }

  func _layoutValue(for key: ObjectIdentifier) -> Any? {
    key == ObjectIdentifier(ScrollPane.PartKey.self) ? ScrollPane.Part.gap : nil
  }
}

/// The pill or the chip of a ``ScrollView``: a button that takes no focus, as the End key and
/// Page Down do what a press on it does.
struct ScrollTagButton: DescribedView, _LayoutValueProvider {
  private static let click = DescribedEvent(name: "click")
  private static let press = DescribedEvent(name: "press")

  let pane: ScrollPane
  /// Reads the port the scroll view drew at its last layout.
  let port: () -> ScrollPort?
  /// Moves the scroll view as one of its keys does.
  let move: (DescribedEvent) -> EventDisposition

  var viewDescription: ViewDescription {
    ViewDescription(role: "button", label: tag?.label)
  }

  var pointerInterest: PointerInterest {
    [.hover, .presses]
  }

  var body: some View {
    ScrollTagCells(pane: pane, port: port)
  }

  private var tag: ScrollTag? {
    port().flatMap { ScrollTag(over: $0, in: pane) }
  }

  /// What the key declares that does the same.
  private var key: DescribedEvent {
    DescribedEvent(name: "scroll", value: .string(pane.sticks ? "end" : "pageDown"))
  }

  func hoverPart(at pointer: PointerEvent) -> Int? {
    0
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    switch pointer.kind {
    case .press(.left): Self.press
    case .release(.left), .release(nil):
      pointer.pressEvent == Self.press && pointer.isOnPressedView ? key : nil
    default: nil
    }
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    switch event {
    case Self.press: .handled
    case Self.click, key: move(key)
    default: .ignored
    }
  }

  func _layoutValue(for key: ObjectIdentifier) -> Any? {
    key == ObjectIdentifier(ScrollPane.PartKey.self) ? ScrollPane.Part.tag : nil
  }

  func _hasSameLayoutValues(as other: any View) -> Bool {
    other is Self
  }
}

/// The cells of a ``ScrollTagButton``, read from the port as it is when the frame is drawn:
/// what they say is only known once the scroll view has laid out.
private struct ScrollTagCells: Equatable, LeafView {
  typealias Body = Never

  let pane: ScrollPane
  let port: () -> ScrollPort?

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.pane == rhs.pane
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: max(proposal.width ?? 0, 0), rows: max(proposal.height ?? 1, 0))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    guard let port = port(), let tag = ScrollTag(over: port, in: pane) else {
      return
    }
    var column = 0
    for run in tag.line(isHovered: environment.hoveredPart != nil, in: environment).runs {
      region.write(
        run.text, at: TerminalPosition(column: column, row: 0), style: run.style)
      column += cellWidth(of: run.text)
    }
  }
}
