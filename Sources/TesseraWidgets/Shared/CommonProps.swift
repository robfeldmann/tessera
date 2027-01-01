import TesseraCore
import TesseraLayout
import TesseraTerminalCore

/// The props every kind takes, as the modifiers above a view set them: a style role, a
/// tone, a mark, a tooltip, an accessible name, a link, whether the view is hidden, and
/// how the view shares the space of its row or column.
///
/// A kind's body reads them from ``TesseraCore/EnvironmentValues/commonProps``. They
/// describe on the node the walk makes of the view, beside its description's props, each
/// under its modifier's name or, for `frame`, its parameter's. Of two modifiers that set
/// one prop, the one nearer the view wins, as an environment value does; `nil` sets the
/// prop back to none. They reach the view's own node alone, never its slots' content.
package struct CommonProps: Hashable, NodeProps {
  /// Each prop: its name and how to read it.
  package static var props: [KindProp<Self>] {
    [
      KindProp("role", \.role),
      KindProp("tone", \.tone),
      KindProp("mark", \.mark),
      KindProp("help", \.help),
      KindProp("accessibilityLabel", \.accessibilityLabel),
      KindProp("link", \.link),
      KindProp("hidden", \.hidden),
      KindProp("grow", \.grow),
      KindProp("shrink", \.shrink),
      KindProp("basis", \.basis),
      KindProp("minWidth", \.minWidth),
      KindProp("minHeight", \.minHeight),
      KindProp("maxWidth", \.maxWidth),
      KindProp("maxHeight", \.maxHeight),
    ]
  }

  /// A name of the program's own for the view, for its style sheet.
  package var role: String?
  /// The color of the view's chrome.
  package var tone: Tone?
  /// A mark drawn over the view for a drag in progress.
  package var mark: Mark?
  /// The view's tooltip.
  package var help: String?
  /// The view's accessible name, for a view that shows no text.
  package var accessibilityLabel: String?
  /// What the view links to.
  package var link: String?
  /// Whether the view is kept out of the layout and draws nothing, though it stays
  /// mounted.
  package var hidden: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// The shares of free space the view takes along its row or column.
  package var grow: Double?
  /// The shares of missing space the view gives up along its row or column.
  package var shrink: Double?
  /// The view's size along its row or column before it grows or shrinks: its own size,
  /// kept without shrinking for `content`, or a fraction of the row's or column's length.
  package var basis: Basis?
  /// The view's least width.
  package var minWidth: Extent?
  /// The view's least height.
  package var minHeight: Extent?
  /// The view's greatest width.
  package var maxWidth: Extent?
  /// The view's greatest height.
  package var maxHeight: Extent?

  package var describedProps: [String: DescriptionValue] {
    var described: [String: DescriptionValue] = [:]
    for prop in Self.props {
      if let value = prop.value(self) {
        described[prop.name] = value
      }
    }
    return described
  }
}

extension EnvironmentValues {
  /// The props every kind takes, as the modifiers above the view set them for its node.
  package var commonProps: CommonProps {
    nodeProps as? CommonProps ?? CommonProps()
  }
}

/// The props a run of modifiers set for the view they hold, read from the run itself, the
/// nearest one winning, where the environment carries them only to the views below it.
private struct _ChainedProps {
  /// The props the run sets.
  var props = CommonProps()
  /// The props a modifier of the run set, each to its value or back to none.
  private var setKeyPaths: Set<AnyKeyPath> = []

  /// Sets the prop at `keyPath` to `value`, unless a nearer modifier set it.
  mutating func set<Value>(
    _ keyPath: WritableKeyPath<CommonProps, Value?>, to value: Value?
  ) {
    guard setKeyPaths.insert(keyPath).inserted else {
      return
    }
    props[keyPath: keyPath] = value
  }
}

/// A modifier that sets props of ``CommonProps`` for the view it holds.
///
/// A modifier the layout applies to each element of a view list it holds acts, for each
/// element, as a copy fitted to it, whose run of modifiers continues into the element.
private protocol _CommonPropsLink: _HideableView, _SubviewFittedModifier {
  /// The view this modifier holds.
  var linkedView: any View { get }
  /// The element of the view list this modifier holds that this copy of it applies to,
  /// `nil` when it applies to the view it holds.
  var element: (any View)? { get set }
  /// The bounds this modifier sets when it is a `frame`, none otherwise.
  var ownFrameBounds: CommonProps { get }
  /// Sets the props this modifier sets in `chained`, the props of the run below it.
  func chain(onto chained: inout _ChainedProps)
}

extension _CommonPropsLink {
  package var _isHidden: Bool {
    modifierProps.hidden == true
  }

  /// The props the run of modifiers below this one sets, into ``element`` when it is set.
  fileprivate var heldProps: _ChainedProps {
    linkedView.chainedProps(over: element)
  }

  /// Whether the view the run of modifiers below this one holds, ``element`` when it is
  /// set, is a kind a ``FallbackBox`` draws.
  fileprivate var holdsFallbackBox: Bool {
    linkedView.isDrawnByFallbackBox(over: element)
  }

  func _fitted(to subview: any View) -> any View {
    var fitted = self
    fitted.element = subview
    return fitted
  }
}

extension View {
  /// The props the run of modifiers that is this view sets for the view it holds, none
  /// when it is not one: what a parent reads of a child's own modifiers, where the child's
  /// environment is not built yet.
  package var modifierProps: CommonProps {
    chainedProps.props
  }

  /// The kind the run of modifiers that is this view holds, or this view itself when it is
  /// a kind, `nil` when neither is one.
  package var heldKind: (any KindView)? {
    heldKind(over: nil)
  }

  /// The props the run of modifiers that is this view sets, none when it is not one.
  fileprivate var chainedProps: _ChainedProps {
    chainedProps(over: nil)
  }

  /// The bounds the run of frames in the run of modifiers that is this view lays out, each
  /// the one the frame nearest the view sets.
  fileprivate var frameBounds: CommonProps {
    frameBounds(over: nil)
  }

  /// Whether the view the run of modifiers that is this view holds is a kind a
  /// ``FallbackBox`` draws.
  fileprivate var isDrawnByFallbackBox: Bool {
    isDrawnByFallbackBox(over: nil)
  }

  /// The props the run of modifiers that is this view sets, where a view list ends the run
  /// unless `element`, the element of it the run applies to, continues it.
  fileprivate func chainedProps(over element: (any View)?) -> _ChainedProps {
    guard let link = self as? any _CommonPropsLink else {
      if let help = (self as? Button)?.ownHelp {
        var chained = _ChainedProps()
        chained.set(\.help, to: help)
        return chained
      }
      return self is any _ViewList
        ? element?.chainedProps ?? _ChainedProps() : _ChainedProps()
    }
    var chained = link.linkedView.chainedProps(over: element ?? link.element)
    link.chain(onto: &chained)
    return chained
  }

  fileprivate func frameBounds(over element: (any View)?) -> CommonProps {
    guard let link = self as? any _CommonPropsLink else {
      return self is any _ViewList ? element?.frameBounds ?? CommonProps() : CommonProps()
    }
    var bounds = link.linkedView.frameBounds(over: element ?? link.element)
    let own = link.ownFrameBounds
    for keyPath in CommonProps.boundKeyPaths where bounds[keyPath: keyPath] == nil {
      bounds[keyPath: keyPath] = own[keyPath: keyPath]
    }
    return bounds
  }

  fileprivate func heldKind(over element: (any View)?) -> (any KindView)? {
    if let link = self as? any _CommonPropsLink {
      return link.linkedView.heldKind(over: element ?? link.element)
    }
    if let kind = self as? any KindView {
      return kind
    }
    return self is any _ViewList ? element?.heldKind : nil
  }

  fileprivate func isDrawnByFallbackBox(over element: (any View)?) -> Bool {
    if let link = self as? any _CommonPropsLink {
      return link.linkedView.isDrawnByFallbackBox(over: element ?? link.element)
    }
    if let kind = self as? any KindView {
      return type(of: kind).cells == .fallback
    }
    return self is any _ViewList && element?.isDrawnByFallbackBox == true
  }
}

extension CommonProps {
  /// The props a `frame` sets.
  fileprivate static var boundKeyPaths: [WritableKeyPath<CommonProps, Extent?>] {
    [\.minWidth, \.minHeight, \.maxWidth, \.maxHeight]
  }
}

/// Sets one prop of ``CommonProps`` for the view it holds: to `value`, or, when `value` is
/// `nil`, back to none unless the modifier leaves an unset prop as it was.
///
/// It also gives the row or the column the view is in the view's `grow`, `shrink` and
/// `basis`, as the run of modifiers directly around the view sets them.
private struct _CommonPropsModifier<Content: View, Value: Hashable>:
  View, _CommonPropsLink, _ContentReplacingModifier, _EquatableEnvironmentModifier,
  _LayoutValueProvider, _RowTakingView
{
  typealias Body = Never

  static var _heldType: _HeldType { .type(Content.self) }

  let content: Content
  let keyPath: WritableKeyPath<CommonProps, Value?>
  let value: Value?
  let keepsUnset: Bool
  var element: (any View)?

  var environmentOverrideKeyPath: AnyKeyPath {
    keyPath
  }

  var linkedView: any View {
    content
  }

  var _content: any View {
    content
  }

  var ownFrameBounds: CommonProps {
    CommonProps()
  }

  /// The view's share of its row's or column's space, `nil` when the run of modifiers
  /// sets none of `grow`, `shrink` and `basis`.
  private var flex: StackShare? {
    let props = chainedProps.props
    if props.hidden == true {
      return StackShare()
    }
    guard props.grow != nil || props.shrink != nil || props.basis != nil else {
      return nil
    }
    return StackShare(
      grow: props.grow ?? 0, shrink: props.shrink ?? 1,
      basis: props.basis?.shared ?? .automatic)
  }

  /// A view that grows in a column takes the rows left over.
  func _takesRows(in environment: EnvironmentValues) -> Bool {
    environment._stackAxis == .vertical && !environment._stackGivesHeight
      && (flex?.grow ?? 0) > 0
  }

  func _replacingContent(with content: some View) -> any View {
    _CommonPropsModifier<_, Value>(
      content: content, keyPath: keyPath, value: value, keepsUnset: keepsUnset,
      element: element)
  }

  func chain(onto chained: inout _ChainedProps) {
    if value != nil || !keepsUnset {
      chained.set(keyPath, to: value)
    }
  }

  func _hasSameEnvironmentOverride(as other: any _EquatableEnvironmentModifier) -> Bool {
    keyPath == other.environmentOverrideKeyPath
      && other._isEnvironmentOverrideValueEqual(to: value as Any)
  }

  func _isEnvironmentOverrideValueEqual(to other: Any) -> Bool {
    guard let other = other as? Value? else {
      return false
    }
    return value == other
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    _visitChildren(
      in: environment,
      environmentOverrides: environmentOverrides,
      reusing: nil,
      visit
    )
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    reusing resolvedEnvironment: EnvironmentValues?,
    _ visit: (_ViewChild) -> Void
  ) {
    guard value != nil || !keepsUnset else {
      visit(
        _ViewChild(
          slot: .index(0),
          view: content,
          environment: environment,
          environmentOverrides: environmentOverrides
        )
      )
      return
    }
    let childEnvironment: EnvironmentValues
    if let resolvedEnvironment {
      childEnvironment = resolvedEnvironment
    } else {
      var props = environment.commonProps
      props[keyPath: keyPath] = value
      var resolved = environment
      resolved.nodeProps = props == CommonProps() ? nil : props
      childEnvironment = resolved
    }
    visit(
      _ViewChild(
        slot: .index(0),
        view: content,
        environment: childEnvironment,
        environmentOverrides: environmentOverrides
          + [EnvironmentValues.nodePropsOverride]
      )
    )
  }

  func _layoutValue(for key: ObjectIdentifier) -> Any? {
    key == ObjectIdentifier(StackShare.self) ? flex : nil
  }

  func _hasSameLayoutValues(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return flex == other.flex
  }
}

extension View {
  fileprivate func setting<Value: Hashable>(
    _ keyPath: WritableKeyPath<CommonProps, Value?>,
    _ value: Value?,
    keepsUnset: Bool = false
  ) -> _CommonPropsModifier<Self, Value> {
    _CommonPropsModifier(
      content: self,
      keyPath: keyPath,
      value: value,
      keepsUnset: keepsUnset
    )
  }

  /// This view with `role`, a name of the program's own, such as `myplugin.row`, for a
  /// terminal that draws views itself from their description. In cells only a card reads
  /// it, for the icon of a head that names none.
  public func role(_ role: String) -> some View {
    setting(\.role, role)
  }

  /// This view with its own icon, border or fill in `tone`'s color, or the default's when
  /// `tone` is `nil`.
  ///
  /// A tone colors only a view that has such a part, an ``Icon`` or a ``Badge`` for one. It
  /// doesn't color a ``Text``, whose spans take a ``SpanToken``, and the views inside a
  /// stack don't take the stack's.
  public func tone(_ tone: Tone?) -> some View {
    setting(\.tone, tone)
  }

  /// This view with `mark` for a drag in progress, or none when `mark` is `nil`. A terminal
  /// that draws views itself from their description draws the mark; in cells it changes
  /// nothing.
  public func mark(_ mark: Mark?) -> some View {
    setting(\.mark, mark)
  }

  /// This view with `text` as its help: the tooltip in a terminal that draws views itself
  /// from their description, and the name of a control that shows no text of its own.
  public func help(_ text: String) -> some View {
    setting(\.help, text)
  }

  /// This view with `label` as its accessible name, for a view that shows no text.
  public func accessibilityLabel(_ label: String) -> some View {
    setting(\.accessibilityLabel, label)
  }

  /// This view linked to `link`, for a view that opens or copies what it shows.
  public func link(_ link: String) -> some View {
    setting(\.link, link)
  }

  /// This view hidden when `hidden` is `true`: kept out of the layout of its row or column,
  /// drawn as nothing, and still mounted, so the state of the views it holds is the same
  /// when it is shown again. Neither it nor any view in it takes an event until then.
  ///
  /// Where SwiftUI's `hidden()` keeps the view's room, a hidden view here takes none, its
  /// `grow` and `frame` with it, and a row or a column gives it no gap. A view around it,
  /// such as a `padding`, still takes its own room.
  public func hidden(_ hidden: Bool = true) -> some View {
    _KindHidden(content: self, hidden: hidden)
  }

  /// This view taking `grow` shares of the free space along its row or column.
  ///
  /// A row shares the width it is offered. A column shares only a height it is given: by a
  /// `frame` with a `height`, a `minHeight` or `maxHeight: .infinity`, by its own `grow` in
  /// a column given one, or as a pane of a split or a screen of a `NavigationStack`. Write
  /// the column around a whole screen with `.frame(maxHeight: .infinity)`. The shares do
  /// not depend on `layoutPriority`, which says what gives way where cells are short.
  ///
  /// The share is room for the view, which may draw smaller: in a column a `VStack` fills
  /// its rows, a `Box` fills them when what it holds does, and a text, a `Card` or an
  /// `HStack` stays as tall as its content, with the border around it.
  /// `.frame(minHeight: .fraction(1)).border().grow()` draws the border around all of them.
  /// Write `grow` after `border`, which hides it from the row or column.
  public func grow(_ grow: Double = 1) -> some View {
    setting(\.grow, grow)
  }

  /// This view giving up `shrink` shares of the space its row or column lacks.
  public func shrink(_ shrink: Double = 1) -> some View {
    setting(\.shrink, shrink)
  }

  /// This view's length along its row or column before it grows or shrinks: its width in a
  /// row, its height in a column. Without a basis a view starts from its own length.
  ///
  /// A fraction counts only where the row or column has a length to share: a column that
  /// is as tall as its content starts the view from its own height.
  public func basis(_ basis: Basis) -> some View {
    setting(\.basis, basis)
  }

  /// This view's least and greatest sizes; a greatest size also clips it. A bound not given
  /// is left as it was. The view lays out within the bounds at its top leading corner, and
  /// the nearest `frame` that sets a bound wins.
  ///
  /// The bounds are ``Extent`` values, so a call such as `.frame(maxWidth: .characters(4))`
  /// takes this frame where Tessera's takes counts of cells.
  public func frame(
    minWidth: Extent? = nil,
    maxWidth: Extent? = nil,
    minHeight: Extent? = nil,
    maxHeight: Extent? = nil
  ) -> some View {
    _KindFrame(
      content: self,
      minWidth: minWidth,
      minHeight: minHeight,
      maxWidth: maxWidth,
      maxHeight: maxHeight
    )
  }
}

extension Extent {
  /// The fraction of the parent this extent is, `nil` for a count of cells.
  var fraction: Double? {
    guard case .fraction(let fraction) = self else {
      return nil
    }
    return fraction
  }

  /// The cells this extent comes to in a parent `offered` cells long, `nil` for a fraction
  /// of a parent that offers no length.
  func cells(of offered: Int?) -> Int? {
    switch self {
    case .characters(let count), .lines(let count):
      max(count, 0)
    case .fraction(let fraction):
      offered.map { FractionLength.cells(fraction, of: $0) }
    }
  }
}

/// Lays the view it holds out within least and greatest sizes, and sets them as its props.
///
/// The view is offered at most the greatest size, takes at least the least one, and is
/// clipped to the frame. A bound a nearer `frame` sets is that frame's alone, so the bounds
/// laid out are the ones described. A fraction is of the length the frame is offered, or
/// of the row's or the column's when the frame is in one (see ``FrameFractions``).
/// The greatest bounds apply once the kind is drawn: on a kind a ``FallbackBox`` draws, the
/// view the run of modifiers around it holds, they are described but not laid out. A
/// greatest bound on any other view, such as a `VStack` or a `padding` around the kind, is
/// laid out. The walk passes through the frame to the view.
private struct _KindFrame<Content: View>: _CommonPropsLink, _DescriptionWalkable,
  _FractionView, _LayoutValueProvider, _LayoutView
{
  typealias Body = Never

  let content: Content
  let minWidth: Extent?
  let minHeight: Extent?
  let maxWidth: Extent?
  let maxHeight: Extent?
  var element: (any View)?

  var _descriptionWalkTreatment: _DescriptionWalkTreatment {
    .passThrough
  }

  /// Each bound with where it goes among the props.
  private var bounds: [(WritableKeyPath<CommonProps, Extent?>, Extent?)] {
    [
      (\.minWidth, minWidth),
      (\.minHeight, minHeight),
      (\.maxWidth, maxWidth),
      (\.maxHeight, maxHeight),
    ]
  }

  var linkedView: any View {
    content
  }

  var ownFrameBounds: CommonProps {
    var props = CommonProps()
    for (keyPath, value) in bounds {
      props[keyPath: keyPath] = value
    }
    return props
  }

  /// Whether the view the frame holds is hidden, so the frame lays out as none.
  private var isHidden: Bool {
    heldProps.props.hidden == true
  }

  /// The bounds this frame lays out: its own, less those a nearer frame sets, and less the
  /// greatest ones when a fallback box draws the view; none when the view is hidden.
  private var laidOut: CommonProps {
    guard !isHidden else {
      return CommonProps()
    }
    let nearer = heldProps.props
    var props = CommonProps()
    for (keyPath, value) in bounds where nearer[keyPath: keyPath] == nil {
      props[keyPath: keyPath] = value
    }
    if holdsFallbackBox {
      props.maxWidth = nil
      props.maxHeight = nil
    }
    return props
  }

  /// Which of the bounds the run of frames around the view lays out are fractions; none
  /// when the view is hidden.
  private var fractions: FrameFractions {
    guard !isHidden else {
      return FrameFractions()
    }
    var props = frameBounds
    if holdsFallbackBox {
      props.maxWidth = nil
      props.maxHeight = nil
    }
    return FrameFractions(
      width: FrameFractions.Axis(
        least: props.minWidth?.fraction, greatest: props.maxWidth?.fraction),
      height: FrameFractions.Axis(
        least: props.minHeight?.fraction, greatest: props.maxHeight?.fraction)
    )
  }

  var _hasFraction: Bool {
    fractions != FrameFractions()
  }

  var _modifiesEachSubview: Bool {
    true
  }

  func chain(onto chained: inout _ChainedProps) {
    for (keyPath, value) in bounds where value != nil {
      chained.set(keyPath, to: value)
    }
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    visit(
      _ViewChild(
        slot: .index(0),
        view:
          content
          .setting(\.minWidth, minWidth, keepsUnset: true)
          .setting(\.minHeight, minHeight, keepsUnset: true)
          .setting(\.maxWidth, maxWidth, keepsUnset: true)
          .setting(\.maxHeight, maxHeight, keepsUnset: true),
        environment: environment,
        environmentOverrides: environmentOverrides
      )
    )
  }

  func _sizeThatFits(
    _ proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    let bounds = laidOut
    let base = proposal.fractionBase
    let size =
      subviews.first?.measure(offer(proposal, bounds))
      ?? TerminalSize(columns: 0, rows: 0)
    return TerminalSize(
      columns: clamp(
        size.columns,
        least(bounds.minWidth, of: base.width, offered: proposal.width),
        bounds.maxWidth?.cells(of: base.width)
      ),
      rows: clamp(
        size.rows,
        least(bounds.minHeight, of: base.height, offered: proposal.height),
        bounds.maxHeight?.cells(of: base.height)
      )
    )
  }

  func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    let size = _sizeThatFits(proposal, subviews: subviews)
    let own = Rect(origin: bounds.origin, size: size)
    subviews.first?.placeClipped(
      bounds.origin,
      offer(proposal, laidOut),
      own.intersection(bounds)
        ?? Rect(origin: bounds.origin, size: TerminalSize(columns: 0, rows: 0))
    )
  }

  func _hasSameLayout(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return laidOut == other.laidOut
  }

  func _layoutValue(for key: ObjectIdentifier) -> Any? {
    key == ObjectIdentifier(_FrameFractionsKey.self) ? fractions : nil
  }

  func _hasSameLayoutValues(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return fractions == other.fractions
  }

  /// What the frame offers the view: what it is offered, at most the greatest size, its
  /// least height given to the view to fill. A fraction in the view is of the room the
  /// frame leaves it.
  private func offer(_ proposal: ProposedSize, _ bounds: CommonProps) -> ProposedSize {
    let base = proposal.fractionBase
    let widest = bounds.maxWidth?.cells(of: base.width)
    let tallest = bounds.maxHeight?.cells(of: base.height)
    let given = GivenHeight.least(
      least(bounds.minHeight, of: base.height, offered: proposal.height),
      isFraction: bounds.minHeight?.fraction != nil,
      within: proposal.givenHeight)
    return ProposedSize(
      width: capped(proposal.width, widest),
      height: capped(proposal.height, tallest),
      givenHeight: given?.capped(to: tallest),
      base: FractionBase(
        width: capped(base.width, widest), height: capped(base.height, tallest))
    )
  }

  /// The cells of a least bound. A fraction takes no more than the frame is offered, and
  /// nothing where it is offered none: it fills room, and never asks for any.
  private func least(_ bound: Extent?, of base: Int?, offered: Int?) -> Int? {
    guard bound?.fraction != nil else {
      return bound?.cells(of: base)
    }
    guard let offered, let cells = bound?.cells(of: base) else {
      return nil
    }
    return min(cells, offered)
  }

  private func capped(_ offered: Int?, _ greatest: Int?) -> Int? {
    guard let offered else {
      return nil
    }
    return greatest.map { min(offered, $0) } ?? offered
  }

  private func clamp(_ value: Int, _ least: Int?, _ greatest: Int?) -> Int {
    min(max(value, least ?? value), greatest ?? Int.max)
  }
}

/// Keeps the view it holds out of the layout while it is hidden, and sets `hidden` as its
/// prop.
///
/// A hidden view measures nothing and places its content nowhere, so the graph keeps the
/// content mounted with its state, gives it no room and draws it as nothing. It lays out
/// as a view with no `grow`, `shrink` or `basis`. The walk passes through the modifier to
/// the view, and while the view is hidden describes it and all it holds though nothing of
/// them is placed, and refuses events for them.
private struct _KindHidden<Content: View>: _CommonPropsLink, _DescriptionWalkable,
  _LayoutValueProvider, _LayoutView, _FillingView
{
  typealias Body = Never

  let content: Content
  let hidden: Bool
  var element: (any View)?

  var _descriptionWalkTreatment: _DescriptionWalkTreatment {
    hides ? .passThroughHidden : .passThrough
  }

  var linkedView: any View {
    content
  }

  var ownFrameBounds: CommonProps {
    CommonProps()
  }

  /// Whether the run of modifiers this one is in hides the view: the nearest `hidden`
  /// decides.
  private var hides: Bool {
    chainedProps.props.hidden == true
  }

  var _modifiesEachSubview: Bool {
    true
  }

  func chain(onto chained: inout _ChainedProps) {
    chained.set(\.hidden, to: hidden)
  }

  /// A hidden view takes no room, so it fills no axis.
  func _filledAxes(holding content: _FilledAxes) -> _FilledAxes {
    hides ? [] : content
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    visit(
      _ViewChild(
        slot: .index(0),
        view: content.setting(\.hidden, hidden),
        environment: environment,
        environmentOverrides: environmentOverrides
      )
    )
  }

  func _sizeThatFits(
    _ proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    guard !hides else {
      return TerminalSize(columns: 0, rows: 0)
    }
    return subviews.first?.measure(proposal) ?? TerminalSize(columns: 0, rows: 0)
  }

  func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    guard !hides else {
      return
    }
    subviews.first?.place(bounds.origin, proposal)
  }

  func _hasSameLayout(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return hides == other.hides
  }

  func _layoutValue(for key: ObjectIdentifier) -> Any? {
    guard hides else {
      return nil
    }
    switch key {
    case ObjectIdentifier(StackShare.self): return StackShare()
    case ObjectIdentifier(_FrameFractionsKey.self): return FrameFractions()
    default: return nil
    }
  }

  func _hasSameLayoutValues(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return hides == other.hides
  }
}

extension _KindHidden: _SpreadableView {
  package static var _heldType: _HeldType { .type(Content.self) }

  package func _held(in environment: EnvironmentValues) -> (any View)? {
    content
  }

  package func _spread(over row: some View) -> any View {
    _KindHidden<_>(content: row, hidden: hidden)
  }
}

extension _KindFrame: _SpreadableView {
  package static var _heldType: _HeldType { .type(Content.self) }

  package func _held(in environment: EnvironmentValues) -> (any View)? {
    content
  }

  package func _spread(over row: some View) -> any View {
    _KindFrame<_>(
      content: row, minWidth: minWidth, minHeight: nil, maxWidth: maxWidth, maxHeight: nil
    )
  }
}
