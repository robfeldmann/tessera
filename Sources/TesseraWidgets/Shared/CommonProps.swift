import TesseraCore
import TesseraLayout
import TesseraTerminalCore

/// The props every kind takes, as the modifiers above a view set them: a style role, a
/// tone, a mark, a tooltip, an accessible name, a link, and how the view shares the space
/// of its row or column.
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
  /// The shares of free space the view takes along its row or column.
  package var grow: Double?
  /// The shares of missing space the view gives up along its row or column.
  package var shrink: Double?
  /// The view's size along a wrapping row before it grows or shrinks.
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
private protocol _CommonPropsLink {
  /// The props this modifier and the run of them directly below it set.
  var chainedProps: _ChainedProps { get }
}

extension View {
  /// The props the run of modifiers that is this view sets, none when it is not one.
  fileprivate var chainedProps: _ChainedProps {
    (self as? any _CommonPropsLink)?.chainedProps ?? _ChainedProps()
  }
}

/// Sets one prop of ``CommonProps`` for the view it holds: to `value`, or, when `value` is
/// `nil`, back to none unless the modifier leaves an unset prop as it was.
///
/// It also gives the row or the column the view is in the view's `grow` and `shrink`, as
/// the run of modifiers directly around the view sets them.
private struct _CommonPropsModifier<Content: View, Value: Hashable>:
  View, _CommonPropsLink, _EquatableEnvironmentModifier, _LayoutValueProvider
{
  typealias Body = Never

  let content: Content
  let keyPath: WritableKeyPath<CommonProps, Value?>
  let value: Value?
  let keepsUnset: Bool

  var environmentOverrideKeyPath: AnyKeyPath {
    keyPath
  }

  var chainedProps: _ChainedProps {
    var chained = content.chainedProps
    if value != nil || !keepsUnset {
      chained.set(keyPath, to: value)
    }
    return chained
  }

  /// The view's share of its row's or column's space, `nil` when the run of modifiers
  /// sets neither `grow` nor `shrink`.
  private var flex: KindFlex? {
    let props = chainedProps.props
    guard props.grow != nil || props.shrink != nil else {
      return nil
    }
    return KindFlex(grow: props.grow ?? 0, shrink: props.shrink ?? 1)
  }

  func _hasSameEnvironmentOverride(as other: any _EquatableEnvironmentModifier) -> Bool {
    keyPath == other.environmentOverrideKeyPath
      && other._isEnvironmentOverrideValueEqual(to: value)
  }

  func _isEnvironmentOverrideValueEqual(to other: Any) -> Bool {
    guard let other = other as? Value? else {
      return false
    }
    return value == other
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [String],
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
    environmentOverrides: [String],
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
          + [EnvironmentValues.nodePropsOverrideName]
      )
    )
  }

  func _layoutValue(for key: ObjectIdentifier) -> Any? {
    key == ObjectIdentifier(KindFlex.self) ? flex : nil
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

  /// This view with `role`, a name of the program's own for its style sheet. Use names
  /// under the program's id, such as `myplugin.row`.
  @_spi(Kinds)
  public func role(_ role: String) -> some View {
    setting(\.role, role)
  }

  /// This view with its chrome in `tone`'s color, or the default's when `tone` is `nil`.
  @_spi(Kinds)
  public func tone(_ tone: Tone?) -> some View {
    setting(\.tone, tone)
  }

  /// This view with `mark` drawn over it for a drag in progress, or none when `mark` is
  /// `nil`.
  @_spi(Kinds)
  public func mark(_ mark: Mark?) -> some View {
    setting(\.mark, mark)
  }

  /// This view with `text` as its tooltip.
  @_spi(Kinds)
  public func help(_ text: String) -> some View {
    setting(\.help, text)
  }

  /// This view with `label` as its accessible name, for a view that shows no text.
  @_spi(Kinds)
  public func accessibilityLabel(_ label: String) -> some View {
    setting(\.accessibilityLabel, label)
  }

  /// This view linked to `link`, which opening or copying the view uses.
  @_spi(Kinds)
  public func link(_ link: String) -> some View {
    setting(\.link, link)
  }

  /// This view taking `grow` shares of the free space along its row or column.
  @_spi(Kinds)
  public func grow(_ grow: Double = 1) -> some View {
    setting(\.grow, grow)
  }

  /// This view giving up `shrink` shares of the space its row or column lacks.
  @_spi(Kinds)
  public func shrink(_ shrink: Double = 1) -> some View {
    setting(\.shrink, shrink)
  }

  /// This view's size along a wrapping row before it grows or shrinks. A row that does not
  /// wrap and a column start each view from its own size, as the reference's do.
  @_spi(Kinds)
  public func basis(_ basis: Basis) -> some View {
    setting(\.basis, basis)
  }

  /// This view's least and greatest sizes; a greatest size also clips it once the kind is
  /// drawn, as a kind a fallback box draws lays out its least sizes alone. A bound not
  /// given is left as it was. The view lays out within the bounds at its top leading
  /// corner, and the nearest `frame` that sets a bound wins, as for the node's props.
  ///
  /// The bounds are ``Extent`` values, so a call such as `.frame(maxWidth: .lines(4))`
  /// takes this frame where Tessera's takes counts of cells.
  @_spi(Kinds)
  public func frame(
    minWidth: Extent? = nil,
    minHeight: Extent? = nil,
    maxWidth: Extent? = nil,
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
  /// The cells this extent comes to in a parent `offered` cells long, `nil` for a fraction
  /// of a parent that offers no length.
  func cells(of offered: Int?) -> Int? {
    switch self {
    case .characters(let count), .lines(let count):
      max(count, 0)
    case .fraction(let fraction):
      offered.map { Int((min(max(fraction, 0), 1) * Double($0)).rounded(.down)) }
    }
  }
}

/// Lays the view it holds out within least and greatest sizes, and sets them as its props.
///
/// The view is offered at most the greatest size, takes at least the least one, and is
/// clipped to the frame. A bound a nearer `frame` sets is that frame's alone, so the bounds
/// laid out are the ones described. A fraction is of the length the frame is offered, or
/// of the row's or the column's when the frame is in one (see ``KindFrameFractions``).
/// The greatest bounds apply once the kind is drawn: on a kind a ``FallbackBox`` draws they
/// are described but not laid out. The walk passes through the frame to the view.
private struct _KindFrame<Content: View>: _CommonPropsLink, _DescriptionWalkable,
  _LayoutValueProvider, _LayoutView
{
  typealias Body = Never

  let content: Content
  let minWidth: Extent?
  let minHeight: Extent?
  let maxWidth: Extent?
  let maxHeight: Extent?

  var _descriptionWalkTreatment: _DescriptionWalkTreatment {
    .passThrough
  }

  var chainedProps: _ChainedProps {
    var chained = content.chainedProps
    for (keyPath, value) in bounds where value != nil {
      chained.set(keyPath, to: value)
    }
    return chained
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

  /// The bounds this frame lays out: its own, less those a nearer frame sets.
  private var laidOut: CommonProps {
    let nearer = content.chainedProps.props
    var props = CommonProps()
    for (keyPath, value) in bounds where nearer[keyPath: keyPath] == nil {
      props[keyPath: keyPath] = value
    }
    return props
  }

  /// Whether the run of frames around the view sets a width bound and a height bound that
  /// are fractions.
  private var fractions: KindFrameFractions {
    let props = chainedProps.props
    func isFraction(_ extent: Extent?) -> Bool {
      if case .fraction = extent { true } else { false }
    }
    return KindFrameFractions(
      width: isFraction(props.minWidth) || isFraction(props.maxWidth),
      height: isFraction(props.minHeight) || isFraction(props.maxHeight)
    )
  }

  /// The bounds this frame lays out around `subviews`: less the greatest ones when a
  /// fallback box draws the view.
  private func laidOut(around subviews: _LayoutSubviewsProxy) -> CommonProps {
    var props = laidOut
    let drawnByFallbackBox =
      subviews.first?.value(ObjectIdentifier(KindDrawnByFallbackBox.self)) as? Bool
    if drawnByFallbackBox == true {
      props.maxWidth = nil
      props.maxHeight = nil
    }
    return props
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [String],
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
    let bounds = laidOut(around: subviews)
    let size =
      subviews.first?.measure(offer(proposal, bounds))
      ?? TerminalSize(columns: 0, rows: 0)
    return TerminalSize(
      columns: clamp(
        size.columns,
        bounds.minWidth?.cells(of: proposal.width),
        bounds.maxWidth?.cells(of: proposal.width)
      ),
      rows: clamp(
        size.rows,
        bounds.minHeight?.cells(of: proposal.height),
        bounds.maxHeight?.cells(of: proposal.height)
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
      offer(proposal, laidOut(around: subviews)),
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
    key == ObjectIdentifier(KindFrameFractions.self) ? fractions : nil
  }

  func _hasSameLayoutValues(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return fractions == other.fractions
  }

  /// What the frame offers the view: what it is offered, at most the greatest size.
  private func offer(_ proposal: ProposedSize, _ bounds: CommonProps) -> ProposedSize {
    ProposedSize(
      width: capped(proposal.width, bounds.maxWidth?.cells(of: proposal.width)),
      height: capped(proposal.height, bounds.maxHeight?.cells(of: proposal.height))
    )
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

/// Whether a view's `frame` sets a width bound and a height bound that are fractions.
///
/// A fraction is of the view's parent, so a row or a column measures a child whose bound
/// along the stack is one at the stack's own length, and offers it that length when the
/// child takes the size it measured, not only the child's share.
struct KindFrameFractions: Equatable, LayoutValueKey {
  static let defaultValue = Self()

  var width = false
  var height = false
}
