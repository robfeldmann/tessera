import TesseraCore
import TesseraTerminalCore

/// A viewport over children that may not fit in it (`scroll`): the rest is reached by
/// scrolling instead of being cut off.
///
/// The children stand one under the other, and the box is as tall as they are, up to its
/// `frame(maxHeight:)` and the height it is offered. The wheel and the keys of a
/// ``ScrollView`` move it, and it takes no focus of its own. Its mark stands on the right
/// edge of the box or card around it, or in a column of its own where there is none;
/// `scrollIndicatorPlacement(_:)` says otherwise. A `Divider` or a `Spacer` among the
/// children follows their column, whatever stack the scroll is in.
///
/// With ``stick(_:)`` it follows its last row as children come in, until the user moves up.
/// From then on the rows in sight stay, and a pill at the end of the last row counts the
/// children that came in below. A press on it, End, or any move to the last row follows
/// again:
///
/// ```swift
/// Scroll {
///   ForEach(log) { line in Text(line.text) }
/// }
/// .stick(.end)
/// .noun("line")
/// ```
///
/// The children need identities of their own for the rows to stay while old ones are
/// dropped.
@_spi(Kinds) public struct Scroll<Content: View>: KindView, StatefulView, StyledView {
  package static var role: String { "scroll" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("stick", \.stick),
      KindProp("pinned", \.isPinned),
      KindProp("bar", \.bar),
      KindProp("spacing", \.spacing),
      KindProp("noun", \.noun),
    ]
  }

  /// The end kept in view while the content grows.
  public var stick: ScrollStick?
  /// For a view that sticks: whether it is keeping up with new content at its end. With
  /// `nil` the surface decides.
  public var isPinned: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// When the bar shows.
  public var bar: ScrollBar?
  /// The space between the children.
  public var spacing: Spacing?
  /// What the counts are called.
  public var noun: ScrollNoun?

  /// What notes the rows of the children, kept by the node; `nil` in a value no node holds.
  package var viewState: ScrollColumnNotes?

  private var style = ScrollStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()
  private var offset: Binding<TerminalPosition>?
  private var pinnedBinding: Binding<Bool>?
  private let content: Content

  /// The look the scroll box is sent as, `nil` under no style.
  package var variant: ScrollVariant? {
    switch style.look {
    case .automatic: nil
    case .bar: .bar
    case .fade: .fade
    }
  }

  /// Where the view keeps its place, which only a stuck one does.
  private var pin: ScrollPin? {
    guard stick == .end else {
      return nil
    }
    return isPinned == false ? .start : .end
  }

  public var body: some View {
    ScrollPinWriter(isPinned: pinnedBinding) {
      EnvironmentReader { environment in
        ScrollView(
          offset: offset,
          pane: ScrollPane(
            fades: variant == .fade, sticks: stick == .end, noun: noun,
            mostRows: environment.commonProps.maxHeight?.cells(of: nil),
            wording: environment.wording),
          keepingPlaceIn: ScrollColumn(
            content: Slot(FieldRows(content, spacing: spacing)),
            gap: (spacing ?? Spacing.none).cells(along: .vertical), scrollPin: pin,
            notes: viewState ?? ScrollColumnNotes()))
      }
    }
  }

  /// A scroll box of `content`, the surface's own gap apart.
  public init(@ViewBuilder content: () -> Content) {
    self.content = content()
  }

  /// A scroll box of `content`, `spacing` apart.
  public init(spacing: Spacing, @ViewBuilder content: () -> Content) {
    self.init(content: content)
    self.spacing = spacing
  }

  /// A scroll box of `content`, `spacing` apart, whose offset is `offset`: every move is
  /// written to it, and a value written to it moves the box.
  public init(
    offset: Binding<TerminalPosition>, spacing: Spacing? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.init(content: content)
    self.offset = offset
    self.spacing = spacing
  }

  package func makeViewState() -> ScrollColumnNotes? {
    ScrollColumnNotes()
  }

  /// This scroll box keeping `stick` in view while its content grows.
  public func stick(_ stick: ScrollStick) -> Self {
    setting(\.stick, stick)
  }

  /// Whether a stuck view opens at its end and follows it. A value that changes wins over
  /// whatever moved the view since.
  public func pinned(_ pinned: Bool) -> Self {
    setting(\.isPinned, pinned)
  }

  /// This view with `isPinned` bound: the program sets whether the view keeps up with its
  /// end, and the user's scrolling writes it back.
  public func pinned(_ isPinned: Binding<Bool>) -> Self {
    var scroll = pinned(isPinned.wrappedValue)
    scroll.pinnedBinding = isPinned
    return scroll
  }

  /// When the bar shows.
  public func bar(_ bar: ScrollBar) -> Self {
    setting(\.bar, bar)
  }

  /// The counts named `singular`, made plural with an `s`.
  public func noun(_ singular: String) -> Self {
    setting(\.noun, .regular(singular))
  }

  /// The counts named `singular` for one and `plural` for more.
  public func noun(_ singular: String, plural: String) -> Self {
    setting(\.noun, .irregular(singular: singular, plural: plural))
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.scrollStyle
    wording = environment.wording
  }
}

/// Writes whether the scroll view it holds follows its end to the program's binding.
private struct ScrollPinWriter<Content: View>: _ScrollPortObserver {
  typealias Body = Never

  let isPinned: Binding<Bool>?
  let content: Content

  init(isPinned: Binding<Bool>?, @ViewBuilder content: () -> Content) {
    self.isPinned = isPinned
    self.content = content()
  }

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
