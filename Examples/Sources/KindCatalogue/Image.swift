import Tessera
@_spi(Kinds) import TesseraWidgets

extension DataPage {
  /// Three pictures of harbors by name: the chosen one is shown under the list, and
  /// Enter or a click on it shows it fullscreen: alone, as large as the window allows.
  @MainActor
  package final class DrivenImage: @MainActor Application {
    private var shown = Harbor.gullQuay
    private var isLarge = false
    package private(set) var isFinished = false

    package var body: some View {
      DemoFrame("Pictures", goal: "three harbors at night", quit: finish) {
        VStack(alignment: .leading, spacing: 0) {
          if isLarge {
            large
          } else {
            browser
          }
        }
        .pictures(Harbor.pictures)
      }
    }

    private var browser: some View {
      VStack(alignment: .leading, spacing: 0) {
        Card("Harbors") { harbors }.inset()
        FillingCard(shown.name) { captioned(picture.onClick { self.isLarge = true }) }
      }
      .keyBinding("enter", label: "fullscreen") { self.isLarge = true }
    }

    private var large: some View {
      captioned(picture)
        .keyBinding("esc", label: "close") { self.isLarge = false }
    }

    private var harbors: some View {
      List(selection: shown.rawValue) {
        ForEach(Harbor.listed, id: \.self) { harbor in
          Item(harbor.name).detail(harbor.moment).id(harbor.rawValue)
        }
      }
      .onSelect { self.shown = Harbor(rawValue: $0) ?? self.shown }
      .prefersDefaultFocus()
      .tabStopName("harbors")
    }

    private var picture: Image<EmptyView> {
      Image(blob: shown.rawValue, alt: shown.description)
    }

    package init() {}

    package func apply(_ event: InputEvent) {}

    private func finish() {
      isFinished = true
    }

    /// `picture` as large as the room allows, with the line that names it under it.
    private func captioned(_ picture: some View) -> some View {
      Captioned {
        picture
        Text(shown.caption).lineLimit(1)
      }
    }
  }
}

/// The picture of `harbor` as large as the room allows, with the line that names it under it.
///
/// The view around it hands over ``Harbor/pictures`` with `pictures(_:)`.
package struct HarborPicture: View {
  private let harbor: Harbor

  package var body: some View {
    Captioned {
      Image(blob: harbor.rawValue, alt: harbor.description)
      Text(harbor.caption).lineLimit(1)
    }
  }

  package init(_ harbor: Harbor) {
    self.harbor = harbor
  }
}

/// A picture and the line under it, in the middle of the room offered. The picture, twice as
/// wide as it is high, gets the largest such box that leaves the line its row.
///
/// An image keeps the columns it is offered and draws from their left edge, so the columns it
/// is offered here are the ones its picture will cover: four to a row, as a cell is two
/// pixels high and one wide.
private struct Captioned: Layout {
  private func box(in bounds: TerminalSize) -> TerminalSize {
    let width = max(min(bounds.columns, (bounds.rows - 1) * 4), 0)
    return TerminalSize(
      columns: width, rows: max(min((width + 2) / 4, bounds.rows - 1), 0))
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let columns = proposal.width ?? 0
    return TerminalSize(columns: columns, rows: proposal.height ?? columns / 4 + 1)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let picture = box(in: bounds.size)
    let top = bounds.origin.row + max(bounds.size.rows - picture.rows - 1, 0) / 2
    var row = top
    for (index, subview) in subviews.enumerated() {
      // The line comes after the picture, and takes the columns its own words need.
      let offered = ProposedSize(width: bounds.size.columns, height: 1)
      let size = index == 0 ? picture : subview.sizeThatFits(offered)
      let origin = TerminalPosition(
        column: bounds.origin.column + (bounds.size.columns - size.columns) / 2, row: row)
      subview.place(
        at: origin, proposal: ProposedSize(width: size.columns, height: size.rows))
      row += size.rows
    }
  }
}
