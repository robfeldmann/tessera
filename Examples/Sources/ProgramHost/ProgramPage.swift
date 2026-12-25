import ReplayBench
import TernWire
@_spi(Kinds) import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

/// What the host's terminal shows: the program's surface, or its plain output, over a row of
/// the host's own.
@MainActor
struct ProgramPage: @MainActor View, @MainActor Equatable {
  /// What changes the page. The views of a surface are built only when it does.
  struct Content: Equatable {
    /// The session's revision, which stands for the surface and the log.
    var revision = 0
    /// The first row of the main region in sight; `nil` follows its end.
    var top: Int?
    /// The size of the terminal.
    var size = TerminalSize(columns: 80, rows: 24)
    /// What the host's row says of the program.
    var status = ""
    /// Whether the program was asked to stop.
    var isStopping = false
  }

  let content: Content
  let command: String
  let surface: Surface?
  let log: [String]
  let scroll: ScrollMemo
  let stop: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      pane
        .inert()
        .frame(width: content.size.columns, height: max(content.size.rows - 1, 0))
      HStack(spacing: 1) {
        Text(command).lineLimit(1)
        Spacer(minLength: 1)
        Text(content.status).lineLimit(1)
        Button(content.isStopping ? "Kill" : "Stop", action: stop)
      }
    }
  }

  @ViewBuilder private var pane: some View {
    if let surface {
      let decoder = decoder(for: surface.document)
      PaneLayout {
        FollowingLayout(top: content.top, fills: surface.mode == .screen, scroll: scroll)
        {
          region("main", of: surface, by: decoder)
        }
        region("dock", of: surface, by: decoder)
        region("layer", of: surface, by: decoder)
      }
    } else {
      VStack(alignment: .leading, spacing: 0) {
        ForEach(Array(log.enumerated()), id: \.offset) { line in
          Text(line.element.isEmpty ? " " : line.element).lineLimit(1)
        }
      }
    }
  }

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.content == rhs.content
  }

  /// A decoder that gives `document`'s cards the names they are placed by, and draws the
  /// caret in the field that has it.
  private func decoder(for document: Document) -> WireDecoder {
    let anchors = document.anchorIDs
    let field = document.caretID
    return WireDecoder { node, view in
      var view = view
      if node.id == field { view = AnyView(view.kindLooksFocused()) }
      if anchors.contains(node.id) { view = AnyView(view.overlayAnchor(node.id)) }
      return view
    }
  }

  private func region(
    _ id: String, of surface: Surface, by decoder: WireDecoder
  ) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(surface.document.regions.filter { $0.id == id }, id: \.id) {
        decoder.view(for: $0)
      }
    }
  }
}

/// How far the main region reaches beyond its place, as its layout found it, for the wheel to
/// scroll by.
@MainActor
final class ScrollMemo {
  var overflow = 0
}

/// The regions of a surface: the main one, the dock under it at the bottom, and the layers
/// over both.
private struct PaneLayout: Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 80, rows: proposal.height ?? 24)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard subviews.count == 3 else {
      return
    }
    let columns = bounds.size.columns
    let dockRows = min(
      subviews[1].sizeThatFits(ProposedSize(width: columns, height: nil)).rows,
      bounds.size.rows)
    let mainRows = bounds.size.rows - dockRows
    subviews[0].place(
      at: bounds.origin, proposal: ProposedSize(width: columns, height: mainRows))
    subviews[1].place(
      at: TerminalPosition(
        column: bounds.origin.column, row: bounds.origin.row + mainRows),
      proposal: ProposedSize(width: columns, height: dockRows))
    subviews[2].place(
      at: bounds.origin, proposal: ProposedSize(width: columns, height: bounds.size.rows))
  }
}

/// A place for content that can be taller than it, showing the content's end or the rows from
/// `top` on.
private struct FollowingLayout: Layout {
  let top: Int?
  /// Whether content that is shorter is offered the whole height.
  let fills: Bool
  let scroll: ScrollMemo

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 80, rows: proposal.height ?? 24)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard let content = subviews.first else {
      return
    }
    let free = ProposedSize(width: bounds.size.columns, height: nil)
    let overflow = max(content.sizeThatFits(free).rows - bounds.size.rows, 0)
    MainActor.assumeIsolated { scroll.overflow = overflow }
    let first = min(top ?? overflow, overflow)
    content.place(
      at: TerminalPosition(
        column: bounds.origin.column, row: bounds.origin.row - first),
      proposal: overflow == 0 && fills
        ? ProposedSize(width: bounds.size.columns, height: bounds.size.rows) : free)
  }
}
