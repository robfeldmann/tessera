import TesseraCore
import TesseraLayout
import TesseraTerminalCore

/// A stack of screens, one shown at a time, from a path the program holds.
///
/// The root is shown while the path is empty, and otherwise the screen that `destination`
/// makes for the path's last element. The program shows a screen by appending an element,
/// and goes several screens deep at once by replacing the path:
///
/// ```swift
/// NavigationStack(path: Binding(get: { self.path }, set: { self.path = $0 })) {
///   self.settingsList
/// } destination: { page in
///   self.settingsPage(page)
/// }
/// ```
///
/// Each screen keeps its focus. A pushed screen gets its default focus, whether focus was
/// on the screen it covers or on a view outside the stack; a screen with nothing to focus
/// leaves a view outside the stack to take it. Going back gives focus to the view that had
/// it last on that screen, such as the control that opened the next one, or to the screen's
/// default when that view is gone, which includes a view of a stack on the screen whose own
/// path changed meanwhile.
///
/// A covered screen stays in the tree with its state, draws nothing, takes no room and
/// gets no events; a layer it leaves open, such as a dialog, waits with it and comes back
/// at its own default focus. A screen that leaves the path is removed with its state.
/// Screens are matched by their place in the path and their element, so an element that
/// stands twice has two screens, and changing the last element makes a new screen and
/// leaves those under it as they were.
///
/// While a screen is covered, Esc is "back": it removes the last element through the
/// binding. A view on the screen that uses Esc takes it first: a kind or a button that
/// declares it, or a `keyBinding` around the focused view. The stack draws no title bar
/// and no Back button; a screen puts its own where it has room.
///
/// The stack fills the room it is offered. A screen made of several views stacks them top
/// to bottom.
///
/// The stack never shows its top screen beside the one under it, however wide the window:
/// a program that wants that layout writes it itself, with `ViewThatFits` or its width. A
/// modifier for it could not be made to suit every program.
public struct NavigationStack<Element: Hashable, Root: View, Destination: View>: View,
  _ScreenStackView
{
  private let path: Binding<[Element]>
  private let root: Root
  private let destination: (Element) -> Destination

  public var body: some View {
    let elements = path.wrappedValue
    let top = elements.indices.last
    EnvironmentReader { environment in
      ScreensLayout {
        Screen(isCovered: top != nil) { root }
        ForEach(
          elements.indices.lazy.map { ScreenID(depth: $0, element: elements[$0]) },
          id: \.self
        ) { screen in
          Screen(isCovered: screen.depth != top) { destination(screen.element) }
        }
      }
      .keyBinding(
        "esc", label: environment.wording.legend.back, priority: 545,
        isEnabled: top != nil
      ) {
        _ = path.wrappedValue.popLast()
      }
    }
  }

  /// Creates a stack that shows the screens `path` names over `root`.
  ///
  /// - Parameters:
  ///   - path: The screens over the root, the top one last. Going back removes the last.
  ///   - root: The screen under every other, shown while `path` is empty.
  ///   - destination: The screen an element of `path` names.
  public init(
    path: Binding<[Element]>,
    @ViewBuilder root: () -> Root,
    @ViewBuilder destination: @escaping (Element) -> Destination
  ) {
    self.path = path
    self.root = root()
    self.destination = destination
  }
}

/// What tells one screen over the root from another.
private struct ScreenID<Element: Hashable>: CustomStringConvertible, Hashable {
  let depth: Int
  let element: Element

  /// Part of the identity of every view on the screen, so it names no type.
  var description: String {
    "\(depth):\(element)"
  }
}

/// The views of one screen, stacked from top to bottom, and hidden while another covers it.
private struct Screen<Content: View>: View, _ScreenView {
  let isCovered: Bool
  private let content: Content

  var body: some View {
    _Stacked { content }.hidden(isCovered)
  }

  init(isCovered: Bool, @ViewBuilder content: () -> Content) {
    self.isCovered = isCovered
    self.content = content()
  }
}

/// Gives every screen the whole of the room offered, its height to share out as a frame's
/// is; a hidden one takes none of it. With no offer along an axis, the stack is as large as
/// the screen it shows.
private struct ScreensLayout: Equatable, Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    if let columns = proposal.width, let rows = proposal.height {
      return TerminalSize(columns: columns, rows: rows)
    }
    var columns = 0
    var rows = 0
    for subview in subviews {
      let screen = subview.sizeThatFits(proposal)
      columns = max(columns, screen.columns)
      rows = max(rows, screen.rows)
    }
    return TerminalSize(
      columns: proposal.width ?? columns, rows: proposal.height ?? rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let room = ProposedSize(
      width: bounds.size.columns, height: bounds.size.rows,
      givenHeight: GivenHeight(rows: bounds.size.rows, by: .frame),
      base: proposal.fractionBase)
    for subview in subviews {
      subview.place(at: bounds.origin, proposal: room)
    }
  }
}
