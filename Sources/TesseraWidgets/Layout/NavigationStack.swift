import TesseraCore
import TesseraLayout
import TesseraTerminalCore

/// A stack of screens from a path the program holds, one shown at a time, or the top two
/// side by side.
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
/// Each screen keeps its focus. A pushed screen that covers the one under it gets its
/// default focus, whether focus was on that screen or on a view outside the stack; a
/// screen with nothing to focus leaves a view outside the stack to take it. Going back
/// gives focus to the view that had it last on that screen, such as the control that
/// opened the next one, or to the screen's default when that view is gone, which includes
/// a view of a stack on the screen whose own path changed meanwhile. While the screen
/// with focus stays in sight, as beside the top one, focus stays where it is.
///
/// A covered screen stays in the tree with its state, draws nothing, takes no room and
/// gets no events; a layer it leaves open, such as a dialog, waits with it and comes back
/// at its own default focus. A screen that leaves the path is removed with its state. Screens are
/// matched by their place in the path and their element, so an element that stands twice
/// has two screens, and changing the last element makes a new screen and leaves those
/// under it as they were.
///
/// While a screen is covered, Esc is "back": it removes the last element through the
/// binding. A view on the screen that uses Esc takes it first: a kind or a button that
/// declares it, or a `keyBinding` around the focused view. The stack draws no title bar
/// and no Back button; a screen puts its own where it has room.
///
/// The stack fills the room it is offered. A screen made of several views stacks them top
/// to bottom.
public struct NavigationStack<Element: Hashable, Root: View, Destination: View>: View,
  _ScreenStackView
{
  private let path: Binding<[Element]>
  private let root: Root
  private let destination: (Element) -> Destination
  private var besideWidth: Int?

  public var body: some View {
    EnvironmentReader { environment in
      screens(besideWidth: environment.isScreenStackNarrow ? nil : besideWidth)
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

  package func _isNarrow(columns: Int) -> Bool {
    besideWidth.map { columns - ScreensLayout.gap <= $0 } ?? false
  }

  /// Shows the top screen beside the one under it, while the path holds an element.
  ///
  /// The top screen takes the trailing `width` columns and is as tall as its content, held
  /// to the stack's height; the one under it takes the rest, two columns short of the top
  /// one. Neither covers the other. Every screen keeps its place in the tree, so its focus
  /// and its state survive a change between one screen and two.
  ///
  /// A stack too narrow to leave the one under it a column shows the top screen alone,
  /// covering the others.
  ///
  /// - Parameter width: The top screen's width; `nil`, and zero or less, shows it alone.
  public func topScreenBeside(width: Int?) -> Self {
    var stack = self
    stack.besideWidth = width.flatMap { $0 > 0 ? $0 : nil }
    return stack
  }

  private func screens(besideWidth: Int?) -> some View {
    let elements = path.wrappedValue
    // The root's depth is -1.
    let top = elements.indices.last ?? -1
    let lowestShown = besideWidth == nil || top < 0 ? top : top - 1
    let isRootCovered = lowestShown > -1
    return ScreensLayout(besideWidth: besideWidth) {
      Screen(isCovered: isRootCovered) { root }
      ForEach(
        elements.indices.lazy.map { ScreenID(depth: $0, element: elements[$0]) },
        id: \.self
      ) { screen in
        Screen(isCovered: screen.depth < lowestShown) { destination(screen.element) }
      }
    }
    .keyBinding("esc", label: "back", priority: 4.5, isEnabled: isRootCovered) {
      _ = path.wrappedValue.popLast()
    }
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

/// Gives every screen the whole of the room offered, a hidden one taking none of it; or,
/// with a width, puts the last screen beside the one before it. With no offer along an
/// axis, the stack is as large as what it shows.
private struct ScreensLayout: Equatable, Layout {
  static let gap = 2

  /// The last screen's columns beside the one before it; `nil` gives each the whole room.
  var besideWidth: Int?

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    if let columns = proposal.width, let rows = proposal.height {
      return TerminalSize(columns: columns, rows: rows)
    }
    var columns = 0
    var rows = 0
    if let besideWidth, subviews.count > 1 {
      let main = subviews[subviews.count - 2].sizeThatFits(
        ProposedSize(
          width: proposal.width.map { max($0 - besideWidth - Self.gap, 0) },
          height: proposal.height))
      let top = subviews[subviews.count - 1].sizeThatFits(
        ProposedSize(width: besideWidth, height: nil))
      // At least a column of the screen under, or a stack sized by it would be narrow.
      columns = max(main.columns, 1) + Self.gap + besideWidth
      rows = max(main.rows, top.rows)
    } else {
      for subview in subviews {
        let screen = subview.sizeThatFits(proposal)
        columns = max(columns, screen.columns)
        rows = max(rows, screen.rows)
      }
    }
    return TerminalSize(
      columns: proposal.width ?? columns, rows: proposal.height ?? rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let size = bounds.size
    let room = ProposedSize(width: size.columns, height: size.rows)
    guard let besideWidth, subviews.count > 1 else {
      for subview in subviews {
        subview.place(at: bounds.origin, proposal: room)
      }
      return
    }
    // The screens under the two shown are hidden, and take no room wherever they stand.
    for subview in subviews.dropLast(2) {
      subview.place(at: bounds.origin, proposal: room)
    }
    // A narrow stack is laid out once before it is built to show one screen.
    subviews[subviews.count - 2].place(
      at: bounds.origin,
      proposal: ProposedSize(
        width: max(size.columns - besideWidth - Self.gap, 0), height: size.rows))
    let top = subviews[subviews.count - 1]
    let rows = min(
      top.sizeThatFits(ProposedSize(width: besideWidth, height: nil)).rows, size.rows)
    top.place(
      at: TerminalPosition(
        column: bounds.origin.column + size.columns - besideWidth, row: bounds.origin.row),
      proposal: ProposedSize(width: besideWidth, height: rows))
  }
}
