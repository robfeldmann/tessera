import TesseraCore
import TesseraLayout
import TesseraTerminalCore

/// A viewport over children that may not fit in it (`scroll`): the rest is reached by
/// scrolling instead of being cut off.
///
/// The children stand one under the other, flush leading and with no space between them
/// unless `spacing` asks for some, whichever axes the view scrolls, and a `Divider` or a
/// `Spacer` among them follows that column, whatever stack the view is in. A program that
/// wants them another way gives the view one that arranges them, such as an `HStack`.
///
/// A view that scrolls rows fills the height it is offered, and is as tall as its children
/// where it is offered none. In a `frame(maxHeight:)` it is as tall as its children up to that
/// height, a number of rows or a fraction of the height the frame is offered; a number of
/// rows holds it also where the frame is offered none. A view that scrolls only
/// columns is as tall as its children and, where they overflow, the row of its indicator, up
/// to the height it is offered. Along the width, every scroll view takes what it is offered.
///
/// Given an `offset` binding, the view lays out the binding's value, and every move it makes
/// writes through the binding. Given none, the view keeps an offset of its own, which starts
/// at the origin and lasts as long as the view's place in the hierarchy. Either way the
/// content is drawn at the offset held to `0...max(content - viewport, 0)` on each axis the
/// view scrolls, and at zero on the other; holding it never writes the binding.
///
/// A turn of the mouse wheel over the view moves it one row, or one column sideways, unless
/// a view under the pointer inside it takes the turn; at an end the turn passes to the
/// scroll view that holds it. While its content overflows, a scroll view asks the terminal
/// to report the mouse, so a plain drag there no longer selects text and the user holds
/// the terminal's bypass key, such as Shift, to select.
///
/// While its content overflows an axis it scrolls, the view takes the arrow keys, Page Up,
/// Page Down, Home and End, and the letters `h`, `j`, `k`, `l`, `g` and `G` for Left, Down,
/// Up, Right, Home and End, as the library's fallback: after every key the views in focus
/// and the views of the kinds take, and after every key the program declares with
/// `keyBinding`. The scroll views around the focused view come first, the innermost first.
/// A key none of them has goes to the first scroll view in sight that has it, in document
/// order, and the innermost there. A view has Left and Right only while its content
/// overflows sideways, and the up and down keys only while it overflows downward; at an end
/// it still has them. So Page Down scrolls the page beside a focused list, and Down does
/// once the list is at its end and the key is pressed anew: the repeats of a held key go
/// only to the view that took the press. A letter never scrolls while a view takes text. A
/// layer that takes the keys keeps what is behind it still; beside one that leaves the
/// focus where it is, the scroll views around the focused view scroll.
///
/// The view takes no focus. Tab reaches the views it has scrolled away, and a view that
/// takes focus there is brought into sight. A program that handles keys only in
/// `Application.apply` is invisible to the view's routing, so declare those keys with
/// `keyBinding`: `apply` sees such a letter or arrow only when no scroll view offered it can
/// move further that way. A binding that refuses every write leaves the keys declared and
/// unanswered, and focus that lands on a view out of sight stays there, unseen.
///
/// A view whose content overflows rows draws a ``ScrollIndicator`` on the right edge of the
/// box or card around it, or in a column of its own, which it takes from the content's
/// width, where there is none; one whose content overflows columns draws one in its last
/// row. Content that fits draws none and keeps the whole frame. `scrollIndicators(_:)`
/// chooses whether the view draws them, `scrollIndicatorStyle(_:)` the glyphs it draws
/// them with, and `scrollIndicatorPlacement(_:)` where the vertical one stands.
///
/// A program reads what the view holds through `onScrollGeometryChange(for:of:action:)`.
public struct ScrollView<Content: View>: KindView, StatefulView, StyledView,
  _ScrollPortReporting
{
  package static var role: String { "scroll" }
  package static var cells: KindCells { .drawn }
  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("stick", \.followedEdge),
      KindProp("pinned", \.isPinned),
      KindProp("bar", \.bar),
      KindProp("spacing", \.spacing),
      KindProp("noun", \.countNoun),
      KindProp("axes", \.sidewaysAxes),
    ]
  }

  private let axes: Axis.Set
  private let offset: Binding<TerminalPosition>?
  private let content: Content
  /// The end kept in view while the content grows.
  private(set) var followedEdge: ScrollEdge?
  /// For a view that follows its end: whether the program has it do so now. With `nil` the
  /// surface decides.
  private(set) var isPinned: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  private var pinnedBinding: Binding<Bool>?
  /// The space between the children.
  private(set) var spacing: ScrollSpacing?
  /// What the counts are called.
  private(set) var countNoun: ScrollNoun?
  /// What records the rows of the children, kept by the node; `nil` in a value no node holds.
  package var viewState: ScrollColumnState?
  private var style = ScrollViewStyle.automatic
  /// When the environment asks the bar to show; `nil` where nothing asks.
  private(set) var bar: ScrollBar?
  /// The words of the environment the view sits in.
  private var wording = Wording()
  /// The most rows the environment's maximum height allows; `nil` where it sets none.
  private var mostRows: Int?
  /// Whether the environment sets a maximum height, a fraction included.
  private var isLimited = false

  /// The look the scroll box is sent as, `nil` under no style.
  var variant: ScrollVariant? {
    switch style.look {
    case .automatic: nil
    case .bar: .bar
    case .fade: .fade
    }
  }

  /// The axes of a view that scrolls sideways; `nil` for one that scrolls rows only.
  var sidewaysAxes: ScrollAxes? {
    guard axes.contains(.horizontal) else {
      return nil
    }
    return axes.contains(.vertical) ? .both : .horizontal
  }

  /// Where the view keeps its place, which only one that follows its end does.
  private var pin: ScrollPin? {
    guard followedEdge == .end else {
      return nil
    }
    return isPinned == false ? .start : .end
  }

  public var body: some View {
    let gap = spacing?.cells ?? 0
    let viewport = ScrollViewport(
      axes, offset: offset,
      pane: ScrollPane(
        fades: variant == .fade, follows: followedEdge == .end, noun: countNoun,
        mostRows: mostRows, isLimited: isLimited, wording: wording),
      keepingPlaceIn: ScrollColumn(
        content: Slot(FieldRows(content, gap: gap)), gap: gap, scrollPin: pin,
        state: viewState ?? ScrollColumnState()))
    // The writer stands whether or not a pin is bound, so binding one keeps the identity,
    // and with it the offset and the state, of what is under it.
    return ScrollPinWriter(isPinned: pinnedBinding, content: viewport)
  }

  /// A view that scrolls `content` along `axes`, moving `offset` when given one.
  public init(
    _ axes: Axis.Set = .vertical,
    offset: Binding<TerminalPosition>? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.axes = axes
    self.offset = offset
    self.content = content()
  }

  /// A view that scrolls `content` along `axes` with a named space between the children,
  /// moving `offset` when given one.
  ///
  /// The children stand one under the other whichever axes the view scrolls, so `spacing`
  /// takes its rows, not its columns.
  public init(
    _ axes: Axis.Set = .vertical,
    offset: Binding<TerminalPosition>? = nil,
    spacing: Spacing,
    @ViewBuilder content: () -> Content
  ) {
    self.init(axes, offset: offset, content: content)
    self.spacing = .named(spacing)
  }

  /// A view that scrolls `content` along `axes` with `spacing` rows between the children,
  /// moving `offset` when given one.
  ///
  /// - Precondition: `spacing` is not negative.
  public init(
    _ axes: Axis.Set = .vertical,
    offset: Binding<TerminalPosition>? = nil,
    spacing: Int,
    @ViewBuilder content: () -> Content
  ) {
    precondition(spacing >= 0, "Scroll view spacing must be nonnegative.")
    self.init(axes, offset: offset, content: content)
    self.spacing = .rows(spacing)
  }

  package func makeViewState() -> ScrollColumnState? {
    ScrollColumnState()
  }

  /// This view opened at its end and following it: the last row stays in sight as content
  /// comes in, until the reader scrolls away.
  ///
  /// From then on the rows in sight stay where they are, and a button at the end of the last
  /// row counts the children that came in below. A press on it, End, or any other move to the
  /// last row follows again:
  ///
  /// ```swift
  /// ScrollView {
  ///   ForEach(log) { line in Text(line.text) }
  /// }
  /// .followsEnd()
  /// .noun("line")
  /// ```
  ///
  /// The children need identities of their own for the rows to stay while old ones are
  /// dropped. To read or set whether the view follows, give it a binding with
  /// ``followsEnd(_:)``. Only rows are followed: a view that scrolls only sideways ignores
  /// this.
  public func followsEnd() -> Self {
    var view = self
    view.followedEdge = .end
    view.isPinned = nil
    view.pinnedBinding = nil
    return view
  }

  /// This view following its end, with a binding that says whether it does and turns it on
  /// and off.
  ///
  /// The view writes false when the reader scrolls away and true when they return to the end.
  /// A program sets it to true to go to the end and follow it, and to false to stop where
  /// the view stands. A view that opens on false opens at its start; content that all fits
  /// is at its end already, so the view then writes true and follows what comes.
  ///
  /// The view moves when the value changes, so a constant binding only says where the view
  /// opens: `.followsEnd(.constant(false))` opens at the start, and follows once the reader
  /// reaches the end.
  ///
  /// A view that follows doesn't write its `offset` binding as content comes in. Writing the
  /// offset the binding already holds moves nothing.
  ///
  /// Only rows are followed: a view that scrolls only sideways ignores this.
  public func followsEnd(_ isFollowing: Binding<Bool>) -> Self {
    var view = self
    view.followedEdge = .end
    view.isPinned = isFollowing.wrappedValue
    view.pinnedBinding = isFollowing.isConstant ? nil : isFollowing
    return view
  }

  /// This view calling its children `singular` where it counts them, made plural with an `s`,
  /// as in "4 more lines" for `"line"`.
  public func noun(_ singular: String) -> Self {
    setting(\.countNoun, .regular(singular))
  }

  /// This view calling its children `singular` where it counts one and `plural` where it
  /// counts more, as in "4 more entries" for `"entry"` and `"entries"`.
  public func noun(_ singular: String, plural: String) -> Self {
    setting(\.countNoun, .irregular(singular: singular, plural: plural))
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.scrollViewStyle
    bar = environment.askedScrollIndicatorVisibility.flatMap(ScrollBar.init)
    wording = environment.wording
    let maxHeight = environment.commonProps.maxHeight
    mostRows = maxHeight?.cells(of: nil)
    isLimited = maxHeight != nil
  }
}

extension ScrollBar {
  /// What a host is told of `visibility`; `nil` for one that draws no indicator, which the
  /// reference cannot spell.
  fileprivate init?(_ visibility: ScrollIndicatorVisibility) {
    switch visibility {
    case .automatic: self = .auto
    case .visible: self = .always
    default: return nil
    }
  }
}

/// The axes of a scroll view that scrolls sideways, as its description names them.
enum ScrollAxes: NamedOption {
  case both
  case horizontal
}

/// Writes whether the scroll view it holds follows its end to the program's binding.
private struct ScrollPinWriter<Content: View>: _ScrollPortObserver {
  typealias Body = Never

  let isPinned: Binding<Bool>?
  let content: Content

  var observesPorts: Bool { isPinned != nil }

  func observe(from old: ScrollPort?, to new: ScrollPort) -> Bool {
    guard let isPinned, let anchor = new.anchor, anchor.pin != nil,
      isPinned.wrappedValue != anchor.isFollowing
    else {
      return false
    }
    isPinned.wrappedValue = anchor.isFollowing
    return true
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    visit(
      _ViewChild(
        slot: .body, view: content, environment: environment,
        environmentOverrides: environmentOverrides))
  }
}

extension ScrollPinWriter: _SpreadableView {
  package static var _heldType: _HeldType { .type(Content.self) }

  package func _held(in environment: EnvironmentValues) -> (any View)? {
    content
  }

  package func _spread(over row: some View) -> any View {
    ScrollPinWriter<_>(isPinned: isPinned, content: row)
  }
}
