import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A short-lived message shown low on the screen (`toast`). A frame in the color of its tone
/// holds that tone's mark, the message, and optionally extra detail and a button.
///
/// The node takes no cells: the notice is in a passive layer, centred above the window's
/// dock, so the page never moves, and it takes neither focus nor a key. While the view with
/// focus is under that place, the notice is on the window's second row. A window holds one
/// toast: a newer one takes the older one's place.
///
/// The notice leaves by itself: 2.2 seconds after it is first in sight with the
/// ``Tone/success`` tone, 5.2 with any other, or sooner when its time limit is shorter. A
/// toast the layout hides has not started; once started, the time runs on whether or not
/// the toast is in sight. A surface that draws the toast itself counts that time itself,
/// and is sent its page without a toast whose time is up. Tern keeps a toast with a button for
/// 6 seconds, so there such a toast has that long, whatever its tone. A press on the notice
/// takes it down at once and goes no further; a press on its button runs the action, then
/// takes it down, as the act's event does on a described surface. It stays down until its text, detail, tone, button or time limit changes, or the
/// node leaves the page and returns; a change to one that still shows makes it the newer
/// one. A toast shown again starts its own time the same way. To show the same message
/// again, give the toast a new identity each time, such as `.id(count)`.
///
/// The notice is at most 70 columns wide. A detail that does not fit beside the message goes
/// under it, cut with `…`, and a message that does not fit wraps to at most three rows. A
/// button that would leave the message less than 16 columns goes under them, at the right,
/// and only one wider than the notice is cut. The notice keeps a row clear above itself
/// even in a short window, where it then stands without its ring directly above the dock.
/// The tone is ``Tone/success`` unless the view's tone says otherwise.
@_spi(Kinds) public struct Toast: KindView, SightAwareView {
  private static let takeDown = DescribedEvent(name: "takeDown")
  private static let keep = DescribedEvent(name: "keep")

  package static var role: String { "toast" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("sub", \.sub),
      KindProp("action", \.action),
      KindProp("label", \.label),
      KindProp("ttl", \.ttl),
    ]
  }

  /// The message.
  public var text: String
  /// Extra text in the mono face that follows the message. Only its first line is used, and
  /// no more than 120 characters of it.
  public var sub: String?
  /// What the toast's button does.
  public var action: ActionName?
  /// The button's label: the act's name when `nil`.
  public var label: String?
  /// How many milliseconds the toast stays at most.
  public var ttl: Int?

  private var hint: [String] = []

  private var perform: (() -> Void)?

  /// When the toast leaves and whether it was taken down, which the graph holds per node.
  package var viewState = ToastState()

  package var stateDescription: [String: DescriptionValue] {
    ["down": .bool(viewState.isDown)]
  }

  /// The button's click comes back to the toast, which takes input so that it may.
  package var pointerInterest: PointerInterest {
    .presses
  }

  public var body: some View {
    EnvironmentReader { environment in
      EmptyView().layer(
        isOpen: !hasLeft(at: environment.now),
        policy: .passive, placement: .screen(.bottom), avoidsFocus: true,
        margin: EdgeInsets(top: 1, leading: 0, bottom: 0, trailing: 0), clearsDock: true,
        group: "toast",
        closeEvent: { reason in
          // A toast whose owner is out of sight is shown when the owner is again.
          reason == .anchorHidden ? Self.keep : Self.takeDown
        },
        content: { ToastNotice(toast: self, tone: tone(in: environment)) }
      )
    }
    .id(viewState.generation)
  }

  /// The notice where the view stands, without its layer, for the `looks` program, which
  /// draws two of them on one screen.
  @_spi(Looks) public var noticeInPlace: some View {
    EnvironmentReader { environment in
      ToastNotice(toast: self, tone: tone(in: environment))
    }
  }

  /// The button after the message, which leaves its click to the view that holds the layer.
  fileprivate var button: Button? {
    action.map { name in
      let title = label ?? name.name.prefix(1).uppercased() + name.name.dropFirst()
      return Button(title).ownStyle(.automatic).answeredByHolder(keys: hint)
        .cuttingLabel()
    }
  }

  /// A notice saying `text`, with `sub` in mono after it.
  public init(_ text: String, sub: String? = nil) {
    self.text = text
    self.sub = sub
  }

  /// This toast with a button that does `name`, labelled `label`, which runs `action`.
  public func onAction(
    _ name: ActionName, label: String? = nil, action: @escaping () -> Void
  ) -> Self {
    var toast = self
    toast.action = name
    toast.label = label
    toast.perform = action
    return toast
  }

  /// This toast with the keys of a chord on its button. It binds none of them: a toast takes
  /// no key, so they are ones the program binds.
  public func shortcutHint(_ first: String, _ more: String...) -> Self {
    setting(\.hint, [first] + more)
  }

  /// This toast leaving after `milliseconds`, when that is sooner than its tone gives it.
  public func ttl(_ milliseconds: Int?) -> Self {
    setting(\.ttl, milliseconds)
  }

  private func tone(in environment: EnvironmentValues) -> Tone {
    environment.commonProps.tone ?? .success
  }

  package func reconcile(
    _ state: inout ToastState, isFocused: Bool, in environment: EnvironmentValues
  ) {
    let shown = ToastShown(
      text: text, sub: sub, tone: tone(in: environment), action: action, label: label,
      hint: hint, ttl: ttl)
    if state.shown != shown {
      state = ToastState(shown: shown, generation: state.generation + 1)
    }
    state.life = shown.life(on: environment.surfaceKind)
  }

  package func see(_ state: inout ToastState, at now: Duration) {
    if state.seenAt == nil {
      state.seenAt = now
    }
  }

  /// A toast with no time has left before it can be in sight.
  package func hasLeft(at now: Duration) -> Bool {
    viewState.isDown || viewState.life <= .zero
      || viewState.leavesAt.map { now >= $0 } ?? false
  }

  /// The toast's body is evaluated again when its time is up, which closes its layer. It
  /// moves no look, so it is asked for also where motion is off; a described surface takes
  /// the toast down itself.
  package func tickRequirement(
    state: ToastState, in environment: EnvironmentValues
  ) -> TickRequirement {
    guard !state.isDown, environment.surfaceKind != .described,
      let leavesAt = state.leavesAt
    else {
      return .none
    }
    return .at(leavesAt)
  }

  package func receive(_ event: DescribedEvent, state: inout ToastState)
    -> EventDisposition
  {
    switch event {
    case Button.click:
      perform?()
    case Self.takeDown:
      break
    default:
      // A described surface sends the act itself for a press on the button it draws.
      guard let action, event.action(among: [action]) != nil, !state.isDown else {
        return .ignored
      }
      perform?()
    }
    state.isDown = true
    return .handled
  }
}

/// What a toast shows: a change to any of it shows the toast again, as a new one.
private struct ToastShown: Equatable, Sendable {
  var text: String
  var sub: String?
  var tone: Tone
  var action: ActionName?
  var label: String?
  var hint: [String]
  var ttl: Int?

  /// How long the toast stays on `surface` unless it is pressed or replaced.
  func life(on surface: SurfaceKind) -> Duration {
    let life: Duration =
      if surface == .described, action != nil {
        // As long as Tern keeps a toast with a button, whatever its tone.
        .seconds(6)
      } else if tone == .success {
        .milliseconds(2_200)
      } else {
        .milliseconds(5_200)
      }
    return ttl.map { min(life, .milliseconds(max($0, 0))) } ?? life
  }
}

/// When a toast leaves and whether it was taken down.
package struct ToastState: Equatable, Sendable {
  fileprivate var shown: ToastShown?
  /// Counts the changes to what the toast shows: each gives it a new layer, which takes
  /// the place of an open one and finds its own.
  fileprivate var generation = 0
  /// How long what ``shown`` says stays once it is in sight.
  fileprivate var life = Duration.zero
  /// The instant it was first in sight, from which its time counts; `nil` until then.
  fileprivate var seenAt: Duration?
  fileprivate var isDown = false

  /// The instant at which the time is up; `nil` while it has not started.
  fileprivate var leavesAt: Duration? {
    seenAt.map { $0 + life }
  }
}

/// The notice a toast's layer holds.
private struct ToastNotice: View {
  private static let maxDetailLength = 120

  let toast: Toast
  let tone: Tone

  private var mark: IconName {
    switch tone {
    case .success: .check
    case .warning: .warning
    case .error: .xmark
    default: .info
    }
  }

  private var detail: String? {
    toast.sub.flatMap { sub in
      let line = sub.prefix { !$0.isNewline }.prefix(Self.maxDetailLength)
      return line.isEmpty ? nil : String(line)
    }
  }

  var body: some View {
    EnvironmentReader { environment in
      let roles = environment.styleRoles
      let toned = roles[tone.role]
      let glyph = mark.glyph(in: environment.charset)
      let detail = detail
      let button = toast.button
      ToastLayout(hasDetail: detail != nil, hasButton: button != nil) {
        ToastFill()
        // A tone the terminal gives no style, as a hue without colour, leaves the ring to
        // the `border` role.
        _BorderRing(style: .rounded, lineStyle: toned == Style() ? nil : toned)
        TextRows(glyph.endsInGap ? String(glyph.text.dropLast()) : glyph.text)
          .style(toned)
        TextRows(toast.text).lineLimit(3).style(roles[.primary])
        if let detail {
          TextRows(detail).lineLimit(1).truncationMode(.tail)
            .style(roles[.secondary])
        }
        if let button {
          button
        }
      }
    }
    .environment(\.defaultStyle, Style())
  }
}

/// Blanks over the notice's cells, so the page does not show through it.
private struct ToastFill: Equatable, LeafView {
  typealias Body = Never

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let blanks = String(repeating: " ", count: max(region.bounds.size.columns, 0))
    for row in 0..<region.bounds.size.rows {
      region.write(blanks, at: TerminalPosition(column: 0, row: row), style: Style())
    }
  }
}

/// The layout of a notice: a fill, a ring, the mark, the message, then a detail and a button
/// when it has them.
///
/// The detail follows the message on one row when both fit whole, and goes under it
/// otherwise. The button follows the message, unless that leaves the message less than
/// ``minMessageWidth``, when it goes on the last row, at the right.
private struct ToastLayout: Layout, Equatable {
  /// Where each subview goes, from the top-leading cell of the notice.
  private struct Arrangement {
    var size: TerminalSize
    var isRinged: Bool
    var parts: [(origin: TerminalPosition, size: TerminalSize)]
  }

  private static let maxWidth = 70
  /// The fewest columns a button beside the message leaves it, or all of a shorter one.
  private static let minMessageWidth = 16

  var hasDetail: Bool
  var hasButton: Bool

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    arrange(proposal, subviews: subviews).size
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let arrangement = arrange(
      ProposedSize(width: bounds.size.columns, height: bounds.size.rows),
      subviews: subviews)
    let size = arrangement.size
    let origin = TerminalPosition(
      column: bounds.origin.column + max(bounds.size.columns - size.columns, 0) / 2,
      row: bounds.origin.row)
    let ring = arrangement.isRinged ? size : TerminalSize(columns: 0, rows: 0)
    for (index, subview) in subviews.enumerated() {
      let part =
        switch index {
        case 0: (origin: TerminalPosition(column: 0, row: 0), size: size)
        case 1: (origin: TerminalPosition(column: 0, row: 0), size: ring)
        default: arrangement.parts[index - 2]
        }
      subview.place(
        at: TerminalPosition(
          column: origin.column + part.origin.column, row: origin.row + part.origin.row),
        proposal: ProposedSize(width: part.size.columns, height: part.size.rows))
    }
  }

  private func arrange(_ proposal: ProposedSize, subviews: Subviews) -> Arrangement {
    let width = min(proposal.width ?? Self.maxWidth, Self.maxWidth)
    let unbounded = ProposedSize(width: nil, height: nil)
    let mark = subviews[2].sizeThatFits(unbounded)
    let message = subviews[3]
    let detail = hasDetail ? subviews[4] : nil
    let button = hasButton ? subviews[subviews.count - 1] : nil
    let buttonSize = button?.sizeThatFits(unbounded)
    let detailWidth = detail?.sizeThatFits(unbounded).columns ?? 0
    let lead = mark.columns + 1
    let tail = buttonSize.map { $0.columns + 2 } ?? 0
    let after = detail == nil ? 0 : detailWidth + 2

    func contents(in room: Int) -> (
      size: TerminalSize, message: TerminalSize, inline: Bool, isButtonUnder: Bool
    ) {
      let natural = message.sizeThatFits(unbounded)
      if natural.rows <= 1, lead + natural.columns + after + tail <= room {
        return (
          TerminalSize(columns: lead + natural.columns + after + tail, rows: 1), natural,
          true, false
        )
      }
      let isButtonUnder =
        buttonSize != nil
        && room - lead - tail < min(Self.minMessageWidth, natural.columns)
      let beside = isButtonUnder ? 0 : tail
      let messageRoom = max(room - lead - beside, 1)
      // Beside a button the message keeps its least columns, so that the size given here,
      // offered again, leaves the button where it is.
      let least =
        isButtonUnder || buttonSize == nil
        ? 0 : min(Self.minMessageWidth, natural.columns)
      var wrapped = message.sizeThatFits(ProposedSize(width: messageRoom, height: nil))
      wrapped = TerminalSize(
        columns: max(min(wrapped.columns, messageRoom), least), rows: wrapped.rows)
      var columns = lead + max(wrapped.columns + beside, min(detailWidth, room - lead))
      var rows = wrapped.rows + (detail == nil ? 0 : 1)
      if isButtonUnder, let buttonSize {
        columns = max(columns, buttonSize.columns)
        rows += 1
      }
      return (
        TerminalSize(columns: min(columns, room), rows: rows), wrapped, false,
        isButtonUnder
      )
    }

    // A ring and the blank inside it take two columns a side and a row above and below;
    // without the ring the blanks stay.
    var content = contents(in: max(width - 4, 1))
    var inset = (columns: 2, rows: 1)
    if proposal.height.map({ content.size.rows + 2 > $0 }) == true {
      inset = (columns: 1, rows: 0)
      content = contents(in: max(width - 2, 1))
    }

    let top = TerminalPosition(column: inset.columns, row: inset.rows)
    let messageColumn = top.column + lead
    var parts = [
      (origin: top, size: mark),
      (
        origin: TerminalPosition(column: messageColumn, row: top.row),
        size: content.message
      ),
    ]
    if detail != nil {
      let column =
        content.inline ? messageColumn + content.message.columns + 2 : messageColumn
      let row = content.inline ? top.row : top.row + content.message.rows
      let columns = min(detailWidth, inset.columns + content.size.columns - column)
      parts.append(
        (
          origin: TerminalPosition(column: column, row: row),
          size: TerminalSize(columns: max(columns, 0), rows: 1)
        ))
    }
    if let buttonSize {
      let columns = min(buttonSize.columns, content.size.columns)
      let origin =
        content.isButtonUnder
        ? TerminalPosition(
          column: top.column + content.size.columns - columns,
          row: top.row + content.size.rows - 1)
        : TerminalPosition(
          column: messageColumn + content.message.columns + (content.inline ? after : 0)
            + 2,
          row: top.row)
      parts.append((origin: origin, size: TerminalSize(columns: columns, rows: 1)))
    }
    return Arrangement(
      size: TerminalSize(
        columns: content.size.columns + 2 * inset.columns,
        rows: content.size.rows + 2 * inset.rows),
      isRinged: inset.rows > 0, parts: parts)
  }
}
