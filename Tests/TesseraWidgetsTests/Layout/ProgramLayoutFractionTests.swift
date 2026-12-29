import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@testable @_spi(Kinds) import TesseraWidgets

/// A program's layout: its subviews side by side in one row or down one column, each offered
/// what `offer` makes of the length along `axis`. Every offer is a new `ProposedSize`.
private struct Offering: Layout {
  /// What the layout works its offers out from when it places: its bounds, or the proposal.
  enum Placing: CaseIterable, Sendable {
    case bounds
    case proposal
  }

  /// The ideal size a layout may ask for beside its real offer.
  enum Probe: CaseIterable, Sendable {
    case none
    case before
    case after
  }

  var placing = Placing.bounds
  var axis = Axis.vertical
  var kept = 0
  var probe = Probe.none
  var runs: Runs?
  var offer: @Sendable (Int) -> Int

  private func offered(_ width: Int?, _ height: Int?) -> ProposedSize {
    axis == .vertical
      ? ProposedSize(width: width, height: height.map(offer))
      : ProposedSize(width: width.map(offer), height: height)
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    runs?.count += 1
    let sizes = subviews.map { subview in
      if probe == .before {
        _ = subview.sizeThatFits(.unspecified)
      }
      let size = subview.sizeThatFits(offered(proposal.width, proposal.height))
      if probe == .after {
        _ = subview.sizeThatFits(.unspecified)
      }
      return size
    }
    let columns = sizes.map(\.columns)
    let rows = sizes.map(\.rows)
    return axis == .vertical
      ? TerminalSize(columns: columns.max() ?? 0, rows: rows.reduce(kept, +))
      : TerminalSize(columns: columns.reduce(kept, +), rows: rows.max() ?? 0)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let offer =
      placing == .bounds
      ? offered(bounds.size.columns, bounds.size.rows)
      : offered(proposal.width, proposal.height)
    var origin = bounds.origin
    for subview in subviews {
      let size = subview.sizeThatFits(offer)
      subview.place(at: origin, proposal: offer)
      origin =
        axis == .vertical
        ? TerminalPosition(column: origin.column, row: origin.row + size.rows)
        : TerminalPosition(column: origin.column + size.columns, row: origin.row)
    }
  }
}

/// How often a layout was measured.
private final class Runs: @unchecked Sendable {
  var count = 0
}

/// A program's layout that copies the size it is offered and changes the copy.
private struct Copying: Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    var offer = proposal
    offer.height = offer.height.map { max($0 - 2, 0) }
    let size = subviews[0].sizeThatFits(offer)
    return TerminalSize(columns: size.columns, rows: size.rows + 2)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    var offer = proposal
    offer.height = max(bounds.size.rows - 2, 0)
    subviews[0].place(at: bounds.origin, proposal: offer)
  }
}

/// A program's layout that gives its subview the size it asks for with none offered, below a
/// row it keeps.
private struct Asking: Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let size = subviews[0].sizeThatFits(ProposedSize(width: proposal.width, height: nil))
    return TerminalSize(columns: size.columns, rows: size.rows + 1)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let size = subviews[0].sizeThatFits(
      ProposedSize(width: bounds.size.columns, height: nil))
    subviews[0].place(
      at: TerminalPosition(column: bounds.origin.column, row: bounds.origin.row + 1),
      proposal: ProposedSize(width: size.columns, height: size.rows))
  }
}

/// A program's layout that measures its first subview alone, and places each in all it has.
private struct MeasuringFirst: Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    _ = subviews.first?.sizeThatFits(ProposedSize(width: proposal.width, height: 4))
    return TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    for subview in subviews.dropFirst() {
      subview.place(
        at: bounds.origin,
        proposal: ProposedSize(width: bounds.size.columns, height: bounds.size.rows))
    }
  }
}

private var long: some View {
  TextRows((1...80).map { "n\($0)" }.joined(separator: "\n"))
}

private var half: some View {
  long.frame(maxHeight: .fraction(0.5))
}

private func numbered(_ text: String) -> Int {
  text.split(separator: "\n").count { $0.contains(#/n\d/#) }
}

/// The rows of `long` that `view` shows on a screen `rows` high.
@MainActor
private func shown(_ view: some View, rows: Int = 20) -> Int {
  numbered(drawnText(view, columns: 20, rows: rows))
}

@MainActor
@Suite
struct `A fraction in a program's layout is of its share of the whole room` {
  /// `layout` holding a half, alone, in each container that keeps nothing, and in a column.
  private func expectShown(
    _ layout: Offering, alone: Int, inColumns: [Int],
    _ location: SourceLocation = #_sourceLocation
  ) {
    for placing in Offering.Placing.allCases {
      var layout = layout
      layout.placing = placing
      let view = layout { half }
      #expect(shown(view) == alone, "\(placing)", sourceLocation: location)
      #expect(shown(ZStack { view }) == alone, "\(placing)", sourceLocation: location)
      #expect(shown(HStack { view }) == alone, "\(placing)", sourceLocation: location)
      #expect(shown(view.padding(0)) == alone, "\(placing)", sourceLocation: location)
      let columns = [20, 30, 40].map { rows in
        shown(
          VStack {
            view
            Text("a")
          }, rows: rows)
      }
      #expect(columns == inColumns, "\(placing)", sourceLocation: location)
    }
  }

  @Test
  func `in one that keeps two rows`() {
    expectShown(
      Offering(kept: 2) { max($0 - 2, 0) }, alone: 9, inColumns: [9, 14, 19])
  }

  @Test
  func `in one that offers more than it has`() {
    expectShown(Offering { $0 + 10 }, alone: 15, inColumns: [15, 20, 25])
  }

  @Test
  func `in one that offers a fixed size`() {
    expectShown(Offering { _ in 6 }, alone: 3, inColumns: [3, 3, 3])
  }

  @Test
  func `in one that splits its width between two`() {
    let wide = Text(String(repeating: "x", count: 80)).lineLimit(1)
      .frame(maxWidth: .fraction(0.5))
    func columns(_ view: some View) -> Int {
      drawnText(view, columns: 20, rows: 3).count { $0 == "x" || $0 == "…" }
    }
    for placing in Offering.Placing.allCases {
      let view = Offering(placing: placing, axis: .horizontal) { $0 / 2 } {
        wide
        wide
      }
      #expect(columns(view) == 10)
      #expect(columns(ZStack { view }) == 10)
      #expect(columns(VStack { view }) == 10)
      #expect(
        columns(
          HStack {
            view
            Text("a")
          }) == 10)
    }
  }

  @Test
  func `in one that changes a copy of its offer`() {
    let view = Copying { half }
    #expect(shown(view) == 9)
    #expect(shown(ZStack { view }) == 9)
    #expect(
      shown(
        VStack {
          view
          Text("a")
        }) == 9)
  }

  @Test
  func `in one that offers it no height is of the whole room`() {
    let view = Asking { half }
    #expect(shown(view) == 10)
    #expect(shown(ZStack { view }) == 10)
    #expect(
      shown(
        VStack {
          view
          Text("a")
        }) == 10)
    #expect(shown(ScrollView { view }) == 19)
  }

  @Test(arguments: Offering.Probe.allCases)
  fileprivate func `in one that asks for the ideal size too`(probe: Offering.Probe) {
    let layout = Offering(kept: 2, probe: probe) { max($0 - 2, 0) }
    #expect(shown(layout { half }) == 9)
    #expect(shown(ZStack { layout { half } }) == 9)
  }

  @Test
  func `in one that measures another subview only`() {
    let view = MeasuringFirst {
      Text("a")
      half
    }
    #expect(shown(view) == 10)
    #expect(shown(ZStack { view }) == 10)
  }

  @Test
  func `after a resize, and when a subview comes or goes`() {
    let shows = Shows()
    let graph = ViewGraph(
      root: {
        VStack {
          Offering(kept: 2) { max($0 - 2, 0) } { Parts(shows: shows) }
        }
      }, size: TerminalSize(columns: 20, rows: 20))
    func rows(_ rows: Int) -> Int {
      graph.resize(to: TerminalSize(columns: 20, rows: rows))
      return numbered(drawnText(of: graph, columns: 20, rows: rows))
    }
    func show(quarter: Bool, half: Bool) {
      shows.quarter = quarter
      shows.half = half
      graph.update()
    }
    #expect([rows(20), rows(40), rows(20), rows(42)] == [9, 19, 9, 20])
    show(quarter: true, half: false)
    #expect(rows(42) == 10)
    show(quarter: true, half: true)
    #expect(rows(42) == 30)
    show(quarter: false, half: true)
    #expect(rows(42) == 20)
  }

  @Test
  func `layouts in each other are measured a set number of times each`() {
    /// `depth` layouts in each other, each keeping a row, around `content`.
    func nested(_ depth: Int, _ runs: Runs, _ content: AnyView) -> AnyView {
      (0..<depth).reduce(content) { view, _ in
        AnyView(Offering(kept: 1, runs: runs) { max($0 - 1, 0) } { view })
      }
    }
    func cost(_ depth: Int, _ content: some View) -> [Int] {
      let runs = Runs()
      let view = VStack {
        nested(depth, runs, AnyView(content))
        Text("a")
      }
      let graph = ViewGraph(root: { view }, size: TerminalSize(columns: 20, rows: 40))
      graph.layoutIfNeeded()
      return [graph.statistics.measurements, runs.count]
    }
    let (one, two, nine) = (cost(1, half), cost(2, half), cost(9, half))
    for index in one.indices {
      #expect(nine[index] - one[index] == 8 * (two[index] - one[index]))
    }
  }
}

/// Which subviews ``Parts`` holds.
@Observable
private final class Shows {
  var quarter = false
  var half = true
}

private struct Parts: View {
  let shows: Shows

  var body: some View {
    if shows.quarter {
      long.frame(maxHeight: .fraction(0.25))
    }
    if shows.half {
      half
    }
  }
}
