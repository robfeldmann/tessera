import TesseraTerminalCore
import TesseraTerminalInput

/// What a described view is, for a surface that draws its kinds itself.
///
/// A description is neutral: its role and prop names are the view's own vocabulary, and its
/// values are typed (a width is a count of cells, text is a list of spans), never a wire
/// encoding. An emitter for one protocol reads it and spells it in that protocol's terms, so a
/// second emitter for another protocol can read the same value. A view's slots and children
/// are not part of its description: ``ViewGraph/describedNodes()`` finds them.
package struct ViewDescription: Equatable, Sendable {
  /// The kind of thing the view is, such as `row`, `rule`, or `button`.
  package var role: String

  /// The name a person reads for the view, such as a button's title; `nil` when it has none.
  package var label: String?

  /// The view's parameters, under the names it gives them.
  package var props: [String: DescriptionValue]

  /// Whether the view looks as the props cannot say, so a surface that has no other way to
  /// show it takes its cells.
  package var needsCells = false

  /// Describes a view as `role`, with an optional `label` and its `props`.
  package init(
    role: String,
    label: String? = nil,
    props: [String: DescriptionValue] = [:]
  ) {
    self.role = role
    self.label = label
    self.props = props
  }
}

/// A part of a described view that a tool can address on its own: a tab of a strip, a row of
/// a table, a title of a menu bar.
///
/// A kind draws its parts as one run of cells and has no node for each, so a tool that
/// addresses nodes by role and label reads the parts from the kind: each has a role of its
/// own, which is never the role of a kind, a label, and the cells it covers.
package struct DescribedPart: Equatable, Sendable {
  /// Where a press on a part lands.
  package enum Press: Equatable, Sendable {
    /// The middle of the part's rect.
    case middle
    /// This cell, in the same coordinates as the part's rect.
    case cell(TerminalPosition)
    /// Nowhere: the part's cells all hold another target, so a press on them is not a
    /// press on the part.
    case nowhere
  }

  /// The kind of part, such as `tab` or `menuRow`.
  package var role: String

  /// The name a person reads for the part: a tab's title, a table row's key.
  package var label: String

  /// The cells the part covers, in the described view's own coordinates, whose origin is
  /// the view's top-left cell.
  package var rect: Rect

  /// The part's state and place, under the names the kind gives them: whether a tab is
  /// active, the index of a row.
  package var props: [String: DescriptionValue]

  /// Where a press on the part lands: the middle of ``rect`` unless the part says otherwise.
  ///
  /// A part names a cell when the cells it covers hold a target of another meaning: the
  /// label of a tree row, not the chevron at its start; a cell of a table row that is not a
  /// button. It names none when other targets cover all of its cells.
  package var press: Press

  /// The name of the event that what the part opens sends, for a part a press only opens a
  /// menu from: a key that sends that event reaches what the press leads to.
  package var leadsTo: String?

  /// The cell a press on the part lands on, or `nil` when ``press`` is ``Press/nowhere``.
  package var pressCell: TerminalPosition? {
    switch press {
    case .middle:
      TerminalPosition(
        column: rect.origin.column + rect.size.columns / 2,
        row: rect.origin.row + rect.size.rows / 2)
    case .cell(let cell): cell
    case .nowhere: nil
    }
  }

  /// A part of the given `role` and `label` that covers `rect` of its view.
  package init(
    role: String,
    label: String,
    rect: Rect,
    props: [String: DescriptionValue] = [:],
    press: Press = .middle,
    leadsTo: String? = nil
  ) {
    self.role = role
    self.label = label
    self.rect = rect
    self.props = props
    self.press = press
    self.leadsTo = leadsTo
  }
}

/// A typed value of a description's prop.
package enum DescriptionValue: Equatable, Sendable {
  /// A flag.
  case bool(Bool)
  /// A count of terminal cells: a width, a height, a gap.
  case cells(Int)
  /// A count or an index that is not a measure of cells.
  case integer(Int)
  /// Several values, in the order the view gave them.
  case list([Self])
  /// One of the view's own named options, spelled as its Swift case: an alignment's `top`, a
  /// tone's `warning`.
  case name(String)
  /// A fractional number, such as a progress between 0 and 1.
  case number(Double)
  /// Named fields, each with its value: a column's title and width, a tree node's label and
  /// children. A field that is absent has no entry.
  case record([String: Self])
  /// Text as styled runs.
  case spans([TextSpan])
  /// A plain string that is not text a person reads as content: an identifier, a URL.
  case string(String)
}

/// A view that gives a description of itself to a described surface.
///
/// A described view still draws itself into cells through its `body`. The walk that builds
/// the described tree reads ``viewDescription`` instead and never sends the view's own cells:
/// it continues into the view only through the ``Slot`` markers its body places, or, for a
/// structural view such as a stack, through the children it holds.
package protocol DescribedView: View {
  /// What this view is.
  var viewDescription: ViewDescription { get }

  /// Whether the view takes focus: a field, a list or a pane does; a button does not, and
  /// is reached by the key it declares.
  ///
  /// The graph leaves a focusable view out of the focus order while it is hidden or has no
  /// room, though one a scroll view only has scrolled away stays in it, and reads this from
  /// the view's current value after each update.
  var isFocusable: Bool { get }

  /// Whether the view is a control, one a person drives, whether or not it takes anything
  /// now: a disabled button is one, and a line of text is none.
  var isControl: Bool { get }

  /// The keys the view handles, each with its key legend label and the described event it
  /// sends to ``receive(_:)``.
  ///
  /// A view that takes no focus is offered a key it declares while it is visible, or while
  /// it is a button a scroll view alone has scrolled out of sight, after the focused view
  /// and its ancestors have ignored it; the buttons scrolled away come after every visible
  /// view and before the program's key bindings, and take no key a scroll view that holds
  /// them declares. A view that takes focus is offered its keys only while it is focused or holds
  /// the focused view; while any view on screen takes focus, one has it, from the first
  /// layout on, unless every such view is held by a scroll view the user moved last.
  var declaredKeys: [KeyDeclaration] { get }

  /// The keys this view answers for, whether or not they are on offer: a host does not act
  /// on one itself while the view is visible. The keys of ``declaredKeys`` unless the view
  /// says otherwise, as a disabled button does, which still shows its key.
  ///
  /// Routing and the key legend do not read this.
  var ownedKeys: [KeyPattern] { get }

  /// Whether the view takes every key and paste while it is visible, as an open menu does.
  ///
  /// The graph reads this from the view's current value after each update. Of the visible
  /// views that capture input, the last in document order is offered each key and paste
  /// first, as the focused view is, and answers it: the event it has is received, and the
  /// input goes no further, whether the view had an event for it or not. No other view is
  /// offered it, the app's `apply(_:)` does not see it, and Tab does not move focus. Ctrl-C
  /// is not captured, so an app that quits on it stays leavable. While it captures, the keys
  /// the graph reports as declared, which the key legend reads, are this view's alone, and
  /// the focused view, unless it is this one, keeps focus and draws as unfocused, its
  /// `isFocused` reading `false`.
  /// A view that does not capture is unaffected. Pointer input is not captured.
  var capturesInput: Bool { get }

  /// Whether the view keeps its declared keys while a scroll view has scrolled it wholly
  /// out of sight, as a button does.
  ///
  /// Such a view is offered its keys after every visible view and listed among the
  /// declared keys as not drawn. The views below it are not offered keys while it is
  /// scrolled away, nor are those below a view that declares keys or captures input, which
  /// answers for what it holds whether or not it is in sight, so a scroll view inside such
  /// a view keeps no button's keys. A view that notes what it copies is the exception: the
  /// keys it declares leave its Copy button its own. By default the view does not keep them.
  var keepsKeysWhileScrolledAway: Bool { get }

  /// The part of the view to bring into sight while it is focused, in its own coordinates,
  /// such as a list's chosen row; `nil` for its whole frame.
  ///
  /// After a layout the graph moves the scroll ports that hold the focused view to show
  /// this part: when focus lands on the view, after it shows the view; when the part moves,
  /// unless a turn of the wheel moved it; and when a layout hides it, as a resize can. A
  /// port the user moved last, or the program since, stays unless the view moved the part
  /// on an event it took. A port stays on an axis where the part covers its viewport. The
  /// graph reads the part from the view's current value and holds it to the view's frame.
  /// By default the view answers `nil`.
  var revealRect: Rect? { get }

  /// The pointer input the view asks for: presses, motion, the wheel, presses outside it.
  ///
  /// The graph offers a pointer event only to a view that asks for its kind, and asks the
  /// terminal to report the pointer only while a visible view asks for something. It reads
  /// this from the view's current value after each update.
  var pointerInterest: PointerInterest { get }

  /// Whether a press on the view's label, as on a field's, is one on the view: see
  /// ``_PressLabelView``.
  ///
  /// `true` for a view a press does the same to wherever it lands, as a button, a switch or
  /// a row that is one thing. `false`, the default, for a view where the place pressed says
  /// something, as a text input, a slider, a calendar, a list or a strip of tabs: its label
  /// gives it the focus and sends it nothing.
  var actsOnLabelPress: Bool { get }

  /// Whether an event of a layer this view owns, handed down to it or asking it to close
  /// the layer, goes on to the owner of this view's own layer when this view declines it.
  /// By default it goes no further. The Escape of a `.shared` layer is a key, sent to the
  /// layer's owner alone and never passed on.
  ///
  /// A view that draws one level of a layered control, as a menu's ring draws one level of
  /// its submenus, hands down what it declines so that the control's own owner gets it.
  var handsDownDeclinedEvents: Bool { get }

  /// Whether the keys the program put on this view, and on nothing else beside it, are
  /// offered to the layer this view owns, after the layer's own.
  ///
  /// By default they are kept from it as the page's keys are.
  var offersLayerItsProgramKeys: Bool { get }

  /// Whether this view takes the later presses of a click it acted on although it has moved
  /// or shrunk from under the pointer, as a trace pressed twice does that folds a run, or
  /// whose code wraps to fewer rows.
  ///
  /// The view then gets a position outside its cells, so it answers the press for what the
  /// first one chose. A press on a layer that opened over the view, or on another view that
  /// covers it at the cell or came there since the first press, does not reach it. By
  /// default no such press reaches a view, as ``activates(by:)`` says.
  var keepsClick: Bool { get }

  /// The described event the view sends itself when focus arrives at it, or `nil` when it
  /// sends none, as a list with no chosen row sends the choice of its first.
  ///
  /// The graph hands the event to ``receive(_:)`` once the view is focused and drawn as
  /// focused, however focus came: the focus keys, the first layout, the program, or a
  /// focused view taking focus back from another that left or stopped capturing input. A
  /// press that gives the view focus sends none, since the press says what it chooses. The
  /// graph reads the event from the view's current value after the update that focus
  /// arrived in, and sends it once for each arrival. By default the view sends none.
  var focusEvent: DescribedEvent? { get }
  /// What the view is as a Tab stop, such as `divider`, which the key legend says Tab
  /// leads to; `nil` for a view with no name of its own, which leaves it to the program's.
  var tabStopName: String? { get }
  /// The cells beyond each edge of the view where a press reaches it as though on it, ahead
  /// of what is drawn there; none by default. A sibling that has such cells of its own and
  /// is drawn there keeps the press.
  ///
  /// The view draws nothing in them, and they are cut to the frame of the view around it.
  /// Only a view that asks for pointer input has them: its ``pointerInterest`` says for
  /// what, and the position a ``PointerEvent`` carries there lies outside the view. A turn
  /// of the wheel passes them by.
  var hitOutsets: EdgeInsets { get }

  /// Whether a primary press on the blank row directly above or below the view presses it,
  /// as an app can ask of its buttons, when `environment` is the view's.
  ///
  /// The graph looks for such a view only when no view took the press. It looks one row
  /// below the press first, then one row above, and stops at the innermost view there that
  /// answers `true` or asks for presses. The press goes to a view that answers `true` when
  /// every cell of the pressed row across the view's visible width is blank, and carries
  /// its true position, a row outside the view. A view answers for its enabled form too: a
  /// disabled one that answers `true` asks for no presses, so it takes none and leaves none
  /// to a view on the other side. A release on such a row counts as on the view too, as
  /// ``PointerEvent/isOnPressedView`` says. By default the view answers `false`.
  func takesNearPresses(in environment: EnvironmentValues) -> Bool

  /// Takes a described event the view's node was sent, and says whether it did.
  ///
  /// This is the one place a kind changes the app's state: it writes through the app's
  /// ``Binding`` or calls the app's closure, as the kind's controlled contract says, and
  /// answers ``EventDisposition/handled``. In cells the graph routes a key or a paste to
  /// the view, which only turns it into a described event that arrives here, so a surface
  /// that sends events itself reaches the same code. An event the kind does not take, by
  /// name or by value, is answered ``EventDisposition/ignored`` and changes nothing.
  ///
  /// A view in a layer is not under the layer's owner, so no event goes up to it on its
  /// own. When a view of a layer makes an event and no view up to the layer's root takes
  /// it, the graph hands the event to the owner's `receive`, and to no view around the
  /// owner: so a row of a menu drawn in a layer chooses, though the kind that opened the
  /// menu keeps its state. The key or the mouse event itself goes no further than the
  /// layer. An owner in an inert view, or one that takes no input, as a disabled kind, is
  /// handed nothing. Of the two views, the one that made the event says whether it
  /// ``activates(by:)``.
  func receive(_ event: DescribedEvent) -> EventDisposition

  /// Takes a described event as ``receive(_:)`` does, and may ask something of the host,
  /// such as to put text on the clipboard.
  ///
  /// This is what the graph calls. A kind that asks something of the host implements this in
  /// place of ``receive(_:)``; by default it calls ``receive(_:)`` and asks nothing. What
  /// the view asks counts only when it answers ``EventDisposition/handled``. The graph hands
  /// it to the host when a key, a press, a drag or a release brought the event about, or
  /// when the host sent the event to the view itself; a movement of the pointer, a turn of
  /// the wheel, a paste, and focus arriving put nothing on the clipboard.
  ///
  /// A ``StatefulView`` implements ``StatefulView/receive(_:state:asking:)`` instead: the
  /// graph calls that one and never this one, because ``StatefulView/receive(_:state:)``,
  /// which it calls by default, has no request to pass on.
  func receive(
    _ event: DescribedEvent, asking host: inout HostRequests
  ) -> EventDisposition

  /// The described event `input` sends to this view while it is focused or holds the
  /// focused view, or `nil` when it sends none.
  ///
  /// This covers input a declaration cannot spell, such as a paste or a typed character.
  /// The graph hands the event to ``receive(_:)``. For a key this gives no event for, the
  /// graph sends the event of the first of ``declaredKeys`` that matches it, so a view
  /// that adds paste here keeps its declared keys. By default the view gives no event.
  func describedEvent(for input: InputEvent) -> DescribedEvent?

  /// The described event `pointer` sends to this view, or `nil` when it sends none.
  ///
  /// The graph hands the event to ``receive(_:)``, so a click and the key that does the
  /// same end in the same model. `pointer` carries its position relative to the view's
  /// top-left cell, from which the view works out which of its parts was hit. By default
  /// the view gives no event.
  func describedEvent(for pointer: PointerEvent) -> DescribedEvent?

  /// Which part of the view the pointer, resting at `pointer`, is over, or `nil` when the
  /// view draws nothing otherwise there: a row, a title, a button's whole face.
  ///
  /// The number is the view's own: it reads the part back from its body's
  /// ``EnvironmentValues/hoveredPart`` to draw it. The graph asks only a view that asks for
  /// ``PointerInterest/hover``, after each movement and each layout, and brings the view up
  /// to date only when the answer changes, so a move inside one part costs nothing. What
  /// hover draws must not change the size of anything. By default the view has no part.
  func hoverPart(at pointer: PointerEvent) -> Int?

  /// Whether a view that asks for ``PointerInterest/hover`` draws it in `environment`, its
  /// own; where it does not, the graph takes it as not asking. `true` unless the view says
  /// otherwise, as a table does whose rows take no press.
  func drawsHover(in environment: EnvironmentValues) -> Bool

  /// When the view's body is to be evaluated again as time passes, in `environment`, its
  /// own; never, unless the view says so.
  ///
  /// A view whose body draws from ``EnvironmentValues/now`` declares it here. The graph
  /// asks after each evaluation of the body and after each layout, and heeds the answer
  /// while a cell of the view is in sight, or, for a view whose own frame has no cells,
  /// while nothing hides it. One that is hidden, or has cells that are all clipped or
  /// scrolled away, is brought up to date when it comes back instead. An instant evaluates
  /// this view's body, and neither the root nor any view that did not ask for it.
  func tickRequirement(in environment: EnvironmentValues) -> TickRequirement

  /// What this view is where it stands in `environment`: ``viewDescription``, unless the
  /// view takes props from the views around it.
  func viewDescription(in environment: EnvironmentValues) -> ViewDescription

  /// Whether `event`, which a press or its release sent this view, acts for the app, as a
  /// row's activation or a chosen menu item does, rather than choosing, moving or folding
  /// something in the view. A button's click does not: a button that replaces itself on
  /// its cell takes a quick second press, as in AppKit and browsers.
  ///
  /// An act can put a different view under the pointer, as a card opened over a row or a
  /// page changed by a menu does. After one, a later press of the same click on that cell
  /// reaches no view once this view has left it, so a double press acts once and the view
  /// that came does not take a press meant for the one that went. After a press that does
  /// not act, such a press reaches the view now there as a single press. By default no
  /// event acts.
  func activates(by event: DescribedEvent) -> Bool

  /// The parts of this view a tool can address, each with the cells it covers, when the
  /// view fills `size` cells and draws with `charset`.
  ///
  /// A part is for tools only: it takes no focus and no event of its own, and a press on
  /// its cells reaches this view, which works out the part from the position as it does for
  /// any press. By default the view has none.
  func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
}

extension DescribedView {
  /// A view that takes no focus.
  package var isFocusable: Bool {
    false
  }

  /// A view that takes focus or presses as it is now.
  package var isControl: Bool {
    isFocusable || pointerInterest.contains(.presses)
  }

  /// A view that captures no input.
  package var capturesInput: Bool {
    false
  }

  /// A view that lists no key while it is scrolled out of sight.
  package var keepsKeysWhileScrolledAway: Bool {
    false
  }

  /// A view brought into sight whole.
  package var revealRect: Rect? {
    nil
  }

  /// A view that declares no key.
  package var declaredKeys: [KeyDeclaration] {
    []
  }

  /// The keys the view declares.
  package var ownedKeys: [KeyPattern] {
    declaredKeys.map(\.key)
  }

  /// A view that asks for no pointer input.
  package var pointerInterest: PointerInterest {
    []
  }

  /// A view its label only gives the focus.
  package var actsOnLabelPress: Bool {
    false
  }

  /// A view that hands nothing on.
  package var handsDownDeclinedEvents: Bool {
    false
  }

  /// A layer that keeps every key of the program's.
  package var offersLayerItsProgramKeys: Bool {
    false
  }

  /// A view with no name of its own as a Tab stop.
  package var tabStopName: String? {
    nil
  }

  /// A view that sends nothing when focus arrives.
  package var focusEvent: DescribedEvent? {
    nil
  }

  /// A view reached on its own cells alone.
  package var hitOutsets: EdgeInsets {
    .zero
  }

  /// A view that a click leaves with its cells.
  package var keepsClick: Bool {
    false
  }

  /// The view's own description, wherever it stands.
  package func viewDescription(in environment: EnvironmentValues) -> ViewDescription {
    viewDescription
  }

  /// A view pressed on its own cells alone.
  package func takesNearPresses(in environment: EnvironmentValues) -> Bool {
    false
  }

  /// A view that takes no event, such as a stack.
  package func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }

  /// A view that asks nothing of the host.
  package func receive(
    _ event: DescribedEvent, asking host: inout HostRequests
  ) -> EventDisposition {
    receive(event)
  }

  /// A view whose only keys are the ones it declares.
  package func describedEvent(for input: InputEvent) -> DescribedEvent? {
    nil
  }

  /// A view that takes no pointer event.
  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    nil
  }

  /// A view that draws the same under the pointer.
  package func hoverPart(at pointer: PointerEvent) -> Int? {
    nil
  }

  /// A view that draws hover everywhere it asks for it.
  package func drawsHover(in environment: EnvironmentValues) -> Bool {
    true
  }

  /// A view that draws the same whatever the time.
  package func tickRequirement(in environment: EnvironmentValues) -> TickRequirement {
    .none
  }

  /// The pointer input the view asks for in `environment`, its own: nothing of the
  /// pointer's movements inside ``View/hoverEffectDisabled(_:)``.
  ///
  /// What asks the terminal for movements, finds what the pointer rests on, or offers a
  /// movement reads this and not ``pointerInterest``, so no view checks for itself.
  package func pointerInterest(in environment: EnvironmentValues) -> PointerInterest {
    var interest = pointerInterest
    if environment.isHoverEffectDisabled {
      interest.subtract([.hover, .hoverWithin, .motion])
    }
    if interest.contains(.hover), !drawsHover(in: environment) {
      interest.remove(.hover)
    }
    return interest
  }

  /// A view none of whose events acts for the app.
  package func activates(by event: DescribedEvent) -> Bool {
    false
  }

  /// A view with no parts a tool addresses.
  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    []
  }
}
