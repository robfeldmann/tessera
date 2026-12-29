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
      proxy.value(ObjectIdentifier(key)) as? Key.Value ?? Key.defaultValue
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
    layout.sizeThatFits(proposal, subviews: Subviews(subviews))
  }

  package func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    layout.placeSubviews(
      in: bounds,
      proposal: proposal,
      subviews: Subviews(subviews)
    )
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

/// A layout that modifies the one view it holds, as a frame or padding does.
///
/// When what such a layout holds gives several subviews, as a `ForEach` does, the layout
/// around it lays each of them out through this layout on its own.
package protocol _SubviewModifierLayout: Layout {}
