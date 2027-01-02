/// What the type of a view says of it: the protocols of the graph it conforms to, and how to
/// reach it through each of them without asking again.
///
/// A conformance is found by a search the Swift runtime does, and a node asks of more than
/// thirty protocols, so the graph finds them once for each type of view it holds. Each flag
/// is the ``RuntimeNode`` property of its name, which says what it means.
package final class ViewTraits {
  let barsScrollEdge: Bool
  let canBeInert: Bool
  let canHostFocusRing: Bool
  let claimsBySight: Bool
  let drawsRingPart: Bool
  let erasesContentType: Bool
  let givesLayoutValues: Bool
  let guidesDescription: Bool
  let holdsProgramKeys: Bool
  let holdsScrollPort: Bool
  let holdsViewState: Bool
  let hostsScrollEdge: Bool
  let isComparable: Bool
  let isDescribed: Bool
  let isFocusGroup: Bool
  let isLayerMark: Bool
  let isLayout: Bool
  let isLayoutMark: Bool
  let isOptional: Bool
  let isPaneStack: Bool
  let isPaneView: Bool
  let isScreenStack: Bool
  let isSightAware: Bool
  let isStructural: Bool
  let isViewList: Bool
  let keepsRows: Bool
  let namesFocus: Bool
  let opensLayer: Bool
  let ranksDefaultFocus: Bool
  let readsDeclaredKeys: Bool
  let readsFocusWithin: Bool
  let readsLaidOutSize: Bool
  let relaysLayoutValues: Bool
  let resolvesFilledAxes: Bool
  let resolvesFractions: Bool
  let ridesScrollEdge: Bool
  let setsEnvironment: Bool
  let takesRowsItself: Bool
  let takesStyle: Bool
  /// Whether a view of the type equals another; `nil` for a type that cannot be compared.
  let areEqual: ((any View, any View) -> Bool)?
  /// A view of the type as the ``DescribedView`` it is; `nil` for a type that is none.
  let describedView: ((any View) -> (any DescribedView)?)?
  /// A view of the type as the ``_LayoutView`` it is; `nil` for a type that is none.
  let layoutView: ((any View) -> (any _LayoutView)?)?
  /// The storage of a leaf of the type; `nil` for a type that is no leaf.
  let makeLeafStorage: ((any View) -> (any _LeafStorage)?)?
  let viewTypeName: String

  package init<Content: View>(of type: Content.Type) {
    barsScrollEdge = Content.self is any _ScrollEdgeBarrier.Type
    canBeInert = Content.self is any _InertView.Type
    canHostFocusRing = Content.self is any _FocusRingHost.Type
    claimsBySight = Content.self is any SightClaimingView.Type
    drawsRingPart = Content.self is any _FocusRingPart.Type
    erasesContentType = Content.self is any _AnyViewIdentityBarrier.Type
    givesLayoutValues = Content.self is any _LayoutValueProvider.Type
    guidesDescription = Content.self is any _DescriptionWalkable.Type
    holdsProgramKeys = Content.self is any _ProgramKeyView.Type
    holdsScrollPort = Content.self is any _ScrollPortView.Type
    holdsViewState = Content.self is any StatefulView.Type
    hostsScrollEdge = Content.self is any _ScrollEdgeHost.Type
    isComparable =
      Content.self is any _EquatableView.Type || Content.self is any Equatable.Type
    isDescribed = Content.self is any DescribedView.Type
    isFocusGroup = Content.self is any _FocusGroupView.Type
    isLayerMark = Content.self is any _LayerMark.Type
    isLayout = Content.self is any _LayoutView.Type
    isLayoutMark = Content.self is any _LayoutMark.Type
    isOptional = Content.self is any _OptionalView.Type
    isPaneStack = Content.self is any _PaneStackView.Type
    isPaneView = Content.self is any _PaneView.Type
    isScreenStack = Content.self is any _ScreenStackView.Type
    isSightAware = Content.self is any SightAwareView.Type
    isStructural = Content.self is any _StructuralView.Type
    isViewList = Content.self is any _ViewList.Type
    namesFocus = Content.self is any _FocusNaming.Type
    opensLayer = Content.self is any _LayerView.Type
    ranksDefaultFocus = Content.self is any _DefaultFocusPreferring.Type
    readsDeclaredKeys = Content.self is any _DeclaredKeysReading.Type
    readsFocusWithin = Content.self is any _FocusWithinView.Type
    readsLaidOutSize = Content.self is any SizeAwareView.Type
    relaysLayoutValues = Content.self is any _LayoutValueRelay.Type
    resolvesFilledAxes = Content.self is any _FillingView.Type
    resolvesFractions = Content.self is any _FractionView.Type
    ridesScrollEdge = Content.self is any _ScrollEdgeRider.Type
    setsEnvironment = Content.self is any _EquatableEnvironmentModifier.Type
    takesRowsItself = Content.self is any _RowTakingView.Type
    takesStyle = Content.self is any StyledView.Type
    keepsRows = isDescribed && !(Content.self is any _ArrangingView.Type)
    areEqual = comparison(of: type)
    describedView = (type as? any DescribedView.Type).map { described(as: $0) }
    layoutView = (type as? any _LayoutView.Type).map { layout(as: $0) }
    makeLeafStorage =
      isOptional ? nil : (type as? any LeafView.Type).map { leafStorage(of: $0) }
    viewTypeName = reportedName(of: type)
  }
}

private func comparison(of type: any View.Type) -> ((any View, any View) -> Bool)? {
  func content<Value: _EquatableView>(of _: Value.Type) -> (any View, any View) -> Bool {
    { old, new in (old as? Value)?._isContentEqual(to: new) == true }
  }
  func value<Value: Equatable>(of _: Value.Type) -> (any View, any View) -> Bool {
    { old, new in
      guard let old = old as? Value, let new = new as? Value else {
        return false
      }
      return old == new
    }
  }
  if let type = type as? any _EquatableView.Type {
    return content(of: type)
  }
  return (type as? any Equatable.Type).map { value(of: $0) }
}

private func described<Content: DescribedView>(
  as _: Content.Type
) -> (any View) -> (any DescribedView)? {
  { $0 as? Content }
}

private func layout<Content: _LayoutView>(
  as _: Content.Type
) -> (any View) -> (any _LayoutView)? {
  { $0 as? Content }
}

private func leafStorage(
  of type: any LeafView.Type
) -> (any View) -> (any _LeafStorage)? {
  func ticking<Leaf: _TickingLeaf>(_: Leaf.Type) -> (any View) -> (any _LeafStorage)? {
    { ($0 as? Leaf).map { TickingLeafStorage($0) } }
  }
  func line<Leaf: _LineLeaf>(_: Leaf.Type) -> (any View) -> (any _LeafStorage)? {
    { ($0 as? Leaf).map { ConcreteLineLeafStorage($0) } }
  }
  func plain<Leaf: LeafView>(_: Leaf.Type) -> (any View) -> (any _LeafStorage)? {
    { ($0 as? Leaf).map { ConcreteLeafStorage($0) } }
  }
  if let type = type as? any _TickingLeaf.Type {
    return ticking(type)
  }
  if let type = type as? any _LineLeaf.Type {
    return line(type)
  }
  return plain(type)
}

/// The name `type` goes by in what the graph reports.
private func reportedName(of type: any View.Type) -> String {
  func original<List: _StandInList>(of list: List.Type) -> any View.Type {
    List.Original.self
  }
  guard let list = type as? any _StandInList.Type else {
    return String(reflecting: type)
  }
  return reportedName(of: original(of: list))
}
