import TesseraCore
import TesseraTerminalCore

/// An integer-cell algorithm that measures and places a view's direct children.
///
/// The sizes a layout answers are kept between passes. A layout that is `Equatable` must
/// compare every property its sizing or placement reads, or it is given a stale size.
public protocol Layout {
  /// Returns the size selected for `subviews` under `proposal`.
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize

  /// Places each visible child in absolute `bounds`.
  func placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: Subviews
  )
}

/// A value supplied by a child to its enclosing layout.
public protocol LayoutValueKey {
  /// The value supplied to a layout.
  associatedtype Value
  /// The value read when a child does not supply this key.
  static var defaultValue: Value { get }
}

/// The direct children available to a ``Layout`` implementation.
public struct Subviews: RandomAccessCollection {
  /// The collection's integer position.
  public typealias Index = Int

  /// One child measured and placed by a ``Layout``.
  public struct Subview {
    /// The child's allocation priority in a linear stack.
    public var priority: Int {
      self[_LayoutPriorityKey.self]
    }

    package var _isSpacer: Bool {
      self[_SpacerLayoutValueKey.self]
    }

    /// Whether the child is empty space, flexible or of a set length. A row too short for
    /// what it holds gives this up before a child's words.
    package var _isSpace: Bool {
      _isSpacer || self[_FixedSpaceLayoutValueKey.self]
    }

    /// What tells this child from its siblings, and stays the child's while others come and
    /// go.
    package var id: _LayoutSubviewID { proxy.id }

    fileprivate let proxy: _LayoutSubviewProxy

    package init(_ proxy: _LayoutSubviewProxy) {
      self.proxy = proxy
    }

    /// Measures this child under `proposal`.
    public func sizeThatFits(_ proposal: ProposedSize) -> TerminalSize {
      proxy.measure(proposal)
    }

    /// Places this child at an absolute terminal-cell origin.
    public func place(
      at origin: TerminalPosition,
      proposal: ProposedSize
    ) {
      proxy.place(origin, proposal)
    }

    package func place(
      at origin: TerminalPosition,
      proposal: ProposedSize,
      clip: Rect
    ) {
      proxy.placeClipped(origin, proposal, clip)
    }

    /// Reads a value supplied by this child for its enclosing layout.
    public subscript<Key: LayoutValueKey>(key: Key.Type) -> Key.Value {
      // Most children give no value, and a cast finds that out at many times the cost.
      guard let value = proxy.value(ObjectIdentifier(key)) else {
        return Key.defaultValue
      }
      return value as? Key.Value ?? Key.defaultValue
    }
  }

  /// The first valid subview index.
  public var startIndex: Int { proxy.startIndex }
  /// The end sentinel after the final subview index.
  public var endIndex: Int { proxy.endIndex }

  private let proxy: _LayoutSubviewsProxy

  package init(_ proxy: _LayoutSubviewsProxy) {
    self.proxy = proxy
  }

  /// The subviews of `subviews` in order, each placed clipped to `clip` when it is given.
  package init(_ subviews: some Sequence<Subview>, clip: Rect? = nil) {
    proxy = _LayoutSubviewsProxy(
      subviews.map { subview in
        guard let clip else {
          return subview.proxy
        }
        let inner = subview.proxy
        return _LayoutSubviewProxy(
          id: inner.id,
          measure: inner.measure,
          place: { origin, proposal, _ in inner.placeClipped(origin, proposal, clip) },
          value: inner.value
        )
      })
  }

  /// `subviews` of a layout, where each one offered a size with no fraction lengths of its
  /// own gets those `bases` finds for it.
  fileprivate init(_ subviews: _LayoutSubviewsProxy, bases: OfferedBases) {
    func based(_ proposal: ProposedSize, for id: _LayoutSubviewID) -> ProposedSize {
      guard !proposal.hasSeparateBase, let base = bases.base(of: id) else {
        return proposal
      }
      return ProposedSize(
        width: proposal.width, height: proposal.height, givenHeight: proposal.givenHeight,
        base: base)
    }
    self.init(
      _LayoutSubviewsProxy(
        subviews.map { inner in
          _LayoutSubviewProxy(
            id: inner.id,
            measure: { inner.measure(based($0, for: inner.id)) },
            place: { origin, proposal, clip in
              let proposal = based(proposal, for: inner.id)
              if let clip {
                inner.placeClipped(origin, proposal, clip)
              } else {
                inner.place(origin, proposal)
              }
            },
            value: inner.value)
        }))
  }

  /// `subviews`, with `offered` called with every size one of them is measured at.
  fileprivate init(
    _ subviews: _LayoutSubviewsProxy,
    offered: @escaping (_LayoutSubviewID, ProposedSize) -> Void
  ) {
    self.init(
      _LayoutSubviewsProxy(
        subviews.map { inner in
          _LayoutSubviewProxy(
            id: inner.id,
            measure: {
              offered(inner.id, $0)
              return inner.measure($0)
            },
            place: inner.place,
            value: inner.value)
        }))
  }

  /// Accesses the child at `position`.
  public subscript(position: Int) -> Subview {
    Subview(proxy[position])
  }
}

extension Layout {
  /// Creates a view whose direct children are managed by this layout value.
  public func callAsFunction<Content: View>(
    @ViewBuilder _ content: () -> Content
  ) -> some View {
    _LayoutContainer(layout: self, content: content())
  }
}

/// A view that draws around, under or over one other view without holding it as its only
/// child.
package protocol _DecoratedView: View {
  /// The view as it was written, before it was decorated; `nil` for a value that decorates
  /// none.
  var _decorated: (any View)? { get }
}

/// A layout of a view and one decoration of it.
protocol _DecoratingLayout: Layout {
  /// The place of the decorated view among the two.
  static var decoratedIndex: Int { get }
  /// Whether the decoration has room on a view one line high.
  static var fitsOneLine: Bool { get }
}

/// A layout that says which axes its view fills (see ``_FillingView``).
protocol _FillingLayout: Layout {
  var _fillingIndex: Int? { get }
  func _filledAxes(holding content: _FilledAxes) -> _FilledAxes
}

extension _FillingLayout {
  var _fillingIndex: Int? { nil }
}

extension _LayoutContainer: _FillingView {
  package var _fillingIndex: Int? {
    (layout as? any _FillingLayout)?._fillingIndex
  }

  package func _filledAxes(holding content: _FilledAxes) -> _FilledAxes {
    (layout as? any _FillingLayout)?._filledAxes(holding: content) ?? content
  }
}

extension _LayoutContainer: _DecoratedView {
  package var _decorated: (any View)? {
    guard let decorating = Algorithm.self as? any _DecoratingLayout.Type,
      let pair = content as? any _StructuralView
    else {
      return nil
    }
    var index = 0
    var decorated: (any View)?
    pair._visitChildren(in: EnvironmentValues(), environmentOverrides: []) { child in
      if index == decorating.decoratedIndex {
        decorated = child.view
      }
      index += 1
    }
    return decorated
  }
}

extension _LayoutContainer: _SpreadableView {
  package static var _heldType: _HeldType {
    if Algorithm.self is any _SubviewModifierLayout.Type {
      return .type(Content.self)
    }
    guard let decorating = Algorithm.self as? any _DecoratingLayout.Type,
      let decorated = (Content.self as? any _FixedList.Type)?
        ._viewType(at: decorating.decoratedIndex)
    else {
      return .none
    }
    return .type(decorated)
  }

  package func _held(in environment: EnvironmentValues) -> (any View)? {
    layout is any _SubviewModifierLayout ? content : _decorated
  }

  package func _spread(over row: some View) -> any View {
    if let modifier = layout as? any _SubviewModifierLayout {
      return modifier._inOneLine { row }
    }
    guard let decorating = Algorithm.self as? any _DecoratingLayout.Type,
      decorating.fitsOneLine, let pair = content as? any _StructuralView
    else {
      return row
    }
    var views: [any View] = []
    pair._visitChildren(in: EnvironmentValues(), environmentOverrides: []) {
      views.append($0.view)
    }
    views[decorating.decoratedIndex] = row
    func laidOut(_ first: some View, _ second: some View) -> any View {
      layout {
        first
        second
      }
    }
    return laidOut(views[0], views[1])
  }
}

package struct _LayoutContainer<Algorithm: Layout, Content: View>: View, _LayoutView {
  package typealias Body = Never

  let layout: Algorithm
  let content: Content

  package var _modifiesEachSubview: Bool {
    Algorithm.self is any _SubviewModifierLayout.Type
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    _visitLayoutChildren(
      content,
      in: environment,
      environmentOverrides: environmentOverrides,
      visit
    )
  }

  package func _sizeThatFits(
    _ proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    layout.sizeThatFits(
      proposal,
      subviews: subviews.hasFraction()
        ? subviewsWithBases(subviews, base: proposal.fractionBase) : Subviews(subviews))
  }

  package func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    guard subviews.hasFraction() else {
      layout.placeSubviews(in: bounds, proposal: proposal, subviews: Subviews(subviews))
      return
    }
    let subviews = subviewsWithBases(subviews, base: proposal.fractionBase)
    // A layout may place by what it kept in a reference when it was measured, which is now
    // of the whole room.
    _ = layout.sizeThatFits(proposal, subviews: subviews)
    layout.placeSubviews(in: bounds, proposal: proposal, subviews: subviews)
  }

  private func subviewsWithBases(_ subviews: _LayoutSubviewsProxy, base: FractionBase)
    -> Subviews
  {
    let bases = OfferedBases(of: base)
    // Before the layout is asked, so that it never runs inside itself: it may keep what it
    // finds in a reference.
    _ = layout.sizeThatFits(
      ProposedSize(width: base.width, height: base.height),
      subviews: Subviews(subviews, offered: bases.record))
    return Subviews(subviews, bases: bases)
  }

  /// A layout that is not equatable is never the same as another, since nothing it reads
  /// can be compared.
  package func _hasSameLayout(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return _isEqual(layout, other.layout)
  }
}

/// The lengths the fractions in each subview of a layout are of: those the layout offers the
/// subview when it is itself offered the lengths its own fractions are of.
///
/// A layout says only what it offers, in the room it has at the moment. A stack around it
/// offers it less and less of that room while it shares the room out, and places it in what
/// it took, so what it offers then is no measure of a fraction. Asked with the whole room, a
/// layout that keeps two rows, one that halves its width and one that offers a fixed size
/// each answer with the share a fraction in them is of.
private final class OfferedBases {
  private var bases: [_LayoutSubviewID: FractionBase] = [:]
  /// The lengths the layout's own fractions are of.
  private let own: FractionBase

  init(of own: FractionBase) {
    self.own = own
  }

  /// `length` when it is a share of a room, not a question about the subview's limits.
  private static func share(_ length: Int?) -> Int? {
    length == 0 || length == .max ? nil : length
  }

  /// Records what the layout offers `id`.
  ///
  /// The last length offered along an axis counts. A layout may ask for the least, the ideal
  /// or the greatest size too, and an offer of 0, of no length or of `.max` says nothing of
  /// the share.
  func record(_ id: _LayoutSubviewID, _ offer: ProposedSize) {
    let base = bases[id] ?? .none
    bases[id] = FractionBase(
      width: Self.share(offer.width) ?? base.width,
      height: Self.share(offer.height) ?? base.height)
  }

  /// The lengths for `id`, `nil` when the layout measures it at no size, as one that only
  /// places it does.
  ///
  /// A layout that offers no share along an axis takes what the subview answers with, so a
  /// fraction in it is of the layout's own.
  func base(of id: _LayoutSubviewID) -> FractionBase? {
    bases[id].map {
      FractionBase(width: $0.width ?? own.width, height: $0.height ?? own.height)
    }
  }
}

/// A layout that modifies the one view it holds, as a frame or padding does.
///
/// When what such a layout holds gives several subviews, as a `ForEach` does, the layout
/// around it lays each of them out through this layout on its own.
package protocol _SubviewModifierLayout: Layout {
  /// This layout with nothing above or below the view it modifies, for a row one line high.
  var _inOneLine: Self { get }
}
