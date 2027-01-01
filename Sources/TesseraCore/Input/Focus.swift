import TesseraTerminalBuffer
import TesseraTerminalInput

/// Which way focus moves through the focus order.
package enum FocusDirection: Equatable, Sendable {
  /// To the focusable view before the focused one, from the first to the last.
  case backward
  /// To the focusable view after the focused one, from the last to the first.
  case forward
}

/// One change of the graph's focus: the view that held it, the view that holds it now, and
/// why it moved.
package struct FocusChange: Equatable, Sendable {
  /// Why focus moved.
  package enum Cause: Equatable, Sendable {
    /// An arrow key, or the letter that stands for it, in a group of
    /// ``View/focusGroup()``.
    case arrow
    /// A click on a focusable view.
    case click
    /// No view had focus and a view that takes focus is on screen, as at launch, so the
    /// graph gave focus to the view that has it by default: the first view on screen, in
    /// document order, that prefers default focus, or else the first one. A view
    /// held by a scroll view the user moved last is passed over, so a view the user scrolls
    /// into sight takes focus only from Tab or a click.
    case defaultFocus
    /// The topmost layer closed. Focus went back to the view that had it when the layer
    /// opened, or, when that view is gone, to the default focus of what is below.
    case layerClosed
    /// A layer that takes focus opened. Focus went to the view in it that has it by
    /// default, or to the layer's owner when no view in it takes focus.
    case layerOpened
    /// The pane that held focus collapsed. Focus went to the first view of the next pane in
    /// sight, else of the one before, else to none, or to the owner of the layer the panes
    /// are in.
    case paneCollapsed
    /// A collapsed pane opened while nothing had focus, or as focus left another pane for
    /// it, and the view that had focus when the pane collapsed took it back.
    case paneReopened
    /// A call to ``ViewGraph/focus(_:)`` or ``ViewGraph/advanceFocus(_:)``, or a focus value
    /// the program set to the name of a view, as ``View/focused(_:equals:)`` gives one.
    case programmatic
    /// The focused view stopped taking focus: it was removed, hidden, disabled, made inert,
    /// or given no room. Focus went to its nearest neighbor in the group of
    /// ``View/focusGroup()`` it was in, else to the view that has it by default, as for
    /// ``defaultFocus``, or to none when no such view is on screen. A focused view scrolled
    /// out of sight keeps focus.
    case removed
    /// A screen stack went back to a screen it had covered. Focus went to the view that had
    /// it on that screen, or, when that view is gone, to the screen's default.
    case screenReturned
    /// A screen stack showed a screen it had not held. Focus went to the screen's default.
    case screenShown
    /// Tab or Shift-Tab.
    case tab
  }

  /// The view that held focus, or `nil` when none did.
  package var from: NodeIdentity?

  /// The view that holds focus now, or `nil` when none does.
  package var to: NodeIdentity?

  /// Why focus moved.
  package var cause: Cause

  /// A change from `from` to `to` because of `cause`.
  package init(from: NodeIdentity?, to: NodeIdentity?, cause: Cause) {
    self.from = from
    self.to = to
    self.cause = cause
  }
}

/// The step of routing at which a view takes an event, or would.
package enum DispatchStage: Equatable, Sendable {
  /// For a key, an ancestor of the focused view; for a pointer event, a view that holds
  /// the first view under the pointer that was offered it.
  case ancestor
  /// The view that took the press a drag or a release follows.
  case captured
  /// A view of an open layer that stands beside the focused view, or the layer's owner,
  /// which is offered the layer's keys before the focused view and before Tab moves focus.
  case companion
  /// A view off the focus chain that declares the key: a visible view, or a button a scroll
  /// view alone has scrolled out of sight, which comes after every visible view and takes
  /// no key a scroll view that holds it declares.
  case declared
  /// The focused view.
  case focused
  /// The graph itself, which moved focus for Tab or Shift-Tab, for an arrow in a group of
  /// ``View/focusGroup()``, or for a press on a focusable view that no view took; or
  /// which kept the repeats of a held letter that moved focus from the field it moved to.
  case focusMove
  /// The graph itself, for the repeats of a key whose press acts once, as
  /// ``KeyDeclaration/actsOnce`` says.
  case held
  /// The innermost view under the pointer that asks for the event.
  case hit
  /// The graph itself, for a move of the pointer that no view took and that the terminal
  /// reports only so views can draw what is under it.
  case hover
  /// For a key or a paste, the visible view that captures input, which takes every one.
  case inputCapture
  /// A view a primary press on its label reached: see ``_PressLabelView``.
  case label
  /// An open layer, which kept an event no view in it took from the page and the program;
  /// or the owner of a layer, which was sent the event that closes it, or took an event a
  /// view of the layer made and nothing in the layer took.
  case layer
  /// A view on the row directly below or above a primary press on blank cells that no view
  /// took, which takes presses on the rows beside it: see
  /// ``DescribedView/takesNearPresses(in:)``.
  case near
  /// A view that asks for presses outside it, offered a press elsewhere before the views
  /// under the pointer.
  case outside
  /// A key a view declares as the program's, which no view of the kinds took: a key the
  /// program declares with `keyBinding`, or a scroll view's key, which comes after all the
  /// others. Offered after the focused view, the views that hold it, and every visible view
  /// that declares the key.
  case program
  /// The graph itself, for the release of a key whose press was taken, which no view took.
  case release
}

/// What ``ViewGraph/dispatch(_:)`` did with one input event.
package struct DispatchRecord: Equatable, Sendable {
  /// The event dispatched.
  package var event: InputEvent

  /// What the graph answered: ``EventDisposition/ignored`` sends the event on to the
  /// application.
  package var disposition: EventDisposition

  /// The view that took the event; `nil` when the event was ignored or the graph moved
  /// focus.
  package var handler: NodeIdentity?

  /// The step at which the event was taken; `nil` when it was ignored.
  package var stage: DispatchStage?

  /// The described event the handler received; `nil` when no view took the event.
  package var describedEvent: DescribedEvent?

  /// Every view offered the event, in the order offered, the handler last.
  package var path: [NodeIdentity]

  /// For a pointer event, the node under the pointer and every node that holds it,
  /// innermost first; empty for any other event or when the pointer is on no node.
  package var hitPath: [NodeIdentity]

  /// Whether the event is a press of Ctrl-C that no view took, which ends a program that
  /// runs in a terminal of its own.
  ///
  /// No open layer keeps Ctrl-C back. A repeat, a release, and Ctrl-Shift-C do not count.
  package var isUntakenInterrupt: Bool {
    guard case .key(let key) = event, key.kind == .press,
      key.standard.code == .character("c"),
      key.modifiers.subtracting([.capsLock, .numLock]) == .control
    else {
      return false
    }
    return disposition == .ignored
  }

  /// Whether the event is a press of Ctrl-Z that no view took, which pauses a program that
  /// runs in a terminal of its own, unless ``ViewGraph/ownsKey(_:)`` says a view owns the
  /// key.
  ///
  /// A layer that keeps the key back from the page has not taken it. A repeat, a release,
  /// and Ctrl-Shift-Z do not count.
  package var isUntakenPause: Bool {
    guard case .key(let key) = event, key.kind == .press,
      key.standard.code == .character("z"),
      key.modifiers.subtracting([.capsLock, .numLock]) == .control
    else {
      return false
    }
    return describedEvent == nil
  }

  /// A record of `event` and what became of it.
  package init(
    event: InputEvent,
    disposition: EventDisposition,
    handler: NodeIdentity? = nil,
    stage: DispatchStage? = nil,
    describedEvent: DescribedEvent? = nil,
    path: [NodeIdentity] = [],
    hitPath: [NodeIdentity] = []
  ) {
    self.event = event
    self.disposition = disposition
    self.handler = handler
    self.stage = stage
    self.describedEvent = describedEvent
    self.path = path
    self.hitPath = hitPath
  }
}

/// A key a visible view, or a button a scroll view alone has scrolled out of sight,
/// declares, with where routing would offer it to that view.
package struct DeclaredKey: Equatable, Sendable {
  /// The view that declares the key, or for the graph's own Tab and arrows, at
  /// ``DispatchStage/focusMove``, the view it leads to.
  package var node: NodeIdentity

  /// The declaration.
  package var declaration: KeyDeclaration

  /// Where the view stands in routing: ``DispatchStage/inputCapture`` for a view that
  /// captures input, ``DispatchStage/focused``, ``DispatchStage/ancestor`` for a view on
  /// the focus chain, ``DispatchStage/program`` for a key the program declares,
  /// ``DispatchStage/focusMove`` for the Tab the graph lists itself and the arrows of a
  /// ``View/focusGroup()``, ``DispatchStage/layer`` for the Escape that closes an open
  /// layer, whose view is the layer's owner, and otherwise ``DispatchStage/declared``.
  package var stage: DispatchStage

  /// Whether routing offers the key to the declaring view only while it is focused or
  /// holds the focused view, which is so for a view that takes focus.
  package var requiresFocus: Bool

  /// The key `declaration` of the view `node`, offered at `stage`.
  package init(
    node: NodeIdentity, declaration: KeyDeclaration, stage: DispatchStage,
    requiresFocus: Bool
  ) {
    self.node = node
    self.declaration = declaration
    self.stage = stage
    self.requiresFocus = requiresFocus
  }
}

/// A view that holds the program's own keys or a library fallback's, which routing offers
/// after every other view has passed on them.
///
/// The keys are not ``DescribedView/declaredKeys``: those are offered to a view by where it
/// stands in focus, and a program's key never beats a key a kind or a button declares, so
/// routing visits these views in a step of their own, ``DispatchStage/program``. Such a view
/// is no described view: it holds no kind, so it is no node of the described tree and no
/// link of the focus chain. A view that only declares keys is structural, and layout,
/// drawing and the described tree look through it; a view that is also a layout view, as a
/// scroll view is, is not looked through.
package protocol _ProgramKeyView: View {
  /// The keys the program declares on this view, each with the event it sends to
  /// ``receive(_:)``.
  var programKeys: [KeyDeclaration] { get }

  /// The keys this view answers for, whether or not they are on offer: a host does not act
  /// on one itself while the view is visible. The keys of ``programKeys`` unless the view
  /// says otherwise.
  var ownedKeys: [KeyPattern] { get }

  /// Whether the keys are offered only while the focused view is this view or below it, and
  /// not whenever the view is visible.
  var isFocusScoped: Bool { get }

  /// Whether the keys are the library's fallback rather than the program's.
  ///
  /// Routing offers a fallback's keys after every key the program declares: first to the
  /// fallbacks that hold the focused view, innermost first. A key none of those declares
  /// goes to the first fallback in sight that declares it, in the order the walk finishes the
  /// views, innermost first, and to the views that hold that one, whatever
  /// ``isFocusScoped`` says. `false` unless the view says otherwise.
  var keysAreFallback: Bool { get }

  /// Takes the event a key of ``programKeys`` sends.
  func receive(_ event: DescribedEvent) -> EventDisposition
}

extension _ProgramKeyView {
  package var ownedKeys: [KeyPattern] { programKeys.map(\.key) }

  package var keysAreFallback: Bool { false }
}

extension DeclaredKey {
  /// The keys the key legend lists for `declared`, in the order it lists them.
  ///
  /// The Escape that closes an open layer, at ``DispatchStage/layer``, comes last, and is
  /// left out when a view in the layer declares an Escape that is listed or draws one.
  ///
  /// While a view captures input, only its keys are listed, as routing offers nothing else.
  /// Otherwise only the keys a companion layer answers, those of the focused view and of the
  /// views that hold it, and those of the views that routing offers a key whatever has focus
  /// are listed, as routing offers them: a companion layer's first, then the focused view's,
  /// then those of the views that hold it innermost first, then the rest in
  /// document order, the buttons a scroll view alone has scrolled out of sight after every
  /// visible view, without a key a scroll view that holds them declares. A key a visible
  /// view draws on screen, and that routing offers the key to, is left out unless the
  /// focused view or a view that holds it declares the same key, which routing reaches
  /// first and which the drawn one does not do. A key two declarations share is listed
  /// once, at its first. The Tab the graph lists itself, at ``DispatchStage/focusMove``,
  /// comes after the views' keys, and the keys a program declares after it, in the order
  /// routing offers them: routing answers Tab before any of the program's. The keys of a
  /// scroll view that routing offers after the program's are listed before them, so the way
  /// to quit stays last. While the graph lists Tab, no other declaration of it is listed or
  /// drawn but a companion layer's, as the graph takes the key. A key that is not listed,
  /// because another entry stands for it, is left out, and still holds its key against a
  /// declaration of the same key further out, which routing never reaches. The key of a
  /// closed menu's row (``KeyDeclaration/isListedWithProgram``) is listed among the
  /// program's keys: in the place of a `keyBinding` with the same key, which the row takes
  /// the key from, and before them all otherwise. Ctrl-`_` is left out too when another
  /// listed key of the same view has its label: it is the key for a terminal that cannot
  /// send the other.
  ///
  /// The arrows the graph lists for a ``View/focusGroup()``, also at
  /// ``DispatchStage/focusMove``, come right after the focused view's keys.
  package static func legendKeys(from declared: [Self]) -> [Self] {
    let captured = declared.filter { $0.stage == .inputCapture }
    guard captured.isEmpty else {
      var seen: [KeyPattern] = []
      return captured.filter { key in
        guard !seen.contains(key.declaration.key) else {
          return false
        }
        seen.append(key.declaration.key)
        return key.declaration.isListed
      }
    }
    let tab = Key(code: .tab)
    let focusMove = declared.filter { $0.stage == .focusMove }
    let tabStop = focusMove.filter { $0.declaration.key.matches(tab) }
    let arrows = focusMove.filter { !$0.declaration.key.matches(tab) }
    var declared = declared
    if !tabStop.isEmpty {
      declared.removeAll {
        $0.stage != .focusMove && $0.stage != .companion
          && $0.declaration.key.matches(tab)
      }
    }
    let layer = declared.filter { $0.stage == .layer }
    let routedFirst = declared.filter {
      $0.stage != .declared && $0.stage != .program && $0.stage != .layer
    }.map(\.declaration.key)
    let drawn = declared.filter {
      $0.declaration.isDrawn && !$0.requiresFocus
        && !routedFirst.contains($0.declaration.key)
    }.map(\.declaration.key)
    let focused = declared.filter { $0.stage == .focused }
    var held: [[Self]] = []
    for key in declared where key.stage == .ancestor {
      if held.last?.first?.node == key.node {
        held[held.count - 1].append(key)
      } else {
        held.append([key])
      }
    }
    let others = declared.filter { $0.stage == .declared && !$0.requiresFocus }
    let program = declared.filter { $0.stage == .program }
    let companion = declared.filter { $0.stage == .companion }
    var seen: [KeyPattern] = []
    // The keys of closed menus' rows, until a binding with the same key gives the place.
    var rows: [Self] = []
    var listed: [Self] = []
    let routed =
      companion + focused + arrows + held.reversed().flatMap(\.self) + others + tabStop
      + program + layer
    for key in routed {
      guard !drawn.contains(key.declaration.key), !seen.contains(key.declaration.key)
      else {
        continue
      }
      let row = rows.firstIndex { $0.declaration.key == key.declaration.key }
      if let row {
        // Routing offers the key to the row first, so only its label is true of the key.
        if key.stage == .program {
          seen.append(key.declaration.key)
          listed.append(rows.remove(at: row))
        }
        continue
      }
      if key.declaration.isListedWithProgram {
        var entry = key
        entry.stage = .program
        rows.append(entry)
        continue
      }
      seen.append(key.declaration.key)
      if key.declaration.isListed {
        listed.append(key)
      }
    }
    let place = listed.firstIndex { $0.stage == .program || $0.stage == .layer }
    listed.insert(contentsOf: rows, at: place ?? listed.endIndex)
    listed.removeAll { !$0.declaration.isListed }
    if let start = listed.firstIndex(where: { $0.stage == .program }) {
      let end = listed[start...].firstIndex { $0.stage != .program } ?? listed.endIndex
      let keys = listed[start..<end]
      listed.replaceSubrange(
        start..<end,
        with: keys.filter(\.declaration.event.isScroll)
          + keys.filter { !$0.declaration.event.isScroll })
    }
    let second = KeyPattern(.character("_"), modifiers: .control)
    return listed.filter { key in
      key.declaration.key != second
        || !listed.contains {
          $0.declaration.key != second && $0.node == key.node
            && $0.declaration.label == key.declaration.label
        }
    }
  }
}

/// A view routing offers a key to, or the graph's own answer to it.
package struct KeyOffer: Equatable, Sendable {
  /// The view offered the key; `nil` for ``DispatchStage/focusMove``, which the graph
  /// answers itself.
  package var node: NodeIdentity?

  /// Where in routing the key is offered.
  package var stage: DispatchStage

  package init(node: NodeIdentity?, stage: DispatchStage) {
    self.node = node
    self.stage = stage
  }
}

package enum _DeclaredKeysKey: EnvironmentKey {
  package static var defaultValue: [DeclaredKey] { [] }
}

extension EnvironmentValues {
  /// The keys the visible views declare, and the buttons a scroll view alone has scrolled
  /// out of sight after them, as ``ViewGraph/keyDeclarations()`` lists them, for a
  /// ``DeclaredKeysReader``.
  ///
  /// The graph sets it for the content of a reader only, from the layout and focus it
  /// last settled; it reads `[]` anywhere else.
  package var declaredKeys: [DeclaredKey] {
    get { self[_DeclaredKeysKey.self] }
    set { self[_DeclaredKeysKey.self] = newValue }
  }
}

/// A view that lays panes out beside each other, can take one out of sight, and moves focus
/// with it.
///
/// Its panes are those of its children that are ``_PaneView``s, in order. When the pane
/// that holds the focused view collapses, the graph keeps that view for the pane, and gives
/// focus to the next pane in sight, else the one before: to the view kept for that pane
/// when the same update opened it, else to its first view, and never to a divider of a
/// stack. With neither pane to take it, no view has focus, and on a layer the layer's owner
/// does, until a view is given focus. When the pane opens again, the view it was kept for
/// takes focus if no view but such an owner has it and it still takes focus, once no layer
/// that takes the keys covers the pane.
package protocol _PaneStackView: View {}

/// One pane of a ``_PaneStackView``.
package protocol _PaneView: View {
  /// Whether the pane is out of sight.
  var isCollapsed: Bool { get }
}

/// A view that shows the last of its screens and covers the others, and moves focus with
/// them.
///
/// Its screens are the ``_ScreenView``s nearest below it, in document order. When another
/// screen takes the top one's place, the graph remembers which view had focus on a screen
/// it keeps, and gives focus to the view the new top screen remembers, else to that
/// screen's default.
package protocol _ScreenStackView: View {}

/// One screen of a ``_ScreenStackView``.
package protocol _ScreenView: View {
  /// Whether another screen covers this one, so that it is out of sight.
  var isCovered: Bool { get }
}

/// A view whose content is built from what it reads of the keys the visible views declare.
package protocol _DeclaredKeysReading: View {
  /// Whether the keys read are those the views of the reader's own content declare, and
  /// not the window's.
  var _readsContentKeys: Bool { get }

  /// What the view reads of `keys`: the graph builds its content again when this changes.
  func _reading(of keys: [DeclaredKey]) -> any Equatable
}

/// Builds its content from what it reads of the keys the visible views declare, and builds
/// it again when that changes.
///
/// Which keys are declared depends on what the layout places and on where focus is, which a
/// body cannot know while it is evaluated. The graph therefore settles the reader after
/// layout and after an update: when `reading` gives a value that differs from the one the
/// content was built from, it evaluates the reader's content again, and nothing else, and
/// lays out again, at most three passes in all. A reader that reads only part of a key, or
/// only the entries a key makes, is built again for no other change: the declared event of
/// a key, say, changes whenever a list moves, and a legend that does not show it costs
/// nothing. The content takes no part in the keys: a reader's own views are visible views
/// like any other, and may declare keys themselves.
///
/// A reader of its content's keys reads what the views below it declare, whatever keys the
/// window has: they stay while a layer above has every key. Its content must declare the
/// same keys whatever it reads, or it never settles.
package struct DeclaredKeysReader<Reading: Equatable, Content: View>: View,
  _DeclaredKeysReading, _StructuralView
{
  package typealias Body = Never

  package let _readsContentKeys: Bool

  private let reading: ([DeclaredKey]) -> Reading
  private let content: (Reading) -> Content

  /// A reader whose content is `content` applied to `reading` of the declared keys: the
  /// window's, or with `ofContent` those the views of the content declare.
  package init(
    ofContent: Bool = false,
    reading: @escaping ([DeclaredKey]) -> Reading,
    @ViewBuilder content: @escaping (Reading) -> Content
  ) {
    self._readsContentKeys = ofContent
    self.reading = reading
    self.content = content
  }

  package func _reading(of keys: [DeclaredKey]) -> any Equatable {
    reading(keys)
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    var inner = environment
    inner.declaredKeys = []
    visit(
      _ViewChild(
        slot: .index(0),
        view: content(reading(environment.declaredKeys)),
        environment: inner,
        environmentOverrides: environmentOverrides
      )
    )
  }
}

package enum _IsFocusedKey: EnvironmentKey {
  package static var defaultValue: Bool { false }
}

/// A view the graph tells whether it holds the focused view, as a field does to draw its
/// label for the control in it. What its body holds reads
/// ``EnvironmentValues/isFocusWithin``. A move of focus evaluates it again only when the
/// answer changes, so none while focus moves between two views it holds.
package protocol _FocusWithinView: View {}

/// A view with an edge of its own around what it holds, which can come and go while what it
/// holds stays the same: a card has a ring in one look and none in another.
package protocol _EdgeHost: View {
  /// Whether the view has its edge now. What a view without one holds belongs to the next
  /// host around it.
  var hasEdge: Bool { get }
}

extension _EdgeHost {
  package var hasEdge: Bool { true }
}

/// A view that draws a ring around what it holds, as a box does.
///
/// While a view it holds has focus and no other such view stands between the two, the graph
/// tints its ring: focus within. The tint is told to the ring at render, so a move of focus
/// evaluates and lays out nothing for it.
package protocol _FocusRingHost: _EdgeHost {
  /// Whether focus within may tint the ring: a ring drawn in a style of its own says
  /// something the tint would hide, so it keeps it.
  var takesFocusWithinTint: Bool { get }
}

/// A leaf that draws cells of the ring of the ``_FocusRingHost`` that holds it, and so is
/// told at render, by ``EnvironmentValues/drawsFocusWithinRing``, whether focus within
/// tints that ring.
package protocol _FocusRingPart: LeafView {}

package enum _FocusWithinBorderKey: EnvironmentKey {
  package static var defaultValue: Bool { true }
}

package enum _DrawsFocusWithinRingKey: EnvironmentKey {
  package static var defaultValue: Bool { false }
}

package enum _RingTitleBaseKey: _LayerLocalKey {
  package static var defaultValue: Style? { nil }
}

extension EnvironmentValues {
  /// Whether a ring here is tinted while it is the nearest one around the view with focus.
  ///
  /// The ring reads it, so what is set below a box says nothing about the box's own ring.
  /// A box that turns it off stays the nearest one: no ring around it is tinted instead.
  package var focusWithinBorder: Bool {
    get { self[_FocusWithinBorderKey.self] }
    set { self[_FocusWithinBorderKey.self] = newValue }
  }

  /// Whether focus within tints the ring this leaf draws cells of. The graph sets it at
  /// render for each ``_FocusRingPart`` under the tinted ``_FocusRingHost``.
  package var drawsFocusWithinRing: Bool {
    get { self[_DrawsFocusWithinRingKey.self] }
    set { self[_DrawsFocusWithinRingKey.self] = newValue }
  }

  /// The style of the ring of the view with focus: the `accent` role and bold.
  package var focusRingStyle: Style {
    var style = styleRoles[.accent]
    style.attributes.insert(.bold)
    return style
  }

  /// The style of a ring focus within tints: the `accent` role at the ring's own weight,
  /// and bold where only weight can carry it, without color or in ASCII.
  package var focusWithinRingStyle: Style {
    var style = styleRoles[.accent]
    if charset == .ascii || styleRoles.resolution(of: .accent).tier == .monochrome {
      style.attributes.insert(.bold)
    } else {
      style.attributes.remove(.bold)
    }
    return style
  }

  /// The style a ring's title inherits where it sets none of its own, or `nil` outside a
  /// title. Under the tinted ring, bold text still in this colour draws in the `focus` role.
  package var ringTitleBase: Style? {
    get { self[_RingTitleBaseKey.self] }
    set { self[_RingTitleBaseKey.self] = newValue }
  }
}

extension View {
  /// Lets focus within tint the ring of the nearest bordered view around the view with
  /// focus, or, with `false`, leaves the rings of this view and what it holds plain.
  package func focusWithinBorder(_ isOn: Bool = true) -> some View {
    environment(\.focusWithinBorder, isOn)
  }
}

/// A view brought into sight whole when focus lands on a view it holds, as a field is for
/// its control, so its label and what it says of the value are read with it. A view taller
/// than its scroll port shows its first row, unless the focused view, or the part of it
/// that ``DescribedView/revealRect`` names, would then be out of sight.
package protocol _RevealsWhole: View {}

/// A view that stays where it is when a press gives it the focus, though it shows only in
/// part: a block of many lines that is pressed on one of them, which would otherwise go to
/// its first and take the line from under the pointer.
package protocol _StaysUnderPress: View {
  /// Whether it stays for the press it was just offered.
  var staysUnderPress: Bool { get }
}

extension _StaysUnderPress {
  package var staysUnderPress: Bool {
    true
  }
}

package enum _IsFocusWithinKey: EnvironmentKey {
  package static var defaultValue: Bool { false }
}

extension EnvironmentValues {
  /// Whether the nearest ``_FocusWithinView`` that holds this place holds the focused
  /// view, somewhere below it, which draws its focus.
  ///
  /// Everything below reads it, so a view passes `false` on to content that does not draw
  /// it, which then stays as it is when the answer changes.
  package var isFocusWithin: Bool {
    get { self[_IsFocusWithinKey.self] }
    set { self[_IsFocusWithinKey.self] = newValue }
  }

  /// Whether the nearest focusable view that holds this place, the view itself included,
  /// has focus.
  ///
  /// The graph sets it for what a focusable view's body holds, so a kind reads it with an
  /// ``EnvironmentReader`` in its body to draw its focused form. A view that is not
  /// focusable passes on the value it was given, so content inside a focused pane reads
  /// `true`, and a focusable view nested in it reads its own focus. While another view
  /// captures input, the focused view reads `false`: it keeps focus, and reads `true` again
  /// when the capture ends.
  package var isFocused: Bool {
    get { self[_IsFocusedKey.self] }
    set { self[_IsFocusedKey.self] = newValue }
  }

  /// The name the program gave the Tab stops here, which the key legend says Tab leads to;
  /// `nil` when it gave none. What a focusable view holds starts without one, so the name
  /// is that view's and not its content's.
  package var tabStopName: String? {
    get { self[_TabStopNameKey.self] }
    set { self[_TabStopNameKey.self] = newValue }
  }
}

package enum _TabStopNameKey: _LayerLocalKey {
  package static var defaultValue: String? { nil }
}

package enum _HoveredPartKey: EnvironmentKey {
  package static var defaultValue: Int? { nil }
}

extension EnvironmentValues {
  /// The part of the nearest view that takes the pointer and holds this place, the view
  /// itself included, that the pointer rests on, as the view's
  /// ``DescribedView/hoverPart(at:)`` names it; `nil` when it rests on none.
  ///
  /// The graph sets it for what the body of a view that asks for
  /// ``PointerInterest/hover`` holds, so a kind reads it with an ``EnvironmentReader`` in
  /// its body to draw what is under the pointer. What another view that asks for presses
  /// holds reads `nil`, so a list inside a hovered card does not read the card's.
  package var hoveredPart: Int? {
    get { self[_HoveredPartKey.self] }
    set { self[_HoveredPartKey.self] = newValue }
  }
}
