@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A frame around views, with a heading in its top edge that can say how their work stands.
///
/// A card takes the width it is offered, and the height of its content. In fewer rows a
/// ``ScrollView`` in it scrolls, and other views are cut.
///
/// When the heading is too long for the width, the status shrinks to its mark, then the
/// meta text goes, then the title is cut, then the `end` view and the status go.
///
/// A card with a tone keeps its ring while a view inside it has focus. The `accent` tone
/// draws the ring that a card without a tone has then. Leave the tone out where the ring
/// should show focus.
public struct Card<Content: View, Head: View, End: View>: KindView, StyledView {
  package static var role: String { "card" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("title", \.title),
      KindProp("icon", \.icon),
      KindProp("meta", \.meta),
      KindProp("status", \.status),
      KindProp("collapsible", \.isCollapsible),
      KindProp("collapsed", \.isCollapsed),
      KindProp("preview", \.preview),
      KindProp("selected", \.isSelected),
      KindProp("inset", \.isInset),
      KindProp("variant", \.variant),
    ]
  }

  /// The head's title, when the head is not a view.
  package var title: Spans?
  /// The head's icon.
  package var icon: IconName?
  /// Quiet extra information following the title.
  package var meta: Spans?
  /// The state chip in the head.
  package var status: WorkStatus?
  /// Whether the head folds the card.
  package var isCollapsible = false
  /// Whether the card starts folded.
  package var isCollapsed = false
  /// The lines shown while folded.
  package var preview: CardPreview?
  /// Whether the card is drawn with an accent ring.
  package var isSelected = false
  /// Whether the body fills the card edge to edge.
  package var isInset = false

  private var style = CardStyle.automatic
  private let content: Content
  private let head: Head
  private let end: End

  /// The look the card is sent as, `nil` for the default one.
  package var variant: CardVariant? {
    switch style.look {
    case .automatic: nil
    case .bare: .bare
    }
  }

  /// The head's title: its spans, or the view in the `header` slot.
  @ViewBuilder
  private var headTitle: some View {
    if let title {
      DrawnText(title.runs).lineLimit(1).truncationMode(.tail)
    } else {
      Slot("header", head)
    }
  }

  public var body: some View {
    EnvironmentReader { environment in
      panel(in: environment)
        .environment(\._stackAxis, nil)
    }
  }

  /// Creates a card with a view as its title, and another at the end of its heading.
  ///
  /// - Parameters:
  ///   - icon: The icon before the title, `nil` for none.
  ///   - meta: The muted words after the title, `nil` for none.
  ///   - content: The views in the card.
  ///   - header: The title.
  ///   - end: The view at the trailing end of the heading.
  public init(
    icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil,
    @ViewBuilder content: () -> Content,
    @ViewBuilder header: () -> Head,
    @ViewBuilder end: () -> End
  ) {
    self.icon = icon
    self.meta = meta?.spans
    self.content = content()
    head = header()
    self.end = end()
  }

  /// The icon a `lens.*` role implies where the head names none.
  private static func impliedIcon(_ role: String?) -> IconName? {
    switch role {
    case "lens.git.log": .branch
    case "lens.build": .terminal
    default: nil
    }
  }

  /// The card as the reference draws it, for `environment`'s roles and charset.
  ///
  /// The two looks are one tree, so what the card holds keeps its state and its focus when
  /// the style around the card changes.
  private func panel(in environment: EnvironmentValues) -> some View {
    let roles = environment.styleRoles
    let charset = environment.charset
    let isBare = style == .bare
    let isFolded = isCollapsible && isCollapsed
    let border: BorderStyle = isSelected ? .heavy : .rounded
    let ring = ringStyle(in: environment)
    let chip = _CardChip(status, in: charset, wording: environment.wording.card)
    let headIcon = icon ?? Self.impliedIcon(environment.commonProps.role)
    let head = _CardHead(
      prefix: prefixSpans(icon: headIcon, in: charset),
      // A ring's title is so already; a bare card's is an ordinary row.
      title: headTitle.kindLineLimit()
        .kindStyle(roles[.primary].merging(Style(attributes: .bold))),
      meta: mutedSpans(meta, in: charset, wording: environment.wording),
      metaWords: meta?.runs.labelText ?? "",
      end: end,
      chip: chip,
      filler: isBare ? nil : border,
      ring: ring,
      ringBase: environment.defaultStyle,
      minGap: isBare ? 2 : 3
    )
    let interior = _CardBody(
      folded: isFolded,
      previewLines: preview.map(\.lineCount),
      more: _CardMoreRow(charset: charset),
      content: content
    )
    // A row or a column shares its height between what it holds, so only a card that is in
    // none takes the whole slide's.
    return _CardFrame(
      border: border, ring: ring, isBare: isBare, isInset: isInset,
      isSlide: environment.isCarouselSlide,
      isFilling: environment.isCarouselSlide && environment._stackAxis == nil,
      heading: head, interior: _Clamped(forwardsHeight: true) { interior })
  }

  /// The ring's style: `accent` when selected, else the tone's role, and `nil` for a card
  /// with neither.
  ///
  /// ASCII has no heavy set, so a selected ring is bold there, as a heavy ring is in ASCII.
  private func ringStyle(in environment: EnvironmentValues) -> Style? {
    let roles = environment.styleRoles
    guard isSelected else {
      return environment.commonProps.tone.map { roles[$0.role] }
    }
    var ring = roles[.accent]
    if environment.charset == .ascii {
      ring.attributes.insert(.bold)
    }
    return ring
  }

  /// The disclosure and the icon, each with the cell that follows it.
  private func prefixSpans(icon: IconName?, in charset: Charset) -> [TextSpan] {
    var spans: [TextSpan] = []
    if isCollapsible {
      let mark = isCollapsed ? GlyphMark.disclosureCollapsed : .disclosureExpanded
      spans.append(
        TextSpan(mark.glyph(in: charset).beforeLabel, look: .role(.secondary)))
    }
    if let icon {
      let glyph = icon.glyph(in: charset)
      if !glyph.isNone {
        spans.append(TextSpan(glyph.beforeLabel))
      }
    }
    return spans
  }

  /// `spans` as a text draws them in `charset`, in `secondary` where they name no role of
  /// their own.
  private func mutedSpans(
    _ spans: Spans?, in charset: Charset, wording: Wording
  ) -> [TextSpan] {
    (spans?.runs ?? []).drawnAsText(in: charset, wording: wording).map { span in
      var span = span
      span.look = span.look ?? .role(.secondary)
      return span
    }
  }

  /// Shows how the work in this card stands, at the end of its heading.
  public func status(_ status: WorkStatus?) -> Self {
    setting(\.status, status)
  }

  /// Gives this card's heading a chevron, and lets ``collapsed(_:)`` fold it.
  public func collapsible(_ collapsible: Bool = true) -> Self {
    setting(\.isCollapsible, collapsible)
  }

  /// Folds this card to its heading, when it is ``collapsible(_:)``.
  public func collapsed(_ collapsed: Bool = true) -> Self {
    setting(\.isCollapsed, collapsed)
  }

  /// Draws this card's frame heavy and in the accent color.
  public func selected(_ selected: Bool = true) -> Self {
    setting(\.isSelected, selected)
  }

  /// Sets the lines this card shows while it is folded; `nil` shows none.
  public func preview(_ preview: CardPreview?) -> Self {
    setting(\.preview, preview)
  }

  /// Sets this card's content against its frame, without the blank column on each side.
  public func inset(_ inset: Bool = true) -> Self {
    setting(\.isInset, inset)
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.cardStyle
  }
}

extension Card: ButtonHosting {
  func _visitHostedChildren(_ visit: (any View) -> Void) {
    visitHosted(head, visit)
    visitHosted(end, visit)
    if !(isCollapsible && isCollapsed && preview == nil) {
      visitHosted(content, visit)
    }
  }
}

extension Card where End == EmptyView {
  /// Creates a card with a view as its title.
  ///
  /// - Parameters:
  ///   - icon: The icon before the title, `nil` for none.
  ///   - meta: The muted words after the title, `nil` for none.
  ///   - content: The views in the card.
  ///   - header: The title.
  public init(
    icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil,
    @ViewBuilder content: () -> Content,
    @ViewBuilder header: () -> Head
  ) {
    self.init(icon: icon, meta: meta, content: content, header: header) {}
  }
}

extension Card where Head == EmptyView {
  /// Creates a card with a title, and a view at the end of its heading.
  ///
  /// - Parameters:
  ///   - title: The words of the title.
  ///   - icon: The icon before the title, `nil` for none.
  ///   - meta: The muted words after the title, `nil` for none.
  ///   - content: The views in the card.
  ///   - end: The view at the trailing end of the heading.
  public init(
    _ title: some SpansConvertible,
    icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil,
    @ViewBuilder content: () -> Content,
    @ViewBuilder end: () -> End
  ) {
    self.init(icon: icon, meta: meta, content: content, header: {}, end: end)
    self.title = title.spans
  }
}

extension Card where Head == EmptyView, End == EmptyView {
  /// Creates a card with a title.
  ///
  /// - Parameters:
  ///   - title: The words of the title.
  ///   - icon: The icon before the title, `nil` for none.
  ///   - meta: The muted words after the title, `nil` for none.
  ///   - content: The views in the card.
  public init(
    _ title: some SpansConvertible,
    icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.init(title, icon: icon, meta: meta, content: content) {}
  }
}

// MARK: - Drawing

extension CardPreview {
  /// The rows a folded card shows: `auto` is ten, as the reference's is.
  fileprivate var lineCount: Int {
    switch self {
    case .auto: 10
    case .lines(let count): max(count, 0)
    }
  }
}

/// A card's ring, its head on the top edge, and its body inside; or its head over its body,
/// for a bare card.
private struct _CardFrame<Heading: View, Interior: View>: View {
  let border: BorderStyle
  let ring: Style?
  let isBare: Bool
  let isInset: Bool
  /// Whether the card is in a carousel's slide, which it tells whether it has its own ring.
  let isSlide: Bool
  /// Whether the card takes the whole height of that slide.
  let isFilling: Bool
  let heading: Heading
  let interior: Interior

  var body: some View {
    if isSlide {
      // A card inside this one is no slide.
      slide(interior.environment(\.isCarouselSlide, false))
        .layoutValue(key: CarouselSlideEdgeKey.self, value: isBare ? .ring : .own)
    } else {
      framed(interior)
    }
  }

  @ViewBuilder
  private func slide(_ content: some View) -> some View {
    if isFilling {
      framed(_CardFill(isFilling: !isBare) { content })
    } else {
      framed(content)
    }
  }

  private func framed(_ content: some View) -> some View {
    let box = Box(border: border, content: { content }, title: { heading })
      .ringStyle(ring)
      .ringless(isBare)
    return isInset ? box.unpadded() : box
  }
}

/// As tall as it is offered, or as its content while it is not filling, its content at the
/// top.
private struct _CardFill: Equatable, Layout {
  let isFilling: Bool

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let fitted =
      subviews.first?.sizeThatFits(proposal) ?? TerminalSize(columns: 0, rows: 0)
    return TerminalSize(
      columns: fitted.columns,
      rows: isFilling ? proposal.height ?? fitted.rows : fitted.rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews.first?.place(
      at: bounds.origin,
      proposal: ProposedSize(
        width: bounds.size.columns, height: bounds.size.rows, base: proposal.fractionBase)
    )
  }
}

/// The status chip in its two widths: the mark and the word, and the mark alone.
struct _CardChip {
  var full: [TextSpan] = []
  var short: [TextSpan] = []
  /// The word of a chip whose mark is a spinner, which draws both widths in place of the
  /// spans.
  var spinning: String?
  /// The word of the chip, without its mark.
  var words = ""

  /// No chip, as in the head of a card without a status.
  init() {}

  init(_ status: WorkStatus?, in charset: Charset, wording: Wording.Card) {
    guard let status else {
      return
    }
    let glyph: Glyph
    let word: String
    let role: StyleRole
    switch status {
    case .pending:
      (glyph, word, role) = (IconName.clock.glyph(in: charset), wording.pending, .pending)
    case .running:
      spinning = wording.running
      words = wording.running
      return
    case .done:
      (glyph, word, role) = (IconName.check.glyph(in: charset), wording.done, .success)
    case .failed:
      (glyph, word, role) = (IconName.xmark.glyph(in: charset), wording.failed, .error)
    case .cancelled:
      (glyph, word, role) = (
        IconName.stop.glyph(in: charset), wording.cancelled, .secondary
      )
    case .ask:
      (glyph, word, role) = (IconName.help.glyph(in: charset), wording.ask, .warning)
    }
    words = word
    full = [TextSpan(glyph.beforeLabel + word, look: .role(role))]
    short =
      glyph.isNone
      ? full
      : [TextSpan(glyph.text.filter { $0 != " " }, look: .role(role))]
  }
}

/// A card's head: the leading run, the ring between, and the trailing end, laid out by
/// ``_CardHeadLayout``.
struct _CardHead<Title: View, End: View>: View {
  let prefix: [TextSpan]
  let title: Title
  let meta: [TextSpan]
  /// The words a view around the head copies for `meta`, `nil` for the drawn text.
  var metaWords: String?
  let end: End
  let chip: _CardChip
  /// The ring's set when the head draws the ring between its runs; nil draws blank cells.
  let filler: BorderStyle?
  let ring: Style?
  /// The style around the head, which the ring merges over as the box's other sides do.
  let ringBase: Style
  let minGap: Int
  /// Whether `end` stays however short of room the head is, the title cut to make room.
  var keepsEnd = false

  var body: some View {
    let layout = _CardHeadLayout(minGap: minGap, keepsEnd: keepsEnd)
    layout {
      _Clamped { TextRows(prefix).copied(as: "").lineLimit(1).bold(false) }
      _Clamped { title }
      _ClampedWords(copyableText: metaWords ?? meta.map(\.content).joined()) {
        TextRows(meta).lineLimit(1).truncationMode(.tail).bold(false)
      }
      _Clamped { Slot("end", end).bold(false) }
      _ClampedWords(copyableText: chip.words) {
        if let word = chip.spinning {
          _SpinnerLeaf(frames: .braille, role: .accent, word: word).bold(false)
        } else {
          TextRows(chip.full).lineLimit(1).bold(false)
        }
      }
      _ClampedWords(copyableText: "") {
        if chip.spinning != nil {
          _SpinnerLeaf(frames: .braille, role: .accent).bold(false)
        } else {
          TextRows(chip.short).lineLimit(1).bold(false)
        }
      }
      _CardFiller(border: filler, ring: ring, ringBase: ringBase)
    }
  }
}

/// `content` clamped as by ``_Clamped``, and copied as `copyableText` by a view around it,
/// whatever room the head leaves it.
private struct _ClampedWords<Content: View>: View, _CopyableTextView {
  let copyableText: String
  let content: Content

  // The clamp's own body, not a view that holds one: a head is rebuilt with each beat, and
  // the words add no body to it.
  var body: some View { _Clamped { content }.body }

  init(copyableText: String, @ViewBuilder content: () -> Content) {
    self.copyableText = copyableText
    self.content = content()
  }
}

/// The run of ring between a head's leading run and its trailing end, a blank cell inside
/// each end of the run.
struct _CardFiller: Equatable, _FocusRingPart {
  typealias Body = Never

  let border: BorderStyle?
  let ring: Style?
  let ringBase: Style

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: min(proposal.height ?? 1, 1))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    guard let border, columns >= 3 else {
      return
    }
    let horizontal = border.glyphs(in: environment.charset).horizontal
    // The head sits in the title's style; the ring and its blank cells do not.
    var plain = environment.defaultStyle
    plain.attributes.remove(.bold)
    region.write(
      " " + String(repeating: horizontal, count: columns - 2) + " ",
      at: TerminalPosition(column: 0, row: 0),
      style: plain
    )
    var line = ring ?? environment.styleRoles[.border]
    if environment.drawsFocusWithinRing {
      line = environment.focusWithinRingStyle
    }
    let paint = ringBase.merging(line)
    region.write(
      String(repeating: horizontal, count: columns - 2),
      at: TerminalPosition(column: 1, row: 0),
      style: paint
    )
  }
}

/// Lays out a head's seven children: the prefix, the title, the meta, the `end` slot, the
/// chip in full, the chip's mark, and the run of ring between.
///
/// The head is one row. It takes the width it is offered when it has a trailing end (the
/// `end` slot or the chip), the chip against the right edge and the `end` slot before it,
/// and the ring fills what the leading run leaves, at least `minGap` cells. When the width
/// is short, the chip gives up its word, then the meta goes, then the title truncates, then
/// the `end` slot and the chip go.
struct _CardHeadLayout: Equatable, Layout {
  /// The cells each child takes, and whether the chip shows its word.
  private struct Plan {
    var prefix = 0
    var title = 0
    var meta = 0
    var end = 0
    var chip = 0
    var showsWord = true
    var width = 0
  }

  private static let metaGap = 2
  private static let endGap = 2

  let minGap: Int
  let keepsEnd: Bool

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard subviews.count == 7 else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let width = plan(run: proposal.width, subviews).width
    return TerminalSize(
      columns: proposal.width.map { min(width, max($0, 0)) } ?? width,
      rows: proposal.height.map { min(1, max($0, 0)) } ?? 1)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard subviews.count == 7 else {
      return
    }
    let plan = plan(run: bounds.size.columns, subviews)
    let width = bounds.size.columns
    let origin = bounds.origin
    func put(_ index: Int, at offset: Int, columns: Int) {
      let subview = subviews[index]
      let at = TerminalPosition(column: origin.column + offset, row: origin.row)
      guard columns > 0 else {
        subview.place(
          at: at, proposal: ProposedSize(width: 0, height: 0),
          clip: Rect(column: 0, row: 0, columns: 0, rows: 0))
        return
      }
      subview.place(
        at: at, proposal: ProposedSize(width: columns, height: 1),
        clip: Rect(column: at.column, row: at.row, columns: columns, rows: 1))
    }
    put(0, at: 0, columns: plan.prefix)
    put(1, at: plan.prefix, columns: plan.title)
    var leading = plan.prefix + plan.title
    if plan.meta > 0 {
      put(2, at: leading + Self.metaGap, columns: plan.meta)
      leading += Self.metaGap + plan.meta
    } else {
      put(2, at: leading, columns: 0)
    }
    let chipStart = width - plan.chip
    let endStart =
      chipStart - (plan.chip > 0 && plan.end > 0 ? Self.endGap : 0) - plan.end
    put(3, at: endStart, columns: plan.end)
    put(4, at: chipStart, columns: plan.showsWord ? plan.chip : 0)
    put(5, at: chipStart, columns: plan.showsWord ? 0 : plan.chip)
    put(
      6, at: leading, columns: plan.end + plan.chip > 0 ? max(endStart - leading, 0) : 0)
  }

  /// What each child takes in a head `run` cells wide, or as wide as it likes when `run`
  /// is nil.
  private func plan(run: Int?, _ subviews: Subviews) -> Plan {
    let one = ProposedSize(width: nil, height: 1)
    let prefix = subviews[0].sizeThatFits(one).columns
    let title = subviews[1].sizeThatFits(one).columns
    let meta = subviews[2].sizeThatFits(one).columns
    let end = subviews[3].sizeThatFits(one).columns
    let word = subviews[4].sizeThatFits(one).columns
    let mark = subviews[5].sizeThatFits(one).columns

    func right(end showsEnd: Bool, chip: Int) -> Int {
      (showsEnd ? end : 0) + chip + (showsEnd && end > 0 && chip > 0 ? Self.endGap : 0)
    }
    func width(title: Int, meta showsMeta: Bool, end showsEnd: Bool, chip: Int) -> Int {
      let leading = prefix + title + (showsMeta && meta > 0 ? Self.metaGap + meta : 0)
      let trailing = right(end: showsEnd, chip: chip)
      return trailing > 0 ? leading + minGap + trailing : leading
    }
    func plan(title: Int, meta showsMeta: Bool, end showsEnd: Bool, chip: Int, word: Bool)
      -> Plan
    {
      let natural = width(title: title, meta: showsMeta, end: showsEnd, chip: chip)
      return Plan(
        prefix: prefix, title: title, meta: showsMeta ? meta : 0, end: showsEnd ? end : 0,
        chip: chip, showsWord: word,
        width: right(end: showsEnd, chip: chip) > 0
          ? max(run ?? natural, natural) : natural)
    }

    guard let run else {
      return plan(title: title, meta: true, end: true, chip: word, word: true)
    }
    for (showsMeta, chip, showsWord) in [
      (true, word, true), (true, mark, false), (false, mark, false),
    ]
    where width(title: title, meta: showsMeta, end: true, chip: chip) <= run {
      return plan(title: title, meta: showsMeta, end: true, chip: chip, word: showsWord)
    }
    let shortened =
      keepsEnd ? [(true, mark)] : [(true, mark), (false, mark), (false, 0)]
    for (showsEnd, chip) in shortened {
      let trailing = right(end: showsEnd, chip: chip)
      let room = run - prefix - (trailing > 0 ? minGap + trailing : 0)
      if room >= min(2, title) {
        return plan(
          title: min(title, room), meta: false, end: showsEnd, chip: chip, word: false)
      }
    }
    return plan(title: 0, meta: false, end: keepsEnd, chip: 0, word: false)
  }
}

/// The row under a folded card's preview that counts the rows it leaves out.
private struct _CardMoreRow: Equatable, LeafView {
  typealias Body = Never

  let mark: String

  init(charset: Charset) {
    mark = GlyphMark.disclosureCollapsed.glyph(in: charset).beforeLabel
  }

  /// The row is placed offered as many rows as the body leaves out, and shows only the first.
  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    region.write(
      mark + environment.wording.lines.more(region.bounds.size.rows),
      at: TerminalPosition(column: 0, row: 0),
      style: environment.defaultStyle.merging(environment.styleRoles[.secondary])
    )
  }
}

/// A card's body: its content in a column, whole or, folded, cut to the preview.
private struct _CardBody<Content: View>: View {
  let folded: Bool
  let previewLines: Int?
  let more: _CardMoreRow
  let content: Content

  var body: some View {
    let layout = _CardBodyLayout(folded: folded, lines: previewLines)
    layout {
      _Clamped(forwardsHeight: true) {
        VStack { Slot(FieldRows(content, gap: 0)) }
      }
      more
    }
  }
}

/// Lays out a card's body, its column and its more-lines row.
///
/// The body takes the width it is offered. A column taller than the height offered is laid
/// out in that height, so a scroll in it scrolls there; a shorter one keeps its own height,
/// and the rows to spare go to none of its views. Folded, the body shows the first `lines` rows of the
/// column and, when the column has more, a row that counts them; folded with no preview it
/// shows nothing and counts nothing.
private struct _CardBodyLayout: Equatable, Layout {
  private struct Shape {
    var columns: Int
    /// The height the column is offered; `nil` when it is laid out at its own.
    var offered: Int?
    var shown: Int
    var hidden: Int
    var rows: Int { shown + (hidden > 0 ? 1 : 0) }
  }

  let folded: Bool
  let lines: Int?

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard subviews.count == 2 else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let shape = shape(
      width: proposal.width, height: proposal.height, base: proposal.fractionBase,
      subviews)
    return TerminalSize(
      columns: shape.columns, rows: min(shape.rows, proposal.height ?? shape.rows))
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard subviews.count == 2 else {
      return
    }
    let columns = bounds.size.columns
    let shape = shape(
      width: columns, height: bounds.size.rows, base: proposal.fractionBase, subviews)
    let origin = bounds.origin
    subviews[0].place(
      at: origin,
      proposal: ProposedSize(
        width: columns, height: shape.offered, base: proposal.fractionBase),
      clip: Rect(
        column: origin.column, row: origin.row, columns: columns, rows: shape.shown)
    )
    let moreOrigin = TerminalPosition(
      column: origin.column, row: origin.row + shape.shown)
    if shape.hidden > 0 {
      subviews[1].place(
        at: moreOrigin,
        proposal: ProposedSize(width: columns, height: shape.hidden),
        clip: Rect(
          column: moreOrigin.column, row: moreOrigin.row, columns: columns, rows: 1)
      )
    } else {
      subviews[1].place(
        at: moreOrigin, proposal: ProposedSize(width: 0, height: 0),
        clip: Rect(column: 0, row: 0, columns: 0, rows: 0))
    }
  }

  private func shape(
    width: Int?, height: Int?, base: FractionBase, _ subviews: Subviews
  ) -> Shape {
    let size = subviews[0].sizeThatFits(
      ProposedSize(width: width, height: nil, base: base))
    if !folded, let height, size.rows > height {
      let cut = subviews[0].sizeThatFits(
        ProposedSize(width: width, height: height, base: base))
      return Shape(
        columns: width ?? cut.columns, offered: height, shown: cut.rows, hidden: 0)
    }
    let natural = size.rows
    let shown = folded ? min(natural, lines ?? 0) : natural
    let counted = !folded || lines != nil
    return Shape(
      columns: width ?? size.columns, offered: nil, shown: shown,
      hidden: counted ? natural - shown : 0)
  }
}
