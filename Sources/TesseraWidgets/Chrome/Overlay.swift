import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A card that floats over the page: in the middle of it, or docked against one edge as a
/// side sheet or a drawer. Under the title row comes the body, and a footer may hold
/// buttons.
///
/// It goes in a layer, so where you write it in the tree it occupies no cells. Present it
/// with a binding, which is `false` again once the user closes it:
///
/// ```swift
/// Overlay("New release", isPresented: $adding, size: .md) {
///   Field("Name") { Input(text: $name) }
/// } foot: {
///   Button("Create") { create() }
/// }
/// ```
///
/// An overlay about one thing takes `item:`, a binding to an optional ``Identifiable``
/// value, and is open while there is one. An overlay written without either is open for as
/// long as it is in the tree. One with no title, icon or meta whose slots hold no views is
/// not presented.
///
/// ## Focus and closing
///
/// An overlay is modal unless ``modal(_:)`` says otherwise: the page under it is dimmed and
/// takes no key or press until it closes. As it opens, focus moves to the view in it that
/// ``TesseraCore/View/prefersDefaultFocus(_:)`` marks, else to its first view that takes
/// focus, and as it closes focus returns to the view that had it. One that is not modal and
/// holds nothing that takes focus leaves focus where it is. Tab stays within a modal
/// overlay; from one that is not modal it moves on to the page.
///
/// The user closes an overlay by Escape or by the `esc` in its title row, and a modal one
/// also by pressing outside it, a press that reaches nothing else. Escape closes it while it
/// has the keys, and one that is not modal and holds nothing that takes focus also whenever
/// the page leaves Escape alone. A binding is then set back. An overlay with neither a
/// binding it can write nor ``onDismiss(_:)`` offers no way of closing itself.
///
/// With a binding, ``onDismiss(_:)`` runs once each time the overlay has closed, whether the
/// user closed it or the program set the binding. It does not run when the binding refuses
/// to be set back, nor when one item follows another. A program's own closing is seen only
/// while the overlay stays in the tree.
///
/// Where the views around the overlay are disabled, what it holds is disabled with them,
/// and it still opens, blocks the page where it is modal, and closes as it always does.
///
/// An overlay has no default button. A ``Button`` takes no focus: give it a
/// ``Button/keyboardShortcut(_:_:)`` to press it from the keyboard. Enter goes to the field
/// that has focus, and presses a button only if that is its key.
///
/// An overlay that can be closed and has a title, icon or meta always shows a way to do it:
/// if the `end` slot takes no columns, and nothing already claims Escape with an `esc` hint
/// on screen, the title row ends in an `esc` that closes the overlay when pressed. A button
/// that has scrolled out of view does not claim the key, and neither does a key binding.
///
/// ## Size and narrow windows
///
/// A card is 60 columns wide and a side sheet 50, and a drawer is as tall as its content,
/// unless an ``OverlaySize`` says otherwise. Nothing is wider or taller than the window: the
/// body scrolls when the card cannot be tall enough, under a title row and over a foot that
/// stay. In a window of 60 columns or fewer a side sheet takes the whole width.
///
/// A title row too narrow loses the meta, then cuts the title, and keeps the `end` slot. A
/// foot too narrow first drops the key hints of its buttons, then gives each button a row,
/// then wraps the labels.
///
/// A sheet or drawer that is not inset separates itself from the page with a line on its
/// inner edge. When no page is left there (a side sheet as wide as the window, or a drawer
/// without a title row that is as tall as the window), the line is omitted and the content
/// gets that column or row.
public struct Overlay<Content: View, End: View, Foot: View>: KindView,
  StatefulView, StyledView
{
  package static var role: String { "overlay" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("anchor", \.anchor),
      KindProp("side", \.side),
      KindProp("variant", \.variant),
      KindProp("size", \.size),
      KindProp("modal", \.isModal),
      KindProp("head", \.head),
      KindProp("icon", \.icon),
      KindProp("meta", \.meta),
    ]
  }

  /// Where the card goes in the layer.
  package var anchor: OverlayAnchor?

  /// The edge of the layer the overlay docks to.
  package var side: OverlaySide?

  /// How large the overlay is.
  package var size: OverlaySize?

  /// Whether the overlay blocks the view under it, which it dims.
  package var isModal = true

  /// The title.
  package var head: Spans?

  /// The icon before the title.
  package var icon: IconName?

  /// Quiet extra information following the title.
  package var meta: Spans?

  /// Whether the card is drawn where the view stands and not in a layer.
  private var isDrawnInPlace = false

  /// Whether the overlay is open, when the program presents it with a binding.
  private var presented: Binding<Bool>?

  /// What the overlay is about, when it is presented for an item.
  private var itemID: AnyHashable?

  private var dismissed: (() -> Void)?

  private var style = OverlayStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()
  /// Whether the views around leave what it holds usable.
  private var isEnabled = true

  package var viewState = OverlayState()

  /// The look the overlay is sent as, `nil` for the default one.
  package var variant: OverlayVariant? {
    switch style.look {
    case .automatic: nil
    case .edge: .edge
    case .inset: .inset
    }
  }

  private let content: Content

  private let end: End

  private let foot: Foot

  public var body: some View {
    if isDrawnInPlace {
      frame
    } else {
      EmptyView().layer(
        isOpen: isOpen,
        policy: policy,
        placement: placement,
        dimsPage: isModal && !isAtCaret,
        margin: margin,
        marginMinimumColumns: marginMinimumColumns,
        clearsSafeArea: clearsSafeArea,
        closes: isDismissable,
        answersWhileDisabled: true,
        leavesFocus: !isModal,
        closeEvent: { _ in _overlayClose },
        content: { layered })
    }
  }

  /// An overlay titled `head` after `icon`, then `meta` in muted text, docked to `side` if
  /// given, `size` wide (a drawer's height), holding `content` with `end` at the title row's
  /// right end and `foot` in a footer bar. With `isPresented` it is open while that is
  /// `true`.
  public init(
    _ head: (any SpansConvertible)? = nil, isPresented: Binding<Bool>? = nil,
    icon: IconName? = nil, meta: (any SpansConvertible)? = nil,
    side: OverlaySide? = nil, size: OverlaySize? = nil,
    @ViewBuilder content: () -> Content,
    @ViewBuilder end: () -> End,
    @ViewBuilder foot: () -> Foot
  ) {
    self.init(
      head: head?.spans, isPresented: isPresented, icon: icon, meta: meta?.spans,
      side: side, size: size, views: (content(), end(), foot()))
  }

  private init(
    head: Spans?, isPresented: Binding<Bool>?, icon: IconName?, meta: Spans?,
    side: OverlaySide?, size: OverlaySize?, views: (Content, End, Foot)
  ) {
    self.head = head
    self.presented = isPresented
    self.icon = icon
    self.meta = meta
    self.side = side
    self.size = size
    (content, end, foot) = views
  }

  /// This overlay blocking the view under it, which it dims and which takes no key and no
  /// press, unless `modal` is false, as for a sheet that stands beside the page.
  public func modal(_ modal: Bool = true) -> Self {
    setting(\.isModal, modal)
  }

  /// Calls `perform` once the overlay has closed: with a binding, each time, whether the
  /// user closed it or the program set the binding.
  ///
  /// An overlay with no binding calls it when the user asks to close it. It stops drawing at once and stays closed for as long as it is
  /// in the tree, so take it out of the tree here. One with neither does not close itself
  /// without this.
  public func onDismiss(_ perform: @escaping () -> Void) -> Self {
    var copy = self
    copy.dismissed = perform
    return copy
  }

  /// This overlay at `anchor` rather than in the middle of the page.
  @_spi(Looks) public func anchored(at anchor: OverlayAnchor?) -> Self {
    setting(\.anchor, anchor)
  }

  /// This overlay drawn where it stands in the page rather than in a layer, as a preview of
  /// the card: it takes its own room, and Escape, presses outside it and its `esc` do not
  /// close it.
  @_spi(Looks) public func inPlace(_ inPlace: Bool = true) -> Self {
    var copy = self
    copy.isDrawnInPlace = inPlace
    return copy
  }
}

// MARK: - Presentation

extension Overlay {
  /// Whether the user has a way to close the overlay: something then says it is closed.
  private var isDismissable: Bool {
    dismissed != nil || presented?.isConstant == false
  }

  private var isOpen: Bool {
    guard presented?.wrappedValue ?? !viewState.isClosed else {
      return false
    }
    return head != nil || icon != nil || meta != nil || !_holdsNoViews(content)
      || !_holdsNoViews(end) || !_holdsNoViews(foot)
  }

  /// The card as the layer holds it. One about another item is another card, whose views
  /// start anew.
  @ViewBuilder private var layered: some View {
    let card = frame.environment(\.rowsDrawAsFocused, isAtCaret)
    if let itemID {
      card.id(itemID)
    } else {
      card
    }
  }
}

/// Whether `view` is a list that holds no view, as an `if` that is false is.
private func _holdsNoViews(_ view: any View) -> Bool {
  if view is EmptyView {
    return true
  }
  if let list = view as? any _KeyedViewList {
    return list._isEmpty
  }
  guard view is any _ViewList else {
    return false
  }
  var holdsNone = true
  func visit<V: View>(_ list: V) {
    _visitLayoutChildren(list, in: .init(), environmentOverrides: []) { child in
      holdsNone = holdsNone && _holdsNoViews(child.view)
    }
  }
  visit(view)
  return holdsNone
}

// MARK: - Interaction

extension Overlay {
  package var stateDescription: [String: DescriptionValue] {
    ["closed": .bool(viewState.isClosed)]
  }

  package var owedEvent: DescribedEvent? {
    viewState.owesDismissal ? _overlayDismissed : nil
  }

  /// The program closes an overlay under a described surface too.
  package var owesWithoutInput: Bool { true }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.overlayStyle
    wording = environment.wording
    isEnabled = environment.isEnabled
  }

  /// Notes that a window the program presents with a binding has closed since the last
  /// frame, so it is told once the graph has settled.
  package func reconcile(_ state: inout OverlayState, isFocused: Bool) {
    guard presented != nil, !isDrawnInPlace else {
      return
    }
    let isShown = isOpen
    if state.isShown, !isShown {
      state.owesDismissal = true
    }
    state.isShown = isShown
  }

  package func receive(
    _ event: DescribedEvent, state: inout OverlayState
  ) -> EventDisposition {
    if event == _overlayDismissed, state.owesDismissal {
      state.owesDismissal = false
      dismissed?()
      return .handled
    }
    guard event == _overlayClose, isDismissable else {
      return .ignored
    }
    if let presented {
      // A second request before the next frame finds it set back.
      if presented.wrappedValue {
        presented.wrappedValue = false
        // Told here, since the program may take the overlay out of the tree as it closes.
        if !presented.wrappedValue {
          state.isShown = false
          dismissed?()
        }
      }
    } else if !state.isClosed {
      state.isClosed = true
      dismissed?()
    }
    return .handled
  }
}

/// What an ``Overlay`` keeps between frames.
package struct OverlayState: Equatable, Sendable {
  /// Whether a person closed the overlay.
  package var isClosed = false
  /// Whether the last frame had the window open, when a binding presents it.
  var isShown = false
  /// Whether the window has closed and the program is still to be told.
  var owesDismissal = false
}

/// Whether a view of an overlay takes Escape for its own action and says so, whatever has
/// focus: a button that shows `esc` in sight. A busy button, whose key no legend lists,
/// counts too; a key binding and a button scrolled out of sight do not.
private func _takesEscape(_ keys: [DeclaredKey]) -> Bool {
  keys.contains {
    !$0.requiresFocus && $0.declaration.key == KeyPattern(.escape)
      && ($0.declaration.isDrawn || !$0.declaration.isListed)
  }
}

/// The event a person's closing of an overlay reports.
private var _overlayClose: DescribedEvent {
  DescribedEvent(name: "action", value: .string("close"))
}

/// The event an overlay sends itself to tell the program that its binding has closed it.
private var _overlayDismissed: DescribedEvent {
  DescribedEvent(name: "dismissed")
}

/// The widest window a side sheet covers, and an inset one lies flush in.
private var _overlayNarrowColumns: Int { 60 }

/// The columns of the page a side sheet leaves in sight in a wider window, an inset one
/// besides its one cell of clearance.
private var _overlayPageColumns: Int { 4 }

// MARK: - Layer

extension Overlay {
  private var isAtCaret: Bool {
    guard side == nil, case .caret = anchor else {
      return false
    }
    return true
  }

  private var policy: LayerPolicy {
    if isAtCaret {
      return .companion
    }
    return isModal ? .exclusive : .shared
  }

  private var placement: LayerPlacement {
    switch side {
    case .bottom: return .screen(.bottom)
    case .leading: return .screen(.leading)
    case .trailing: return .screen(.trailing)
    case nil: break
    }
    switch anchor {
    case .bottom: return .screen(.bottom)
    case .caret(let name): return .atCaret(anchor: name, .below)
    case .center, nil: return .screen(.center)
    case .node(let name, let side):
      return .beside(anchor: name, side == .above ? .above : .below)
    case .top: return .screen(.top)
    }
  }

  /// Whether the overlay is an inset sheet or drawer, which stands one cell clear of the
  /// window's edges while the window has the room.
  private var standsClear: Bool {
    side != nil && variant == .inset
  }

  /// An inset overlay's one cell of clearance, and the columns of the page an inset side
  /// sheet leaves in sight. Both are margin, so the room a layer is given already counts
  /// them. A sheet at its edge is given the whole window, and leaves the page's columns
  /// out of the width it takes, so it knows when it covers the window.
  private var margin: EdgeInsets {
    let clear = standsClear ? 1 : 0
    let page = standsClear ? _overlayPageColumns : 0
    var top = clear
    var bottom = clear
    if side == nil {
      switch anchor {
      case .bottom: bottom = 1
      case .top: top = 1
      default: break
      }
    }
    return EdgeInsets(
      top: top, leading: clear + (side == .trailing ? page : 0),
      bottom: bottom, trailing: clear + (side == .leading ? page : 0))
  }

  /// The columns the window has at least for ``margin`` to apply: a narrower one has no
  /// room to stand clear in.
  private var marginMinimumColumns: Int {
    standsClear ? _overlayNarrowColumns + 1 : 0
  }

  /// Whether the overlay opens at the top or the bottom edge, where it stays off the insets
  /// of the page. One in the middle or as tall as the window covers them.
  private var clearsSafeArea: Bool {
    side == nil ? anchor == .bottom || anchor == .top : side == .bottom
  }

  private var sizing: _OverlaySizing {
    var sizing = _OverlaySizing(columns: nil, fraction: nil, rows: .content)
    switch side {
    case nil:
      switch size {
      case .sm: sizing.columns = 40
      case .lg: sizing.columns = 90
      case .full: sizing.rows = .all
      case .md: sizing.columns = 60
      case .fraction(let fraction): sizing.fraction = fraction
      case nil:
        switch anchor {
        case .caret, .node: sizing.columns = 40
        default: sizing.columns = 60
        }
      }
    case .leading, .trailing:
      sizing.rows = .all
      switch size {
      case .sm: sizing.columns = 40
      case .lg: sizing.columns = 70
      case .fraction(let fraction): sizing.fraction = fraction
      case .md, .full, nil: sizing.columns = 50
      }
    case .bottom:
      switch size {
      case .md, .full: sizing.rows = .fraction(0.5)
      case .lg: sizing.rows = .fraction(0.75)
      case .fraction(let fraction): sizing.rows = .fraction(fraction)
      case .sm, nil: break
      }
    }
    sizing.coversNarrow = (side == .leading || side == .trailing) && !isDrawnInPlace
    sizing.pageColumns = standsClear ? 0 : _overlayPageColumns
    sizing.isOverPage = !isDrawnInPlace
    if isDrawnInPlace, sizing.rows == .content {
      sizing.rows = .natural
    }
    return sizing
  }

  private var shape: _OverlayShape {
    if variant == .inset, side != nil {
      return .card(inset: 2)
    }
    switch side {
    case .bottom: return .drawer
    case .leading: return .leftSheet
    case .trailing: return .rightSheet
    case nil: return .card(inset: isAtCaret ? 1 : 2)
    }
  }

  private var frame: some View {
    let hasHead = head != nil || icon != nil || meta != nil
    return DeclaredKeysReader(ofContent: true, reading: _takesEscape) { isTaken in
      _OverlayFrame(
        shape: shape, sizing: sizing,
        head: _OverlayHead(
          icon: icon, title: head, meta: meta,
          end: _OverlayEnd(
            end: end.inertAsDisabled(!isEnabled),
            offersClose: hasHead && !isTaken && (isDismissable || isDrawnInPlace),
            closes: !isDrawnInPlace),
          isRinged: !shape.isSheet),
        content: content.inertAsDisabled(!isEnabled),
        foot: foot.inertAsDisabled(!isEnabled))
    }
  }
}

extension Overlay where End == EmptyView {
  /// An overlay with `content` and `foot` in a footer bar.
  public init(
    _ head: (any SpansConvertible)? = nil, isPresented: Binding<Bool>? = nil,
    icon: IconName? = nil, meta: (any SpansConvertible)? = nil,
    side: OverlaySide? = nil, size: OverlaySize? = nil,
    @ViewBuilder content: () -> Content,
    @ViewBuilder foot: () -> Foot
  ) {
    self.init(
      head, isPresented: isPresented, icon: icon, meta: meta, side: side, size: size,
      content: content, end: {}, foot: foot)
  }
}

extension Overlay where Foot == EmptyView {
  /// An overlay with `content` and `end` at the title row's right end.
  public init(
    _ head: (any SpansConvertible)? = nil, isPresented: Binding<Bool>? = nil,
    icon: IconName? = nil, meta: (any SpansConvertible)? = nil,
    side: OverlaySide? = nil, size: OverlaySize? = nil,
    @ViewBuilder content: () -> Content,
    @ViewBuilder end: () -> End
  ) {
    self.init(
      head: head?.spans, isPresented: isPresented, icon: icon, meta: meta?.spans,
      side: side, size: size, views: (content(), end(), EmptyView()))
  }
}

extension Overlay where End == EmptyView, Foot == EmptyView {
  /// An overlay with `content`.
  public init(
    _ head: (any SpansConvertible)? = nil, isPresented: Binding<Bool>? = nil,
    icon: IconName? = nil, meta: (any SpansConvertible)? = nil,
    side: OverlaySide? = nil, size: OverlaySize? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.init(
      head, isPresented: isPresented, icon: icon, meta: meta, side: side, size: size,
      content: content, end: {}, foot: {})
  }
}

extension Overlay {
  /// An overlay about the value of `item`, open while it has one and titled `title` of
  /// it, with `content` made from it. Closing it sets `item` to `nil`.
  public init<Item: Identifiable, Title: SpansConvertible, Body: View>(
    item: Binding<Item?>, title: (Item) -> Title, icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil, side: OverlaySide? = nil,
    size: OverlaySize? = nil,
    @ViewBuilder content: (Item) -> Body
  ) where Content == Body?, End == EmptyView, Foot == EmptyView {
    self.init(
      item.wrappedValue.map(title), item: item, icon: icon, meta: meta, side: side,
      size: size, content: content)
  }

  /// An overlay about the value of `item`, open while it has one, with `content` made
  /// from it. `head` is its title, which is the same for every item, if it has one.
  /// Closing it sets `item` to `nil`.
  public init<Item: Identifiable, Body: View>(
    _ head: (any SpansConvertible)? = nil, item: Binding<Item?>, icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil, side: OverlaySide? = nil,
    size: OverlaySize? = nil,
    @ViewBuilder content: (Item) -> Body
  ) where Content == Body?, End == EmptyView, Foot == EmptyView {
    let value = item.wrappedValue
    self.init(
      head: head?.spans, isPresented: _isPresented(item), icon: icon, meta: meta?.spans,
      side: side, size: size,
      views: (value.map(content), EmptyView(), EmptyView()))
    itemID = value.map { AnyHashable($0.id) }
  }
}

extension Overlay {
  /// An overlay about the value of `item`, open while it has one and titled `title` of
  /// it, with `content` and `foot` made from it. Closing it sets `item` to `nil`.
  public init<Item: Identifiable, Title: SpansConvertible, Body: View, FootBody: View>(
    item: Binding<Item?>, title: (Item) -> Title, icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil, side: OverlaySide? = nil,
    size: OverlaySize? = nil,
    @ViewBuilder content: (Item) -> Body,
    @ViewBuilder foot: (Item) -> FootBody
  ) where Content == Body?, End == EmptyView, Foot == FootBody? {
    self.init(
      item.wrappedValue.map(title), item: item, icon: icon, meta: meta, side: side,
      size: size, content: content, foot: foot)
  }

  /// An overlay about the value of `item`, open while it has one, with `content` and
  /// `foot` made from it. `head` is its title, which is the same for every item, if it
  /// has one. Closing it sets `item` to `nil`.
  public init<Item: Identifiable, Body: View, FootBody: View>(
    _ head: (any SpansConvertible)? = nil, item: Binding<Item?>, icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil, side: OverlaySide? = nil,
    size: OverlaySize? = nil,
    @ViewBuilder content: (Item) -> Body,
    @ViewBuilder foot: (Item) -> FootBody
  ) where Content == Body?, End == EmptyView, Foot == FootBody? {
    let value = item.wrappedValue
    self.init(
      head: head?.spans, isPresented: _isPresented(item), icon: icon, meta: meta?.spans,
      side: side, size: size,
      views: (value.map(content), EmptyView(), value.map(foot)))
    itemID = value.map { AnyHashable($0.id) }
  }
}

extension Overlay {
  /// An overlay about the value of `item`, open while it has one and titled `title` of
  /// it, with `content` and `end` made from it. Closing it sets `item` to `nil`.
  public init<Item: Identifiable, Title: SpansConvertible, Body: View, EndBody: View>(
    item: Binding<Item?>, title: (Item) -> Title, icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil, side: OverlaySide? = nil,
    size: OverlaySize? = nil,
    @ViewBuilder content: (Item) -> Body,
    @ViewBuilder end: (Item) -> EndBody
  ) where Content == Body?, End == EndBody?, Foot == EmptyView {
    self.init(
      item.wrappedValue.map(title), item: item, icon: icon, meta: meta, side: side,
      size: size, content: content, end: end)
  }

  /// An overlay about the value of `item`, open while it has one, with `content` and
  /// `end` made from it. `head` is its title, which is the same for every item, if it has
  /// one. Closing it sets `item` to `nil`.
  public init<Item: Identifiable, Body: View, EndBody: View>(
    _ head: (any SpansConvertible)? = nil, item: Binding<Item?>, icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil, side: OverlaySide? = nil,
    size: OverlaySize? = nil,
    @ViewBuilder content: (Item) -> Body,
    @ViewBuilder end: (Item) -> EndBody
  ) where Content == Body?, End == EndBody?, Foot == EmptyView {
    let value = item.wrappedValue
    self.init(
      head: head?.spans, isPresented: _isPresented(item), icon: icon, meta: meta?.spans,
      side: side, size: size,
      views: (value.map(content), value.map(end), EmptyView()))
    itemID = value.map { AnyHashable($0.id) }
  }
}

extension Overlay {
  /// An overlay about the value of `item`, open while it has one and titled `title` of
  /// it, with `content`, `end`, and `foot` made from it. Closing it sets `item` to `nil`.
  public init<
    Item: Identifiable, Title: SpansConvertible, Body: View, EndBody: View, FootBody: View
  >(
    item: Binding<Item?>, title: (Item) -> Title, icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil, side: OverlaySide? = nil,
    size: OverlaySize? = nil,
    @ViewBuilder content: (Item) -> Body,
    @ViewBuilder end: (Item) -> EndBody,
    @ViewBuilder foot: (Item) -> FootBody
  ) where Content == Body?, End == EndBody?, Foot == FootBody? {
    self.init(
      item.wrappedValue.map(title), item: item, icon: icon, meta: meta, side: side,
      size: size, content: content, end: end, foot: foot)
  }

  /// An overlay about the value of `item`, open while it has one, with `content`, `end`,
  /// and `foot` made from it. `head` is its title, which is the same for every item, if
  /// it has one. Closing it sets `item` to `nil`.
  public init<Item: Identifiable, Body: View, EndBody: View, FootBody: View>(
    _ head: (any SpansConvertible)? = nil, item: Binding<Item?>, icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil, side: OverlaySide? = nil,
    size: OverlaySize? = nil,
    @ViewBuilder content: (Item) -> Body,
    @ViewBuilder end: (Item) -> EndBody,
    @ViewBuilder foot: (Item) -> FootBody
  ) where Content == Body?, End == EndBody?, Foot == FootBody? {
    let value = item.wrappedValue
    self.init(
      head: head?.spans, isPresented: _isPresented(item), icon: icon, meta: meta?.spans,
      side: side, size: size,
      views: (value.map(content), value.map(end), value.map(foot)))
    itemID = value.map { AnyHashable($0.id) }
  }
}

/// Whether `item` has a value, which writing `false` takes from it.
func _isPresented<Item>(_ item: Binding<Item?>) -> Binding<Bool> {
  if item.isConstant {
    return .constant(item.wrappedValue != nil)
  }
  return Binding(
    get: { item.wrappedValue != nil },
    set: {
      if !$0 {
        item.wrappedValue = nil
      }
    })
}

// MARK: - Drawing

/// The edges an overlay draws.
private enum _OverlayShape: Equatable {
  /// No rule, as a sheet or drawer with no page on the side that faces it draws.
  case bare
  /// A ring on all four sides, its body and foot `inset` columns in.
  case card(inset: Int)
  /// A rule along the top, as a drawer on the bottom edge draws.
  case drawer
  /// A rule down the right side, as a sheet on the left edge draws.
  case leftSheet
  /// A rule down the left side, as a sheet on the right edge draws.
  case rightSheet

  /// Whether the head is a row of its own over a rule rather than set into the top edge.
  var isSheet: Bool {
    self == .leftSheet || self == .rightSheet
  }

  /// The columns before the body and after it.
  var bodyInsets: (leading: Int, trailing: Int) {
    switch self {
    case .card(let inset): (inset, inset)
    case .drawer, .bare: (1, 1)
    case .leftSheet: (1, 2)
    case .rightSheet: (2, 1)
    }
  }

  /// The columns before the head and after it.
  var headInsets: (leading: Int, trailing: Int) {
    switch self {
    case .card, .drawer: (3, 3)
    case .bare: (1, 1)
    case .leftSheet: (1, 2)
    case .rightSheet: (2, 1)
    }
  }
}

/// How large an overlay is.
private struct _OverlaySizing: Equatable {
  enum Rows: Equatable {
    case all
    case content
    case fraction(Double)
    /// The content's rows however few are offered, as a card drawn in the page takes.
    case natural
  }

  /// The columns asked for; with neither these nor a fraction, every one offered.
  var columns: Int?
  /// The part of the columns offered that is asked for.
  var fraction: Double?
  var rows: Rows
  /// Whether the whole width is taken in a window too narrow to leave the page a part.
  var coversNarrow = false
  /// The columns of the page left out of a wider window's width, where the room offered
  /// does not leave them out already.
  var pageColumns = 0
  /// Whether the card is in a layer, over the page, rather than drawn in it.
  var isOverPage = true

  /// The part `fraction` is of `whole`, at least a cell: a window with none would take the
  /// keys and show nothing. A share that is no number counts as none.
  private static func part(_ fraction: Double, of whole: Int) -> Int {
    let share = fraction.isNaN ? 0 : min(max(fraction, 0), 1)
    return max(Int((Double(whole) * share).rounded()), min(1, whole))
  }

  func width(offered: Int) -> Int {
    if coversNarrow, offered <= _overlayNarrowColumns {
      return offered
    }
    // A share is of the whole window, and the columns left to the page only cap it.
    let asked =
      fraction.map { Self.part($0, of: offered) } ?? min(columns ?? offered, offered)
    return coversNarrow ? min(asked, offered - pageColumns) : asked
  }

  func height(offered: Int, content: Int) -> Int {
    switch rows {
    case .all: offered
    case .content: min(content, offered)
    case .fraction(let fraction): Self.part(fraction, of: offered)
    case .natural: content
    }
  }
}

/// The title row of an overlay, as ``Card`` sets its own into its top edge.
private struct _OverlayHead<End: View>: View {
  let icon: IconName?
  let title: Spans?
  let meta: Spans?
  let end: End
  /// Whether the head is set into a top edge, whose line it draws between its runs.
  let isRinged: Bool

  var body: some View {
    EnvironmentReader { environment in
      _CardHead(
        prefix: prefix(in: environment.charset),
        title: title(in: environment.styleRoles),
        meta: (meta?.runs ?? []).drawnAsText(
          in: environment.charset, wording: environment.wording
        ).map { span in
          var span = span
          span.look = span.look ?? .role(.secondary)
          return span
        },
        end: end,
        chip: _CardChip(),
        filler: isRinged ? .rounded : nil,
        ring: nil,
        ringBase: environment.defaultStyle,
        minGap: isRinged ? 3 : 2,
        keepsEnd: true
      )
    }
  }

  private func prefix(in charset: Charset) -> [TextSpan] {
    guard let icon else {
      return []
    }
    let glyph = icon.glyph(in: charset)
    return glyph.isNone
      ? [] : [TextSpan(glyph.beforeLabel, look: .role(icon.defaultRole))]
  }

  private func title(in roles: StyleRoles) -> some View {
    DrawnText(title?.runs ?? []).lineLimit(1).truncationMode(.tail).bold()
      .style(roles[.primary])
  }
}

/// The head's right end: the `end` slot, or where that draws nothing the close, if one is
/// offered.
private struct _OverlayEnd<End: View>: View {
  let end: End
  let offersClose: Bool
  let closes: Bool

  var body: some View {
    _OverlayEndLayout {
      end
      if offersClose {
        _OverlayClose(closes: closes).layoutValue(key: _IsOverlayClose.self, value: true)
      }
    }
  }
}

private enum _IsOverlayClose: LayoutValueKey {
  static let defaultValue = false
}

/// Stacks the views of the `end` slot, and where they take no columns places the close
/// instead. The described tree passes through it, so the slot holds what is placed.
private struct _OverlayEndLayout: Equatable, Layout, _DescriptionWalkLayout {
  var walkTreatment: _DescriptionWalkTreatment { .passThrough }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    var columns = 0
    var rows = 0
    var close: Subviews.Element?
    for subview in subviews {
      guard !subview[_IsOverlayClose.self] else {
        close = subview
        continue
      }
      let next = subview.sizeThatFits(proposal)
      columns = max(columns, next.columns)
      rows += next.rows
    }
    guard columns == 0, let close else {
      return TerminalSize(columns: columns, rows: rows)
    }
    return close.sizeThatFits(proposal)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    var row = bounds.origin.row
    var columns = 0
    for subview in subviews where !subview[_IsOverlayClose.self] {
      let wanted = ProposedSize(width: bounds.size.columns, height: nil)
      let size = subview.sizeThatFits(wanted)
      subview.place(
        at: TerminalPosition(column: bounds.origin.column, row: row), proposal: wanted)
      columns = max(columns, size.columns)
      row += size.rows
    }
    // Left unplaced, the close takes no cell and is no part of the tree.
    guard columns == 0 else {
      return
    }
    for subview in subviews where subview[_IsOverlayClose.self] {
      subview.place(
        at: bounds.origin,
        proposal: ProposedSize(width: bounds.size.columns, height: bounds.size.rows))
    }
  }
}

/// The way out at the right end of a layer's head, as an overlay and a picker draw it.
enum HeadClose {
  /// Under the pointer it lights as a quiet button does.
  static func style(_ roles: StyleRoles, isHovered: Bool) -> Style {
    let look = roles[.secondary]
    return isHovered ? look.merging(Style(underlineStyle: .single)) : look
  }
}

/// `esc` at the head's right end, a button named Close. A press on it sends the event the
/// layer declares for Escape, and its `click` closes the layer the same way; it takes no
/// focus.
private struct _OverlayClose: StyledView, Equatable {
  private static let click = DescribedEvent(name: "click")
  private static let press = DescribedEvent(name: "press")
  private static let consume = DescribedEvent(name: "consume")

  /// Whether a click closes anything: a card drawn in the page takes it and stays.
  let closes: Bool
  /// The words of the environment the view sits in.
  var wording = Wording()

  var viewDescription: ViewDescription {
    ViewDescription(role: "button", label: wording.overlay.close)
  }

  var pointerInterest: PointerInterest {
    [.hover, .presses]
  }

  var body: some View {
    EnvironmentReader { environment in
      TextRows(wording.keys.escape).style(
        HeadClose.style(
          environment.styleRoles, isHovered: environment.hoveredPart != nil))
    }
  }

  mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
  }

  func hoverPart(at pointer: PointerEvent) -> Int? {
    0
  }

  func takesNearPresses(in environment: EnvironmentValues) -> Bool {
    environment.buttonPressArea == .adjacentRows
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    switch pointer.kind {
    case .press(.left):
      return Self.press
    case .release(.left), .release(nil):
      let acts = pointer.pressEvent == Self.press && pointer.isOnPressedView
      // The event the layer declares for Escape, so the press has a key.
      return acts ? (closes ? _overlayClose : Self.consume) : nil
    default:
      return nil
    }
  }

  func receive(
    _ event: DescribedEvent, asking host: inout HostRequests
  ) -> EventDisposition {
    guard [Self.click, Self.press, Self.consume, _overlayClose].contains(event) else {
      return .ignored
    }
    if event == Self.click || event == _overlayClose, closes {
      host.closeLayer()
    }
    return .handled
  }
}

/// An overlay's edges, head, scrolling body and foot.
private struct _OverlayFrame<End: View, Content: View, Foot: View>: View, _ScrollEdgeHost
{
  let shape: _OverlayShape
  let sizing: _OverlaySizing
  let head: _OverlayHead<End>
  let content: Content
  let foot: Foot

  var edgeRide: (() -> _ScrollEdgeRide?)?

  var body: some View {
    let layout = _OverlayLayout(shape: shape, sizing: sizing)
    // Each edge and rule comes in both its looks; the layout places the one that shows.
    layout {
      _OverlayEdges(shape: shape, edge: edgeRide)
      _OverlayEdges(shape: .bare, edge: edgeRide)
      _OverlayBlank()
      _Clamped { head }
      _OverlayRule(shape: shape)
      _OverlayRule(shape: .bare)
      ScrollViewport {
        VStack { Slot(content) }
          .environment(\.askedScrollIndicatorPlacement, nil)
      }
      .scrollIndicatorPlacement(.border)
      _OverlayRule(shape: shape)
      _OverlayRule(shape: .bare)
      _Clamped {
        // A foot too wide for the card drops its keys, then stacks its buttons, then breaks
        // their labels.
        ViewThatFits(in: .horizontal) {
          footRow
          footRow.environment(\.hidesButtonKeys, true)
          footRow.environment(\.hidesButtonKeys, true).environment(\.stacksRows, true)
            .environment(\.wrapsButtonLabels, true)
        }
      }
    }
    .environment(\._stackAxis, nil)
  }

  private var footRow: some View {
    HStack(spacing: .sm) { Slot("foot", foot) }
  }

  func edgeInset(columns: Int, surfaceColumns: Int) -> Int {
    let covers = sizing.coversNarrow && columns >= surfaceColumns && shape.isSheet
    return (covers ? _OverlayShape.bare : shape).bodyInsets.trailing
  }
}

private struct _OverlayLayout: Equatable, Layout {
  /// The overlay's parts in the order its body writes them. Each edge and rule is
  /// followed by the same one with no rule on the side that faces the page.
  private enum Part {
    static let edges = 0
    static let blank = 2
    static let head = 3
    static let headRule = 4
    static let body = 6
    static let footRule = 7
    static let foot = 9
    static let count = 10
  }

  /// Which rows of an overlay each part takes.
  private struct Plan {
    var headed: Bool
    var headRule: Int
    var bodyTop: Int
    var bodyRows: Int
    var footRule: Int
    var footTop: Int
    var footRows: Int
    /// The rows of the foot above `footTop`, which are not drawn.
    var footCut: Int
  }

  let shape: _OverlayShape
  let sizing: _OverlaySizing

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard subviews.count == Part.count else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let columns = sizing.width(offered: proposal.width ?? sizing.columns ?? 0)
    // The body and foot are measured at the width they are placed at. Only a sheet's edges
    // change that width, and its columns alone say whether it covers, so no rows are needed.
    let drawn = drawnShape(
      TerminalSize(columns: columns, rows: 0), of: proposal, subviews)
    let footRows = footSize(columns: columns, drawn, subviews).rows
    let body = subviews[Part.body].sizeThatFits(
      ProposedSize(width: bodyColumns(columns, drawn), height: nil))
    let headRows = isHeaded(subviews) ? 1 : 0
    // A drawer keeps the row of its rule here even where it comes to cover the window and
    // draws none, so that its height does not turn on whether it has covered.
    let edges: Int
    switch shape {
    case .card: edges = 2
    case .drawer: edges = 1
    case .leftSheet, .rightSheet, .bare: edges = 2 * headRows
    }
    let natural = edges + body.rows + (footRows > 0 ? footRows + 1 : 0)
    return TerminalSize(
      columns: columns,
      rows: proposal.height.map { sizing.height(offered: $0, content: natural) }
        ?? natural)
  }

  /// The edges drawn when the overlay takes `size` of the room `proposal` offers: none on
  /// the side that faces the page where the overlay leaves the page nothing there. A head
  /// set into a drawer's rule keeps the rule.
  private func drawnShape(
    _ size: TerminalSize, of proposal: ProposedSize, _ subviews: Subviews
  ) -> _OverlayShape {
    guard sizing.isOverPage else {
      return shape
    }
    let covers: Bool
    switch shape {
    case .leftSheet, .rightSheet:
      covers = proposal.width.map { size.columns >= $0 } ?? false
    case .drawer:
      covers = !isHeaded(subviews) && proposal.height.map { size.rows >= $0 } ?? false
    case .card, .bare:
      covers = false
    }
    return covers ? .bare : shape
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard subviews.count == Part.count else {
      return
    }
    let columns = bounds.size.columns
    let rows = bounds.size.rows
    let origin = bounds.origin
    func put(_ index: Int, column: Int, row: Int, columns width: Int, rows height: Int) {
      let at = TerminalPosition(column: origin.column + column, row: origin.row + row)
      let size = Rect(
        column: at.column, row: at.row, columns: max(width, 0), rows: max(height, 0))
      subviews[index].place(
        at: at, proposal: ProposedSize(width: size.size.columns, height: size.size.rows),
        clip: size)
    }
    let drawn = drawnShape(bounds.size, of: proposal, subviews)
    // The second of an edge or rule's two looks is the bare one; the other is left
    // unplaced, so it draws nothing.
    let look = drawn == shape ? 0 : 1
    let plan = plan(columns: columns, rows: rows, drawn, subviews)
    put(Part.edges + look, column: 0, row: 0, columns: columns, rows: rows)
    let inHead = drawn.headInsets
    // A head with an `end` takes its whole run; one without takes only what it says, so
    // the edge's line goes on past it.
    let headColumns = min(
      subviews[Part.head].sizeThatFits(
        ProposedSize(width: columns - inHead.leading - inHead.trailing, height: 1)
      ).columns, columns - inHead.leading - inHead.trailing)
    // In a top edge the head is set off from the edge's line by one blank cell each side.
    let blank = plan.headed && !shape.isSheet ? headColumns + 2 : 0
    put(
      Part.blank, column: inHead.leading - 1, row: 0, columns: blank,
      rows: blank > 0 ? 1 : 0)
    put(
      Part.head, column: inHead.leading, row: 0, columns: plan.headed ? headColumns : 0,
      rows: plan.headed ? 1 : 0)
    put(
      Part.headRule + look, column: 0, row: 1, columns: columns * plan.headRule,
      rows: plan.headRule)
    let inBody = drawn.bodyInsets
    put(
      Part.body, column: inBody.leading, row: plan.bodyTop,
      columns: bodyColumns(columns, drawn), rows: plan.bodyRows)
    put(
      Part.footRule + look, column: 0, row: plan.footTop - 1,
      columns: columns * plan.footRule, rows: plan.footRule)
    let footRun = bodyColumns(columns, drawn)
    let footWidth = min(footSize(columns: columns, drawn, subviews).columns, footRun)
    let footColumn = origin.column + inBody.leading + footRun - footWidth
    let footRow = origin.row + plan.footTop
    subviews[Part.foot].place(
      at: TerminalPosition(column: footColumn, row: footRow - plan.footCut),
      proposal: ProposedSize(width: footWidth, height: plan.footRows + plan.footCut),
      clip: Rect(
        column: footColumn, row: footRow, columns: footWidth, rows: plan.footRows))
  }

  private func plan(
    columns: Int, rows: Int, _ drawn: _OverlayShape, _ subviews: Subviews
  ) -> Plan {
    var footRows = footSize(columns: columns, drawn, subviews).rows
    let ideal = subviews[Part.body].sizeThatFits(
      ProposedSize(width: bodyColumns(columns, drawn), height: nil)
    ).rows
    var headed = isHeaded(subviews)
    var headRule = shape.isSheet && headed ? 1 : 0
    var footRule = footRows > 0 ? 1 : 0
    let bottom: Int
    if case .card = shape { bottom = 1 } else { bottom = 0 }
    var top: Int { shape.isSheet || drawn == .bare ? (headed ? 1 : 0) : 1 }
    var room: Int { rows - top - headRule - footRule - footRows - bottom }
    // Short of rows, the rules go first and then a sheet's head row, so that the foot and
    // one row of the body always show.
    let needed = min(ideal, 1)
    if room < needed { footRule = 0 }
    if room < needed { headRule = 0 }
    if room < needed, shape.isSheet { headed = false }
    // A foot taller than what is left loses its first rows, so that its last button and
    // one row of the body still show.
    let cut = max(footRows - max(rows - top - needed - bottom, 1), 0)
    footRows -= cut
    // A foot on the head's row takes it.
    if footRows > 0, rows - bottom - footRows <= 0 { headed = false }
    let bodyTop = top + headRule
    let footTop = max(rows - bottom - footRows, 0)
    return Plan(
      headed: headed, headRule: headRule, bodyTop: bodyTop,
      bodyRows: max(footTop - footRule - bodyTop, 0), footRule: footRule,
      footTop: footTop, footRows: footRows, footCut: cut)
  }

  private func isHeaded(_ subviews: Subviews) -> Bool {
    subviews[Part.head].sizeThatFits(ProposedSize(width: nil, height: 1)).columns > 0
  }

  private func bodyColumns(_ columns: Int, _ shape: _OverlayShape) -> Int {
    max(columns - shape.bodyInsets.leading - shape.bodyInsets.trailing, 0)
  }

  private func footSize(
    columns: Int, _ shape: _OverlayShape, _ subviews: Subviews
  ) -> TerminalSize {
    let size = subviews[Part.foot].sizeThatFits(
      ProposedSize(width: bodyColumns(columns, shape), height: nil))
    return size.columns > 0 ? size : TerminalSize(columns: 0, rows: 0)
  }
}

/// Clears every cell of an overlay, so that it hides the page, and draws its edges.
private struct _OverlayEdges: Equatable, LeafView {
  typealias Body = Never

  let shape: _OverlayShape
  /// Reads the scroll view riding the right edge, as the last layout placed it.
  let edge: (() -> _ScrollEdgeRide?)?

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.shape == rhs.shape
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    let rows = region.bounds.size.rows
    guard columns > 0, rows > 0 else {
      return
    }
    let empty = String(repeating: " ", count: columns)
    for row in 0..<rows {
      region.write(
        empty, at: TerminalPosition(column: 0, row: row), style: environment.defaultStyle)
    }
    let glyphs = BorderStyle.rounded.glyphs(in: environment.charset)
    let paint = environment.defaultStyle.merging(environment.styleRoles[.border])
    func write(_ text: String, column: Int, row: Int) {
      region.write(text, at: TerminalPosition(column: column, row: row), style: paint)
    }
    func down(_ column: Int, _ lines: Range<Int>) {
      for row in lines {
        write(String(glyphs.vertical), column: column, row: row)
      }
    }
    let across = String(repeating: glyphs.horizontal, count: max(columns - 2, 0))
    switch shape {
    case .card:
      write("\(glyphs.topLeading)\(across)\(glyphs.topTrailing)", column: 0, row: 0)
      write(
        "\(glyphs.bottomLeading)\(across)\(glyphs.bottomTrailing)", column: 0,
        row: rows - 1)
      down(0, 1..<max(rows - 1, 1))
      down(columns - 1, 1..<max(rows - 1, 1))
    case .drawer:
      write(String(repeating: glyphs.horizontal, count: columns), column: 0, row: 0)
    case .leftSheet:
      down(columns - 1, 0..<rows)
    case .rightSheet:
      down(0, 0..<rows)
    case .bare:
      break
    }
    guard let ride = edge?() else {
      return
    }
    let ringed = if case .card = shape { true } else { false }
    let track = ride.rows.clamped(to: ringed ? 1..<max(rows - 1, 1) : 0..<rows)
    guard !track.isEmpty else {
      return
    }
    // A sheet or drawer with no rule on its right side draws the thumb's track there.
    if shape == .rightSheet || shape == .drawer || shape == .bare {
      down(columns - 1, track)
    }
    ride.rider.drawEdge(
      in: &region, column: columns - 1, track: track, environment: environment,
      riderEnvironment: ride.environment)
  }
}

/// The blank cells that set a head off from the line of the edge it is set into.
private struct _OverlayBlank: Equatable, LeafView {
  typealias Body = Never

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    region.write(
      String(repeating: " ", count: max(region.bounds.size.columns, 0)),
      at: TerminalPosition(column: 0, row: 0), style: environment.defaultStyle)
  }
}

/// A rule across an overlay, under a sheet's head or over a foot.
private struct _OverlayRule: Equatable, LeafView {
  typealias Body = Never

  let shape: _OverlayShape

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    guard columns > 0, region.bounds.size.rows > 0 else {
      return
    }
    let horizontal = BorderStyle.rounded.glyphs(in: environment.charset).horizontal
    var cells = Array(repeating: horizontal, count: columns)
    let isASCII = environment.charset == .ascii
    switch shape {
    case .card:
      cells[0] = isASCII ? "+" : "├"
      cells[columns - 1] = isASCII ? "+" : "┤"
    case .drawer, .bare:
      break
    case .leftSheet:
      cells[columns - 1] = isASCII ? "+" : "┤"
    case .rightSheet:
      cells[0] = isASCII ? "+" : "├"
    }
    region.write(
      String(cells), at: TerminalPosition(column: 0, row: 0),
      style: environment.defaultStyle.merging(environment.styleRoles[.border]))
  }
}
