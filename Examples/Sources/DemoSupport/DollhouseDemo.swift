import Tessera
import TesseraHarness

/// `dollhouse`: a house to go down into. Every room holds something that can be entered, and
/// in the attic stands a dollhouse with the same rooms, twelve times smaller, whose attic
/// holds another.
///
/// A digit or a press on a label goes in. Escape comes out again to the label that was used,
/// and a press on the name of a place comes all the way out to it. `c` goes straight to
/// wherever the cat is, and `o` out of everything, to the house.
///
/// The head shows the settings: `t` takes the next way to say where you are, `e` the next
/// edge of the boxes, and `d` turns day into night. `=` puts everything back, and `q` quits.
final class DollhouseDemo: Demo {
  private enum Top: String, CaseIterable { case boxes, trail, back }
  private enum Edge: String, CaseIterable { case round, double, heavy }
  private enum Light: String, CaseIterable { case day, night }

  /// What a person can change, all of which `=` puts back.
  private struct Setup {
    var top = Top.boxes
    var edge = Edge.round
    var light = Light.day
    /// The places gone into. The first screen is already two of them deep.
    var path = Step.into([.attic, .dollhouse])
    /// Which of its places the cat is in, none before it was looked for.
    var cat: Int?
    /// The place last come out of, for each path that leads to one.
    var last: [[Step]: Place] = [:]
  }

  /// Where the cat goes, each time it is looked for.
  private static let hideouts: [[Step]] = [
    Step.into([.library, .bottle, .cabin]),
    Step.into([.attic, .dollhouse, .attic, .dollhouse, .kitchen]),
    Step.into([.attic, .trunk, .hat]),
    Step.into([.attic, .dollhouse, .library]),
  ]

  static let name = "dollhouse"
  static let summary = "A house to go down into, and back"
  static let views = ["NavigationStack", "Box", "Background"]
  static let sources = [
    "DemoSupport/Dollhouse.swift", "DemoSupport/DollhouseDemo.swift",
    "DemoSupport/DollhousePicture.swift", "DemoSupport/Dots.swift",
  ]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  static let fixtures: [DemoFixture<DollhouseDemo>] = []

  private var setup = Setup()
  private var size = TerminalSize(columns: 80, rows: 24)
  private var quitRequested = false

  var isFinished: Bool { quitRequested }

  private var path: Binding<[Step]> {
    Binding(get: { self.setup.path }, set: { self.go(to: $0) })
  }

  private var border: BorderStyle {
    switch setup.edge {
    case .round: .rounded
    case .double: .double
    case .heavy: .heavy
    }
  }

  /// The rows between the settings and the keys.
  private var room: Int { max(size.rows - 2, 0) }
  /// How many boxes can stand in each other and leave the picture its room.
  private var deepest: Int { max(min((room - 9) / 2, (size.columns - 28) / 4), 1) }

  // MARK: Body

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ViewThatFits(in: .horizontal) {
        settings(.choices, spacing: 2)
        settings(.current, spacing: 3)
        settings(.current, spacing: 2)
      }
      NavigationStack(path: path) {
        screen(Step(place: .house, depth: 0))
      } destination: { step in
        self.screen(step)
      }
      .frame(height: room)
      KeyLegend()
    }
    .keyBinding("c", label: "find cat", priority: 530) { self.findCat() }
    .keyBinding(
      "o", label: "house", priority: 535, isEnabled: !setup.path.isEmpty
    ) { self.go(to: []) }
    .keyBinding("=", label: "reset", priority: 510) { self.setup = Setup() }
    .keyBinding("q", label: "quit", priority: 560) { self.quitRequested = true }
  }

  init() {}

  /// The head shows the keys of the settings, so they are read here: a key binding would
  /// list them in the legend again.
  func apply(_ event: InputEvent) {
    switch event {
    case .resize(let size): self.size = size
    case .key(let key) where key.kind != .release && key.modifiers.isEmpty:
      switch key.code {
      case .character("t"): setup.top = setup.top.next
      case .character("e"): setup.edge = setup.edge.next
      case .character("d"): setup.light = setup.light.next
      default: break
      }
    default: break
    }
  }

  private func settings(_ form: DemoSettingForm, spacing: Int) -> some View {
    HStack(spacing: spacing) {
      DemoSetting("Top", key: "t", choice: setup.top, form: form)
      DemoSetting("Edge", key: "e", choice: setup.edge, form: form)
      DemoSetting("Light", key: "d", choice: setup.light, form: form)
    }
  }

  // MARK: Going in and out

  /// Every way in and out ends here, Escape in the stack included. The label of the place
  /// come out of is lit, so the way back in is easy to find.
  private func go(to path: [Step]) {
    if path.count < setup.path.count, setup.path.starts(with: path) {
      setup.last[path] = setup.path[path.count].place
    }
    setup.path = path
  }

  private func enter(_ place: Place, from step: Step) {
    go(to: setup.path + [Step(place: place, depth: step.depth + 1)])
  }

  /// Comes out to the place at `depth`, several screens at once.
  private func leave(to depth: Int) {
    go(to: Array(setup.path.prefix(depth)))
  }

  private func findCat() {
    let next = setup.cat.map { ($0 + 1) % Self.hideouts.count } ?? 0
    setup.cat = next
    go(to: Self.hideouts[next])
  }

  // MARK: A screen

  /// A place in its box, in the boxes of the places around it, over a line about it.
  private func screen(_ step: Step) -> some View {
    // A covered screen keeps the part of the path that leads to it.
    let places = [.house] + setup.path.prefix(step.depth).map(\.place)
    let scale = Scale(of: places)
    let boxes = min(places.count, setup.top == .boxes ? deepest : 1)
    let picture = TerminalSize(
      columns: size.columns - 4 * boxes, rows: room - 1 - 2 * boxes)
    let steps = Array(setup.path.prefix(step.depth))
    let hasCat = setup.cat.map { Self.hideouts[$0] == steps } ?? false
    return VStack(alignment: .leading, spacing: 0) {
      ZStack {
        ForEach(Array(0..<boxes), id: \.self) { index in
          Box(border: self.border) {
            Text("").frame(
              width: self.size.columns - 4 * (index + 1),
              height: self.room - 3 - 2 * index)
          } title: {
            self.title(places, box: index, of: boxes, scale: scale)
          }
          .padding(EdgeInsets(top: index, leading: 2 * index, bottom: 0, trailing: 0))
        }
        doors(step, places: places, last: self.setup.last[steps], size: picture)
          .background {
            PlacePicture(
              place: step.place, size: picture, isNight: self.setup.light == .night,
              hasCat: hasCat
            )
            .equatable()
          }
          .padding(
            EdgeInsets(top: boxes, leading: 2 * boxes, bottom: 0, trailing: 0))
      }
      caption(step.place, scale: scale, hasCat: hasCat)
    }
  }

  /// The name of a place on its box: the innermost with its scale, and the ones around it
  /// as buttons that come out to them.
  @ViewBuilder private func title(
    _ places: [Place], box: Int, of boxes: Int, scale: Scale
  ) -> some View {
    let hidden = places.count - boxes
    let depth = hidden + box
    HStack(spacing: 1) {
      if setup.top == .back, depth > 0 {
        Button("‹ \(places[depth - 1].name)") { self.leave(to: depth - 1) }
      } else if box == 0, hidden > 0 {
        // The outermost box also names the places there is no box for.
        Breadcrumb(
          places[...depth].enumerated().map { BreadcrumbItem($1.name, value: $0) }
        )
        .max(size.columns < 60 ? 2 : 4)
        .onSelect { self.leave(to: $0) }
      }
      if depth == places.count - 1 {
        if setup.top == .back || hidden == 0 || box > 0 {
          Text([TextSpan(places[depth].name, tokens: [.strong])])
        }
        if scale.times > 1 { Text([TextSpan(scale.ratio, tokens: [.muted])]) }
      } else if box > 0 || hidden == 0 {
        Button(places[depth].name) { self.leave(to: depth) }.buttonStyle(.plain)
      }
    }
  }

  /// The labels of the things that can be entered, each on its thing in the picture.
  private func doors(
    _ step: Step, places: [Place], last: Place?, size: TerminalSize
  ) -> some View {
    ZStack {
      ForEach(Array(step.place.doors.enumerated()), id: \.offset) { index, door in
        let place = PlacePicture.position(of: door, in: step.place, size: size)
        let width = door.label.count + 4
        Button(door.label) { self.enter(door.place, from: step) }
          .keyboardShortcut(String(index + 1))
          .disabled(Scale(of: places + [door.place]).isTooSmall)
          .pressed(door.place == last)
          .padding(
            EdgeInsets(
              top: min(max(place.row, 0), size.rows - 1),
              leading: min(max(place.column - width / 2, 0), size.columns - width),
              bottom: 0, trailing: 0))
      }
    }
    .frame(width: size.columns, height: size.rows)
  }

  private func caption(_ place: Place, scale: Scale, hasCat: Bool) -> some View {
    HStack(spacing: 2) {
      Text(hasCat ? "Here is the cat, asleep." : place.fact).lineLimit(1)
      if scale.times > 1, size.columns >= 76 {
        Spacer()
        Text([
          TextSpan("To fit in, you would be ", tokens: [.muted]),
          TextSpan(scale.height, ascii: scale.height.replacing("µ", with: "u")),
          TextSpan(" tall.", tokens: [.muted]),
        ])
      }
    }
  }
}
