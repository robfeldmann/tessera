import KindCatalogue
import Tessera
import TesseraHarness
@_spi(Kinds) import TesseraWidgets

/// `split`: what `SplitView` does, on three panes that each show more as they grow: a list of
/// harbors, a picture of the chosen one, and the boats due there.
///
/// The head shows the two settings. `s` takes the next style, and `a` the next arrangement: a
/// column of two panes beside the list, which is a split inside a split, or the three panes
/// in one split, side by side or stacked. Stacked cards on a screen too short for three leave
/// the picture out while both lists are shown. `1`, `2` and `3` hide a pane and show it
/// again; the last one shown stays. Focus leaves a hidden pane for the next pane of its split, or for
/// none where that pane takes none.
///
/// `Tab` stops at the lists and at the dividers between them. On a divider the arrows move it
/// a cell, or five with Shift, to where a pane has its least size, and `=` puts it back; the
/// pointer drags it. `<` and `>` move the first divider wherever focus is. `q` quits.
final class SplitDemo: Demo {
  private enum Arrangement: String, CaseIterable {
    case nested
    case columns
    case rows
  }

  private enum Look: String, CaseIterable {
    case hairline
    case gutter
    case tiles

    var style: SplitViewStyle {
      switch self {
      case .hairline: .hairline
      case .gutter: .gutter
      case .tiles: .tiles
      }
    }
  }

  private enum Pane: Int {
    case harbors
    case picture
    case boats
  }

  private struct Boat {
    var name: String
    var from: String
    var time: String
  }

  static let name = "split"
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  static let fixtures: [DemoFixture<SplitDemo>] = []

  private var look = Look.hairline
  private var arrangement = Arrangement.nested
  private var hidden: Set<Pane> = []
  private var size = TerminalSize(columns: 80, rows: 24)

  /// The panes of the split that fills the screen, and of the one inside it when nested.
  private var outer: [SplitViewPane] = []
  private var inner: [SplitViewPane] = []

  private var focus: Pane?
  private var harbor = Harbor.gullQuay
  private var boat = "Red Gull"
  private var quitRequested = false

  var isFinished: Bool {
    quitRequested
  }

  var body: some View {
    VStack(spacing: 0) {
      settings
      split
        .splitViewStyle(look.style)
        .pictures(Harbor.pictures)
      legend
    }
    .keyBinding("<", label: "size", priority: 7, isEnabled: canResize) {
      self.moveFirstDivider(by: -1)
    }
    .keyBinding(">", label: "size", priority: 7, isEnabled: canResize) {
      self.moveFirstDivider(by: 1)
    }
    .keyBinding("1", label: "panes", priority: 7, isEnabled: canToggle(.harbors)) {
      self.toggle(.harbors)
    }
    .keyBinding("2", label: "panes", priority: 7, isEnabled: canToggle(.picture)) {
      self.toggle(.picture)
    }
    .keyBinding("3", label: "panes", priority: 7, isEnabled: canToggle(.boats)) {
      self.toggle(.boats)
    }
    .keyBinding("=", label: "reset", priority: 1) { self.layOutPanes() }
    .keyBinding("q", label: "quit", priority: 6) { self.quitRequested = true }
  }

  private var settings: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 3) {
        DemoSetting("Style", key: "s", choice: look)
        DemoSetting("Arrange", key: "a", choice: arrangement)
      }
      HStack(spacing: 3) {
        DemoSetting("Style", key: "s", choice: look, form: .current)
        DemoSetting("Arrange", key: "a", choice: arrangement, form: .current)
      }
    }
  }

  @ViewBuilder private var split: some View {
    switch arrangement {
    case .nested:
      SplitView(axis: .constant(.horizontal), panes: panes(\.outer)) {
        harbors
        SplitView(axis: .constant(.vertical), panes: panes(\.inner)) {
          picture
          boats
        }
      }
    case .columns, .rows:
      SplitView(
        axis: .constant(arrangement == .rows ? .vertical : .horizontal),
        panes: panes(\.outer)
      ) {
        harbors
        picture
        boats
      }
    }
  }

  /// The picture takes the rows of its pane, so it is drawn smaller in a short one and never
  /// scrolls.
  private var picture: some View {
    VStack(spacing: 0) {
      HarborPicture(harbor).grow()
    }
  }

  private var harbors: some View {
    VStack(spacing: 0) {
      heading("Harbors", of: .harbors)
      ScrollView {
        VStack(spacing: 0) {
          List(selection: harbor.rawValue) {
            ForEach(Harbor.listed, id: \.self) { harbor in
              Item(harbor.name).detail(harbor.moment).id(harbor.rawValue)
            }
          }
          .onSelect { id in
            self.harbor = Harbor(rawValue: id) ?? self.harbor
            self.boat = Self.boats(at: self.harbor)[0].name
          }
          .focused(focusBinding, equals: .harbors)
          if arrangement != .rows {
            Text("")
            Text([TextSpan(harbor.description, tokens: [.muted])])
          }
        }
      }
    }
  }

  private var boats: some View {
    VStack(spacing: 0) {
      heading("Boats due", of: .boats)
      ScrollView {
        List(selection: boat) {
          ForEach(Self.boats(at: harbor), id: \.name) { boat in
            Item(boat.name).detail("from \(boat.from)").value(boat.time).id(boat.name)
          }
        }
        .onSelect { self.boat = $0 }
        .focused(focusBinding, equals: .boats)
      }
    }
  }

  private var focusBinding: Binding<Pane?> {
    Binding(get: { self.focus }, set: { self.focus = $0 })
  }

  /// The legend's own entry for `Tab` ranks below those of the application, so a screen too
  /// narrow for every entry has one of the demo's before it.
  private var legend: some View {
    HStack(spacing: 0) {
      if size.columns < 72, hidden.count < 2 {
        Text([
          TextSpan("⇥", ascii: "tab", tokens: [.strong, .muted]),
          TextSpan(" next · ", ascii: " next | ", tokens: [.muted]),
        ])
      }
      KeyLegend()
    }
  }

  /// Whether the panes are cards, each with a ring of its own around it.
  private var hasCards: Bool { look != .hairline }

  /// Whether the picture is left out so that each list has its heading and a row: three
  /// cards one above the other, two of four rows and one of three, take 13 with the dividers.
  private var isCrowded: Bool {
    hasCards && arrangement == .rows && size.rows - 2 < 13
      && hidden.isDisjoint(with: [.harbors, .boats])
  }

  private var canResize: Bool {
    if isCrowded {
      return true
    }
    let isNested = arrangement == .nested
    return !hidden.contains(.harbors) && !hidden.contains(.picture)
      || isNested && !hidden.contains(.harbors) && !hidden.contains(.boats)
  }

  init() {
    layOutPanes()
  }

  private static func boats(at harbor: Harbor) -> [Boat] {
    switch harbor {
    case .gullQuay:
      [
        Boat(name: "Red Gull", from: "Old Mole", time: "18:40"),
        Boat(name: "Marigold", from: "Fennick", time: "19:15"),
        Boat(name: "Two Sisters", from: "Sandhaven", time: "20:05"),
        Boat(name: "Night Heron", from: "Old Mole", time: "21:30"),
        Boat(name: "Petrel", from: "Long Reach", time: "22:10"),
        Boat(name: "Kittiwake", from: "Fennick", time: "23:55"),
      ]
    case .oldMole:
      [
        Boat(name: "Marigold", from: "Gull Quay", time: "18:20"),
        Boat(name: "Lantern", from: "Sandhaven", time: "19:50"),
        Boat(name: "Red Gull", from: "Gull Quay", time: "20:45"),
        Boat(name: "Bluebell", from: "Long Reach", time: "22:30"),
      ]
    case .fennick:
      [
        Boat(name: "Petrel", from: "Long Reach", time: "18:55"),
        Boat(name: "Kittiwake", from: "Gull Quay", time: "20:20"),
        Boat(name: "Old Tom", from: "Sandhaven", time: "21:40"),
      ]
    }
  }

  private static func pane(_ id: some Hashable, ideal: Int, least: Int) -> SplitViewPane {
    SplitViewPane(
      id: id, sizing: SplitViewPaneSizing(minimum: .cells(least), ideal: ideal))
  }

  /// The head shows the keys of the two settings, so they are read here: a key binding would
  /// list them in the legend again.
  func apply(_ event: InputEvent) {
    switch event {
    case .resize(let size):
      self.size = size
      layOutPanes()
    case .key(let key) where key.kind != .release && key.code == .character("s"):
      takeNextLook()
    case .key(let key) where key.kind != .release && key.code == .character("a"):
      arrangement = arrangement.next
      layOutPanes()
    default:
      break
    }
  }

  /// The first row of a pane, bold while the pane holds focus.
  private func heading(_ title: String, of pane: Pane) -> some View {
    Text(title).lineLimit(1).bold(focus == pane)
  }

  /// Whether `pane` is hidden and has room, or is not the only one shown.
  private func canToggle(_ pane: Pane) -> Bool {
    !(pane == .picture && isCrowded) && (hidden.contains(pane) || hidden.count < 2)
  }

  private func isHidden(_ pane: Pane) -> Bool {
    hidden.contains(pane) || pane == .picture && isCrowded
  }

  private func toggle(_ pane: Pane) {
    if hidden.remove(pane) == nil {
      hidden.insert(pane)
    }
  }

  /// The panes under `path`, those that are hidden collapsed.
  private func panes(
    _ path: ReferenceWritableKeyPath<SplitDemo, [SplitViewPane]>
  ) -> Binding<[SplitViewPane]> {
    Binding(
      get: {
        self[keyPath: path].map { pane in
          var pane = pane
          pane.isCollapsed =
            (pane.id.base as? Pane).map(self.isHidden)
            ?? self.hidden.isSuperset(of: [.picture, .boats])
          return pane
        }
      },
      set: { self[keyPath: path] = $0 })
  }

  /// Gives each pane its share of the cells inside the border, less one divider, so the
  /// panes fill the screen at the sizes a reset gives them back. A card has a ring in its own
  /// cells, and each list keeps its heading and a row.
  private func layOutPanes() {
    let ring = hasCards ? 2 : 0
    let columns = size.columns - 3 + ring
    let rows = size.rows - 5 + ring
    let listRows = 2 + ring
    let pictureRows = hasCards ? 3 : 2
    switch arrangement {
    case .nested:
      let list = columns * 7 / 20
      // The rows the picture and its caption fill at the pane's width, four columns to a row.
      let picture = min((columns - list - ring) / 4 + 1 + ring, rows * 3 / 5)
      outer = [
        Self.pane(Pane.harbors, ideal: list, least: 13 + ring),
        Self.pane("harbor", ideal: columns - list, least: 20 + ring),
      ]
      inner = [
        Self.pane(Pane.picture, ideal: picture, least: pictureRows),
        Self.pane(Pane.boats, ideal: rows - picture, least: listRows),
      ]
    case .columns:
      let list = columns / 4
      let boats = columns * 3 / 10
      outer = [
        Self.pane(Pane.harbors, ideal: list, least: 9 + ring),
        Self.pane(Pane.picture, ideal: columns - 1 - list - boats, least: 12 + ring),
        Self.pane(Pane.boats, ideal: boats, least: 9 + ring),
      ]
    case .rows:
      let list = min(rows / 4, 4) + ring
      let picture = rows - 1 - 2 * list
      outer = [
        Self.pane(
          Pane.harbors, ideal: isCrowded ? (rows + 1) / 2 : list, least: listRows),
        Self.pane(Pane.picture, ideal: picture, least: pictureRows),
        Self.pane(Pane.boats, ideal: isCrowded ? rows / 2 : list, least: listRows),
      ]
    }
  }

  /// Takes the next style. The panes keep the sizes they have, each with the least size of
  /// the new style, unless the picture is left out or comes back with it.
  private func takeNextLook() {
    let wasCrowded = isCrowded
    let kept = (outer: outer, inner: inner)
    look = look.next
    layOutPanes()
    guard isCrowded == wasCrowded else {
      return
    }
    for index in outer.indices {
      outer[index].sizing.ideal = kept.outer[index].sizing.ideal
      outer[index].sizing.defaultIdeal = kept.outer[index].sizing.defaultIdeal
    }
    for index in inner.indices {
      inner[index].sizing.ideal = kept.inner[index].sizing.ideal
      inner[index].sizing.defaultIdeal = kept.inner[index].sizing.defaultIdeal
    }
  }

  /// Moves cells from one of the two panes beside the first divider to the other, down to
  /// its least size.
  private func moveFirstDivider(by cells: Int) {
    let second = isCrowded ? 2 : 1
    let before = (outer[0].sizing, outer[second].sizing)
    outer[0].sizing.ideal += cells
    outer[second].sizing.ideal -= cells
    let total = outer[0].sizing.ideal + outer[second].sizing.ideal
    if total != before.0.ideal + before.1.ideal {
      (outer[0].sizing, outer[second].sizing) = before
    }
  }
}
