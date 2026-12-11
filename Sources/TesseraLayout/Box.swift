import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Blank cells that cut a gap in the ring for the title to sit in.
private struct _BoxGap: Equatable, LeafView {
  typealias Body = Never

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: 1)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    region.write(
      String(repeating: " ", count: max(region.bounds.size.columns, 0)),
      at: TerminalPosition(column: 0, row: 0),
      style: environment.defaultStyle
    )
  }
}

/// The cells a title takes from the top edge: the corners and a rule cell on each side, and
/// the space between each end of the title and the rest of the ring.
private let _boxTitleChrome = 6

private let emptyRect = Rect(column: 0, row: 0, columns: 0, rows: 0)

/// Lays out a box's four children, in the order its body lists them: the ring, the gap in
/// the ring, the content, and the title.
private struct _BoxLayout: Equatable, Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard subviews.count == 4 else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let content = subviews[2].sizeThatFits(
      ProposedSize(
        width: proposal.width.map { max($0 - 4, 0) },
        height: proposal.height.map { max($0 - 2, 0) }
      )
    )
    let title = subviews[3].sizeThatFits(
      ProposedSize(width: proposal.width.map { max($0 - _boxTitleChrome, 0) }, height: 1)
    ).columns
    return TerminalSize(
      columns: _ringExtent(
        proposal: proposal.width,
        ideal: max(content.columns + 4, title > 0 ? title + _boxTitleChrome : 0)
      ),
      rows: _ringExtent(proposal: proposal.height, ideal: content.rows + 2)
    )
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard subviews.count == 4 else {
      return
    }
    let columns = bounds.size.columns
    let rows = bounds.size.rows
    let origin = bounds.origin
    subviews[0].place(
      at: origin,
      proposal: ProposedSize(width: columns, height: rows)
    )
    let interior = Rect(
      column: origin.column + 2,
      row: origin.row + 1,
      columns: max(columns - 4, 0),
      rows: max(rows - 2, 0)
    )
    subviews[2].place(
      at: interior.origin,
      proposal: ProposedSize(width: interior.size.columns, height: interior.size.rows),
      clip: interior
    )
    let titleRun = columns - _boxTitleChrome
    let width =
      rows >= 2 && titleRun >= 1
      ? min(
        subviews[3].sizeThatFits(ProposedSize(width: titleRun, height: 1)).columns,
        titleRun)
      : 0
    guard width > 0 else {
      for subview in [subviews[1], subviews[3]] {
        subview.place(
          at: origin, proposal: ProposedSize(width: 0, height: 0), clip: emptyRect)
      }
      return
    }
    subviews[1].place(
      at: TerminalPosition(column: origin.column + 2, row: origin.row),
      proposal: ProposedSize(width: width + 2, height: 1)
    )
    let clip = Rect(column: origin.column + 3, row: origin.row, columns: width, rows: 1)
    subviews[3].place(
      at: clip.origin,
      proposal: ProposedSize(width: width, height: 1),
      clip: clip
    )
  }
}

/// A ring around one child, with a column of padding inside each side and an optional title
/// on the top edge.
///
/// The title is a view, proposed one row and the top edge's free run: the box's width less
/// six cells. It draws from the third column at its measured width, on one line and
/// tail-truncated, over a bold `primary` base style that the title's own styling overrides.
/// A title that measures zero cells wide leaves the top edge unbroken, and one that has no
/// room (a box narrower than seven cells or shorter than two rows) is dropped. A box with
/// several children stacks them top to bottom.
public struct Box<Title: View, Content: View>: View {
  private let border: BorderStyle
  private let content: Content
  private let title: Title

  public var body: some View {
    let layout = _BoxLayout()
    return layout {
      _BorderRing(style: border)
      _BoxGap()
      VStack(alignment: .leading, spacing: 0) {
        content
      }
      EnvironmentReader { environment in
        title
          .lineLimit(1)
          .truncationMode(.tail)
          .bold()
          .style(environment.styleRoles[.primary])
      }
    }
  }

  /// Creates a box around `content` with a view for a title.
  public init(
    border: BorderStyle = .rounded,
    @ViewBuilder content: () -> Content,
    @ViewBuilder title: () -> Title
  ) {
    self.init(border: border, content: content(), titleView: title())
  }

  fileprivate init(border: BorderStyle, content: Content, titleView: Title) {
    self.border = border
    self.content = content
    title = titleView
  }
}

extension Box where Title == Text {
  /// Creates a box around `content` with a text title.
  public init(
    title: String,
    border: BorderStyle = .rounded,
    @ViewBuilder content: () -> Content
  ) {
    self.init(border: border, content: content(), titleView: Text(title))
  }
}

extension Box where Title == EmptyView {
  /// Creates a box around `content` with no title.
  public init(
    border: BorderStyle = .rounded,
    @ViewBuilder content: () -> Content
  ) {
    self.init(border: border, content: content(), titleView: EmptyView())
  }
}
