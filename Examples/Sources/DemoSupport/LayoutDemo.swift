import Tessera
import TesseraHarness

/// `layout`: what rows and columns do with the room they have, on a packed lunch.
///
/// The head shows the settings. `g` takes the next gap between the compartments, `a` the next
/// way to line up the ones of a row, which differ in height, and `j` the next way to spread a
/// row that has room left: the sauces, or the pickles in a box too small for sauces. `<` and
/// `>`, or the left and right arrows, make the box narrower and wider: the rice takes two
/// columns for each one the salmon takes, the egg keeps its width, and the pickles go on to
/// another line. In a narrow box the compartments of a row are equally high, so `a` does nothing
/// and is dimmed.
///
/// `space` packs one more thing, `e` eats the last one packed, and `p` moves the plum to the
/// next of nine places on the rice. `=` puts everything back, and `q` quits.
final class LayoutDemo: Demo {
  private enum Gap: String, CaseIterable {
    case none
    case xs
    case sm
    case md

    var value: Spacing {
      switch self {
      case .none: .none
      case .xs: .xs
      case .sm: .sm
      case .md: .md
      }
    }
  }

  private enum Align: String, CaseIterable {
    case start
    case center
    case end
    case stretch

    var value: VerticalAlignment {
      switch self {
      case .start, .stretch: .top
      case .center: .center
      case .end: .bottom
      }
    }
  }

  private enum Justify: String, CaseIterable {
    case start
    case between
    case end

    /// Where the room goes, `nil` for after the last one, as in any row.
    var value: Justification? {
      switch self {
      case .start: nil
      case .between: .between
      case .end: .end
      }
    }
  }

  /// How much of the lunch a screen has room for.
  private enum Box {
    /// Every compartment, the chopsticks, and the sauces.
    case whole
    /// Every compartment.
    case low
    /// The pickles without a box of their own, and the cake among them.
    case open
    /// The same with no egg and no heading, for a narrow screen.
    case small
    /// The same with a row less in the compartments, for a third line of pickles.
    case tiny

    var isNarrow: Bool { self == .small || self == .tiny }

    var riceRows: Int {
      switch self {
      case .whole: 5
      case .low, .open: 3
      case .small: 2
      case .tiny: 1
      }
    }

    var salmon: String {
      switch self {
      case .whole, .low: "Grilled, with lemon and dill"
      case .open, .small: "Grilled, with dill"
      case .tiny: "Grilled"
      }
    }
  }

  static let name = "layout"
  static let summary = "Rows and columns packing a lunch"
  static let views = ["HStack", "VStack", "ViewThatFits", "Spacer", "Rule", "Card"]
  static let sources = ["DemoSupport/LayoutDemo.swift"]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  static let fixtures: [DemoFixture<LayoutDemo>] = []

  private static let pickles = [
    "cucumber", "radish", "ginger", "carrot", "lotus root", "turnip", "daikon", "beet",
  ]
  /// The things packed before the cake.
  private static let beforeCake = 6
  private static let places: [Alignment] = [
    .center, .trailing, .bottomTrailing, .bottom, .bottomLeading, .leading, .topLeading,
    .top, .topTrailing,
  ]

  private var gap = Gap.sm
  private var align = Align.stretch
  private var justify = Justify.between
  /// The columns `<` has taken from the box.
  private var narrowed = 0
  /// How many things are packed: six pickles, the cake, then two pickles more.
  private var packed = LayoutDemo.beforeCake
  private var place = 0
  private var size = TerminalSize(columns: 80, rows: 24)
  private var quitRequested = false

  var isFinished: Bool { quitRequested }

  private var hasCake: Bool { packed > Self.beforeCake }
  private var pickles: ArraySlice<String> {
    Self.pickles.prefix(hasCake ? packed - 1 : packed)
  }
  private var everything: Int { Self.pickles.count + 1 }

  // MARK: Measures

  private var widest: Int { size.columns < 60 ? size.columns : min(size.columns - 2, 92) }
  private var mostNarrowed: Int { widest - 36 }
  private var columns: Int { widest - min(narrowed, mostNarrowed) }
  private var isNarrow: Bool { columns < 56 }

  // MARK: Body

  var body: some View {
    VStack(spacing: 0) {
      settings
      lunch
        .frame(width: columns, alignment: .center)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
      KeyLegend()
    }
    .keyBinding("<", label: "box", priority: 570, isEnabled: narrowed < mostNarrowed) {
      self.resize(-2)
    }
    .keyBinding(">", label: "box", priority: 570, isEnabled: narrowed > 0) {
      self.resize(2)
    }
    .keyBinding("space", label: "pack", priority: 550, isEnabled: packed < everything) {
      self.packed += 1
    }
    .keyBinding("e", label: "eat", priority: 540, isEnabled: packed > 0) {
      self.packed -= 1
    }
    .keyBinding("p", label: "plum", priority: 530) {
      self.place = (self.place + 1) % Self.places.count
    }
    .keyBinding("=", label: "reset", priority: 510) { self.reset() }
    .keyBinding("q", label: "quit", priority: 560) { self.quitRequested = true }
  }

  /// Every choice of every setting, on more rows than one where the screen is high enough.
  @ViewBuilder private var settings: some View {
    if size.rows >= 20 {
      settings(.choices, wraps: true)
    } else {
      ViewThatFits(in: .horizontal) {
        settings(.choices)
        settings(.current)
        settings(.short)
      }
    }
  }

  private var lunch: some View {
    Card("Ada's lunch", meta: "packed 07:40") {
      if isNarrow {
        ViewThatFits(in: .vertical) {
          contents(.small)
          contents(.tiny)
        }
      } else {
        ViewThatFits(in: .vertical) {
          contents(.whole)
          contents(.low)
          contents(.open)
        }
      }
    }
  }

  private var sauces: some View {
    spread(
      HStack(spacing: gap.value) {
        // A cell on each side keeps the names apart with no gap.
        ForEach(["soy sauce", "sesame", "wasabi"], id: \.self) {
          Text($0).padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
        }
      }, justify
    )
    // And one more, to stand under the names in the compartments.
    .padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
  }

  private var dessert: some View {
    compartment(hasCake ? "Cake" : "Dessert", border: hasCake ? .rounded : .dashed) {
      // The cake takes as much room as its place did.
      Text(dessertWords).frame(width: 18, height: 2, alignment: .topLeading)
    }
  }

  private var dessertWords: String {
    if hasCake {
      "Lemon, with a very\nsmall flag in it"
    } else if packed == Self.beforeCake {
      "Nothing yet. Press\nspace for a cake."
    } else {
      "Nothing yet."
    }
  }

  init() {}

  /// The head shows the keys of the settings, so they are read here: a key binding would list
  /// them in the legend again.
  func apply(_ event: InputEvent) {
    switch event {
    case .resize(let size):
      self.size = size
    case .key(let key) where key.kind != .release && key.modifiers.isEmpty:
      switch key.code {
      case .character("g"): gap = gap.next
      case .character("a") where !isNarrow: align = align.next
      case .character("j"): justify = justify.next
      case .left: resize(-2)
      case .right: resize(2)
      default: break
      }
    default: break
    }
  }

  private func resize(_ columns: Int) {
    narrowed = min(max(min(narrowed, mostNarrowed) - columns, 0), mostNarrowed)
  }

  private func reset() {
    (gap, align, justify) = (.sm, .stretch, .between)
    (narrowed, packed, place) = (0, Self.beforeCake, 0)
  }

  private func settings(_ form: DemoSettingForm, wraps: Bool = false) -> some View {
    // The room between two settings is theirs, so the lines of a wrapped row touch.
    let gapAfter = EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 3)
    return HStack(spacing: 0) {
      DemoSetting("Gap", key: "g", choice: gap, form: form).padding(gapAfter)
      DemoSetting("Align", key: "a", choice: align, form: form)
        .style(Style(attributes: isNarrow ? [.dim] : []))
        .padding(gapAfter)
      DemoSetting("Justify", key: "j", choice: justify, form: form)
    }
    .wrap(wraps)
  }

  // MARK: The compartments

  private func contents(_ box: Box) -> some View {
    VStack(spacing: gap.value) {
      HStack(alignment: box.isNarrow ? .top : align.value, spacing: gap.value) {
        rice(rows: box.riceRows)
        compartment("Salmon") { Text(box.salmon) }
          .basis(.fraction(0.25))
          .grow()
        if !box.isNarrow {
          compartment("Egg") { Text("Rolled,\nsweet") }.shrink(0)
        }
      }
      if box.isNarrow {
        // A row of its own for each gap would leave no room for the third line.
        pickled(justify, gap: gap == .none ? .none : .xs, withCake: true)
      } else if box == .open {
        VStack(spacing: 0) {
          heading("Pickles", count: pickles.count)
          pickled(justify, gap: gap, withCake: true)
        }
      } else {
        HStack(alignment: align.value, spacing: gap.value) {
          compartment("Pickles", count: pickles.count) {
            pickled(box == .whole ? .start : justify, gap: gap, withCake: false)
          }
          .basis(.fraction(0.5))
          .grow()
          dessert
        }
      }
      if box == .whole {
        VStack(spacing: 0) {
          Rule("chopsticks")
          sauces
        }
      }
    }
  }

  private func rice(rows: Int) -> some View {
    compartment("Rice") {
      Rice(rows: rows)
        .overlay(alignment: Self.places[place]) { Badge("plum").tone(.error) }
        .grow()
    }
    .basis(.fraction(0.4))
    .grow(2)
  }

  @ViewBuilder
  private func pickled(_ justify: Justify, gap: Gap, withCake: Bool) -> some View {
    if packed == 0 {
      Text("All eaten").italic()
    } else {
      spread(
        HStack(spacing: gap.value) {
          ForEach(pickles, id: \.self) { Badge($0).tone(.muted) }
          if withCake && hasCake {
            Badge("cake").tone(.accent)
          }
        }
        .wrap(), justify)
    }
  }

  private func spread(_ row: HStack<some View>, _ justify: Justify) -> some View {
    justify.value.map { row.justify($0) } ?? row
  }

  private func heading(_ name: String, count: Int?) -> some View {
    HStack(spacing: 1) {
      Text(name).bold()
      Spacer()
      if let count {
        Text("\(count)")
      }
    }
  }

  private func compartment(
    _ name: String, count: Int? = nil, border: BorderStyle = .rounded,
    @ViewBuilder content: () -> some View
  ) -> some View {
    VStack(spacing: 0) {
      heading(name, count: count)
      content()
    }
    .frame(maxHeight: isNarrow || align == .stretch ? .infinity : nil)
    .padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
    .border(border)
  }
}

/// Grains of rice over all the room there is.
private struct Rice: LeafView {
  /// The rows of a box that sets no height.
  let rows: Int

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 12, rows: proposal.height ?? rows)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    for row in 0..<size.rows {
      let grains = (0..<size.columns).map { ["'", " ", ".", " "][($0 + row * 2) % 4] }
      region.write(
        grains.joined(), at: TerminalPosition(column: 0, row: row),
        style: Style(attributes: .dim))
    }
  }
}
