import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// One notice of a ``Toasts``, low on the screen (`toast`). A frame in the color of its tone
/// holds that tone's mark, the message, and optionally extra detail and a button.
///
/// The node takes no cells: the notice is in a passive layer, centred above the insets at
/// the window's bottom edge, so the page never moves, and it takes no focus. While the view
/// with focus is under that place, the notice is near the top instead, one row below the
/// window's edge or the insets there. Several stack, the last opened nearest the edge.
///
/// The toast tells its owner once why it is to leave, and is drawn until the owner removes
/// it: its time is up, counted from when it was first in sight, a press on the notice, or
/// its button. A time that has started runs on while the toast has no room, and goes on
/// when another view comes to draw the toast, since a ``ToastTime`` keeps it. A
/// surface that draws the toast itself counts the time itself, and never longer than the
/// tone gives a toast, or 6 seconds with a button, so there the toast leaves by then.
///
/// The notice's button only shows its chord. A toast takes no cells, and a view without cells
/// is offered no keys, so the view that holds the page and its toasts declares it.
///
/// The notice is at most 70 columns wide. A detail that does not fit beside the message goes
/// under it, cut with `…`, and a message that does not fit wraps to at most three rows. A
/// button that would leave the message less than 16 columns goes under them, at the right,
/// and only one wider than the notice is cut. The notice keeps a row clear above itself
/// even in a short window, where it then stands without its ring on the row above the insets.
/// The tone is ``Tone/success`` unless the view's tone says otherwise.
package struct Toast: KindView, StatefulView, SightAwareView {
  /// How long a toast stays once it is in sight.
  package enum Life: Equatable, Sendable {
    /// As long as its tone and its button give it.
    case standard
    case lasting(Duration)
    /// Until something ends it.
    case endless

    private static func unattended(_ tone: Tone) -> Duration {
      tone == .success ? .milliseconds(2_200) : .milliseconds(5_200)
    }

    /// The time a toast of `tone`, with a button or without, stays; `nil` for no end.
    package func duration(tone: Tone, hasButton: Bool) -> Duration? {
      switch self {
      case .standard:
        if hasButton { .seconds(10) } else { Self.unattended(tone) }
      case .lasting(let duration): max(duration, .zero)
      case .endless: nil
      }
    }

    /// The time on `surface`, where one that draws the toast itself has a longest one. It is
    /// never nothing, so that the instant the toast leaves comes after the frame it is in.
    fileprivate func duration(
      tone: Tone, hasButton: Bool, on surface: SurfaceKind
    ) -> Duration? {
      let duration = duration(tone: tone, hasButton: hasButton)
        .map { max($0, .milliseconds(1)) }
      guard surface == .described else {
        return duration
      }
      let longest = hasButton ? .seconds(6) : Self.unattended(tone)
      return duration.map { min($0, longest) } ?? longest
    }
  }

  /// The act a described surface sends for a press on the button it draws.
  private enum Act: String, PropValue {
    case act

    static var propKinds: PropKinds { .name }

    static var names: Set<String> { [act.rawValue] }

    var descriptionValue: DescriptionValue { .name(rawValue) }
  }

  private static let takeDown = DescribedEvent(name: "takeDown")
  private static let keep = DescribedEvent(name: "keep")
  private static let expire = DescribedEvent(name: "expire")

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
  package var text: String
  /// Extra text in the mono face that follows the message. Only its first line is used, and
  /// no more than 120 characters of it.
  package var sub: String?
  package var life = Life.standard

  /// The button after the message, as the program made it.
  private var button: Button?
  /// The showing the toast is: another one is a new notice, with its whole time.
  private var serial = 0
  /// When the showing was first in sight.
  private var time: ToastTime
  /// Told once that the toast is to leave.
  private var end: ((Toasts.Reason) -> Void)?

  /// A described surface has no look for a button that does nothing, so it draws none.
  private var action: Act? {
    canAct ? .act : nil
  }

  private var label: String? {
    button.map(\.spokenLabel)
  }

  private var ttl: Int? {
    guard case .lasting(let duration) = life else {
      return nil
    }
    return Int(max(duration, .zero) / .milliseconds(1))
  }

  /// The instant at which the time is up; `nil` while it has not started, or has no end.
  private var leavesAt: Duration? {
    guard let seenAt = time.seenAt, let life = viewState.life else {
      return nil
    }
    return seenAt + life
  }

  /// How long the toast stays and whether that is over, which the graph holds per node.
  package var viewState = ToastState()

  /// The button's click comes back to the toast, which takes input so that it may.
  package var pointerInterest: PointerInterest {
    .presses
  }

  package var body: some View {
    EnvironmentReader { environment in
      EmptyView().layer(
        isOpen: !hasLeft(at: environment.now),
        policy: .passive, placement: .screen(.bottom), avoidsFocus: true,
        margin: EdgeInsets(top: 1, leading: 0, bottom: 0, trailing: 0),
        clearsSafeArea: true, group: "toast",
        closeEvent: { reason in
          // A toast whose owner is out of sight, or that has no room, is shown when it can
          // be.
          reason == .anchorHidden ? Self.keep : Self.takeDown
        },
        // In the layer, so that a notice that takes the place of another keeps the layer.
        content: { noticeInPlace.id(serial) }
      )
    }
  }

  /// The notice where the view stands, without its layer.
  package var noticeInPlace: some View {
    EnvironmentReader { environment in
      ToastNotice(toast: self, tone: tone(in: environment))
    }
  }

  /// The button as the notice draws it, which leaves its click to the view that holds the
  /// layer.
  fileprivate var drawnButton: Button? {
    button.map { $0.ownStyle(.automatic).answeredByHolder(keys: $0.keys).cuttingLabel() }
  }

  /// Whether the toast has a button that does something now.
  private var canAct: Bool {
    button?.canAct ?? false
  }

  package var owedEvent: DescribedEvent? {
    viewState.isOver && !time.isTold ? Self.expire : nil
  }

  package var owesWithoutInput: Bool { true }

  /// A notice saying `text`, with `sub` in mono after it and `button` after both, that tells
  /// `end` why it is to leave. Its time counts in `time`, which the owner keeps with it:
  /// without one the time starts anew at each evaluation.
  package init(
    _ text: String, sub: String? = nil, life: Life = .standard, button: Button? = nil,
    serial: Int = 0, time: ToastTime = ToastTime(), end: ((Toasts.Reason) -> Void)? = nil
  ) {
    self.text = text
    self.sub = sub
    self.life = life
    self.button = button
    self.serial = serial
    self.time = time
    self.end = end
  }

  private func tone(in environment: EnvironmentValues) -> Tone {
    environment.commonProps.tone ?? .success
  }

  /// Ends the toast for its button.
  private func act() {
    if canAct {
      end?(.action)
    }
  }

  package func reconcile(
    _ state: inout ToastState, isFocused: Bool, in environment: EnvironmentValues
  ) {
    state.life = life.duration(
      tone: tone(in: environment), hasButton: button != nil, on: environment.surfaceKind)
    var current = self
    current.viewState = state
    state.isOver = current.hasLeft(at: environment.now)
    if state.isOver, !time.isTold {
      // A toast that a view has just come to draw is not asked what it owes: the next update
      // asks it.
      environment.wakeSignal?.wake()
    }
  }

  package func see(at now: Duration) {
    if time.seenAt == nil {
      time.seenAt = now
    }
  }

  package func hasLeft(at now: Duration) -> Bool {
    leavesAt.map { now >= $0 } ?? false
  }

  /// The toast's body is evaluated again when its time is up, which tells its owner. It
  /// moves no look, so it is asked for also where motion is off, and on a described surface,
  /// which takes the toast down itself but tells nobody.
  package func tickRequirement(
    state: ToastState, in environment: EnvironmentValues
  ) -> TickRequirement {
    time.isTold ? .none : leavesAt.map { .at($0) } ?? .none
  }

  package func receive(_ event: DescribedEvent, state: inout ToastState)
    -> EventDisposition
  {
    switch event {
    case Button.click:
      act()
    case Self.takeDown:
      end?(.closed)
    case Self.expire:
      time.isTold = true
      end?(.expired)
    default:
      // A described surface sends the act itself for a press on the button it draws.
      guard let action, event.action?.name == action.rawValue else {
        return .ignored
      }
      act()
    }
    return .handled
  }
}

extension Button {
  /// Whether a press on the button does something now, as far as the button itself says.
  fileprivate var canAct: Bool {
    disabled == nil && !isBusy
  }

  /// The button's label, or its help where it is only an icon, for a described surface.
  fileprivate var spokenLabel: String {
    title ?? ownHelp ?? ""
  }

  /// The key that does something now; `nil` when the button has none, or cannot act.
  var actingKey: KeyPattern? {
    canAct ? boundKey : nil
  }

  /// `page` with the button's chord on it, which does `action` while `isOffered`, once a
  /// press: the toast ends with it, and a repeat would act on the one under it.
  func declaringKeys<Page: View>(
    on page: Page, isOffered: Bool, wording: Wording, action: @escaping () -> Void
  ) -> KeyBindingView<Page> {
    KeyBindingView(
      content: page, chord: keys, label: legendLabel(help: ownHelp, wording: wording),
      priority: .high, scope: .always, isEnabled: isOffered, actsOnce: true,
      action: action)
  }
}

/// The time of one showing of a toast. It is with the showing and not with the view that draws
/// it, so that it goes on when another view comes to draw the toast.
package final class ToastTime {
  /// The instant the toast was first in sight, from which its time counts; `nil` until then.
  var seenAt: Duration?
  /// Whether the owner was told that the time is up.
  fileprivate var isTold = false

  package init() {}
}

/// What a toast's node knows of its time.
package struct ToastState: Equatable, Sendable {
  /// How long the toast stays once it is in sight; `nil` for no end.
  fileprivate var life: Duration?
  /// Whether the time was up when the toast was last brought up to date.
  fileprivate var isOver = false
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
      let button = toast.drawnButton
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
