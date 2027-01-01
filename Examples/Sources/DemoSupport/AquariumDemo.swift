import Tessera
import TesseraHarness

/// `aquarium`: a fish tank and the panel that runs it, made of buttons, toggles, pickers and
/// sliders.
///
/// The heater is off at first, so the fish drift and the warmth says why it cannot be set.
/// The head shows the settings: `b` takes the next style of the buttons, `r` of the row that
/// adds and takes out a fish, `t` of the toggles, `p` of the pickers and `s` of the sliders.
/// Each button shows its key. `=` puts every setting back, and `q` quits.
///
/// The species can be searched: `Enter` opens them, and what is typed then is the search.
final class AquariumDemo: Demo {
  private enum Buttoned: String, CaseIterable { case chip, plain }
  private enum Row: String, CaseIterable { case joined, tools }
  private enum Toggled: String, CaseIterable { case box, `switch`, small, named }
  private enum Picked: String, CaseIterable { case menu, quiet, radio, strip }
  private enum Slid: String, CaseIterable { case line, tall }

  /// What a person can set, all of which `=` puts back.
  private struct Setup {
    var buttons = Buttoned.chip
    var row = Row.joined
    var toggles = Toggled.box
    var pickers = Picked.menu
    var sliders = Slid.line
    /// Which of ``AquariumDemo/equipment`` is on.
    var equipment = [true, false, true]
    var light = Light.noon
    var warmth = 24.0
    var depths = 15.0...75
    var air = 0.5
    var species = "Goldfish"
    var fish = [
      Fish("Goldfish", start: 1.74, level: 0.35),
      Fish("Angelfish", start: 0.5, level: 0.8),
      Fish("Neon tetra", start: 0.68, level: 0),
      Fish("Neon tetra", start: 0.8, level: 0.2),
      Fish("Neon tetra", start: 0.92, level: 0.42),
    ]
    var focus: String? = "Heater"
  }

  static let name = "aquarium"
  static let summary = "A fish tank run from a control panel"
  static let views = ["Button", "Buttons", "Toggle", "Picker", "Slider"]
  static let sources = [
    "DemoSupport/Aquarium.swift",
    "DemoSupport/AquariumDemo.swift",
    "DemoSupport/Globe.swift",
  ]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  static let fixtures: [DemoFixture<AquariumDemo>] = []

  private static let equipment = ["Pump", "Heater", "Lamp"]

  private var setup = Setup()
  private var feeds = 0
  private var changes = 0
  private var size = TerminalSize(columns: 80, rows: 24)
  private var quitRequested = false

  var isFinished: Bool { quitRequested }

  private var hasPump: Bool { setup.equipment[0] }
  private var hasHeater: Bool { setup.equipment[1] }
  private var hasLamp: Bool { setup.equipment[2] }

  // MARK: Body

  var body: some View {
    VStack(spacing: 0) {
      ViewThatFits(in: .horizontal) {
        settings(.current, spacing: 3)
        settings(.current, spacing: 2)
        settings(.short, spacing: 1)
      }
      if size.columns >= 100, size.rows < 20 {
        HStack(spacing: 2) {
          tank
          ScrollView { column }.frame(width: 50)
        }
      } else if size.columns >= 80 {
        tank
        Text("")
        HStack(alignment: .top, spacing: 4) {
          VStack(alignment: .leading, spacing: 0) {
            switches
            actions
          }
          .frame(width: 28)
          scales
        }
      } else {
        tank.frame(height: max(4, size.rows / 3))
        ScrollView { column }
      }
      KeyLegend()
    }
    .buttonStyle(setup.buttons == .chip ? .automatic : .plain)
    .buttonsStyle(setup.row == .joined ? .joined : .toolbar)
    .toggleStyle(toggleStyle)
    .sliderStyle(setup.sliders == .line ? .automatic : .accent)
    .keyBinding("=", label: "reset", priority: 510) { self.setup = Setup() }
    .keyBinding("q", label: "quit", priority: 560) { self.quitRequested = true }
  }

  private var tank: some View {
    // No beat is asked for when nothing moves: no bubbles, and no fish that is awake.
    let isMoving = hasPump || hasLamp && !setup.fish.isEmpty
    return TimelineView(isMoving ? .every(Tank.beat) : .none) { [self] context in
      Tank(
        now: context.now, fish: setup.fish, light: hasLamp ? setup.light : nil,
        speed: hasHeater ? 0.008 + (setup.warmth - 18) / 750 : 0.004,
        depths: setup.depths,
        air: hasPump ? setup.air : nil, feeds: feeds, changes: changes)
    }
  }

  private var column: some View {
    VStack(alignment: .leading, spacing: 0) {
      switches
      actions
      scales
    }
  }

  @ViewBuilder private var switches: some View {
    Toggle("Everything", sources: bind(\.equipment), isOn: \.self)
      .focused(bind(\.focus), equals: "Everything")
      .tabStopName("all")
    ForEach(Array(Self.equipment.indices), id: \.self) { index in
      let name = Self.equipment[index]
      Toggle(name, isOn: self.bind(\.equipment[index]))
        .focused(self.bind(\.focus), equals: name)
        .tabStopName(name.lowercased())
    }
  }

  private var scales: some View {
    VStack(alignment: .leading, spacing: 0) {
      Picker("Light", selection: bind(\.light)) {
        for light in Light.allCases {
          Text(light.rawValue).tag(light)
        }
      }
      .axis(.horizontal).disabled(!hasLamp).focused(bind(\.focus), equals: "Light")
      .tabStopName("light")
      .pickerStyle(pickerStyle)
      Picker("Species", selection: bind(\.species)) {
        for one in Species.all {
          Section(one.group) {
            if one.shape.isEmpty {
              Text(one.name).tag(one.name).disabled(reason: "too big")
            } else {
              Text(one.name).tag(one.name).hint("\(one.length) cm")
            }
          }
        }
      }
      .searchable()
      .focused(bind(\.focus), equals: "Species")
      .tabStopName("species")
      .pickerStyle(setup.pickers == .quiet ? .quietMenu : .menu)
      Slider("Depth, cm", values: bind(\.depths), in: 0...90, step: 5)
        .focused(bind(\.focus), equals: "Depth")
        .tabStopName("depth")
      Slider("Bubbles", value: bind(\.air), in: 0...1, step: 0.25)
        .format(.percent).ticks(.divisions(4)).disabled(!hasPump)
        .focused(bind(\.focus), equals: "Bubbles")
        .tabStopName("bubbles")
      warmth.focused(bind(\.focus), equals: "Warmth").tabStopName("warmth")
    }
  }

  private var warmth: Slider {
    let slider = Slider("Warmth", value: bind(\.warmth), in: 18...30, step: 3)
      .unit("°C").ticks(.divisions(4))
    return hasHeater ? slider : slider.disabled(reason: "The heater is off")
  }

  /// Why a button cannot be pressed; a button in a terminal does not say so itself.
  private var reason: String {
    switch (hasPump, hasLamp) {
    case (false, false): "The pump and lamp are off"
    case (_, false): "The fish are asleep"
    case (false, _): "The pump is off"
    default:
      setup.fish.isEmpty ? "The tank is empty" : isFull ? "The tank is full" : ""
    }
  }

  private var isFull: Bool { setup.fish.count == 10 }

  @ViewBuilder private var actions: some View {
    Text([TextSpan(reason, tokens: [.muted])])
    HStack(spacing: 2) {
      Button("Feed", role: .primary) { self.feeds += 1 }
        .keyboardShortcut("f").disabled(!hasLamp || setup.fish.isEmpty)
      water
    }
    Buttons(label: "Fish") {
      Button("Add", icon: .plus) { self.add() }
        .keyboardShortcut("a").disabled(isFull)
      Button("Net", icon: .trash, role: .destructive) { self.setup.fish.removeLast() }
        .keyboardShortcut("n").disabled(setup.fish.isEmpty)
    }
  }

  /// The button that changes the water, busy for three seconds after each press.
  private var water: some View {
    TimelineView(.none) { [self] start in
      let end = start.appeared + .seconds(3)
      TimelineView(changes == 0 ? .none : .at(end)) { [self] context in
        Button("Change water") { self.changes += 1 }
          .keyboardShortcut("w").disabled(!hasPump).busy(changes > 0 && context.now < end)
      }
    }
    .id(changes)
  }

  private var toggleStyle: BuiltInToggleStyle {
    switch setup.toggles {
    case .switch: .switch
    case .small: .compactSwitch
    case .box: .checkbox
    case .named: .segmented
    }
  }

  private var pickerStyle: PickerStyle {
    switch setup.pickers {
    case .menu: .menu
    case .quiet: .quietMenu
    case .radio: .radioGroup
    case .strip: .segmented
    }
  }

  init() {}

  /// The head shows the keys of the settings, so they are read here: a key binding would
  /// list them in the legend again.
  func apply(_ event: InputEvent) {
    switch event {
    case .resize(let size):
      self.size = size
      // Another layout makes the button for the water anew, and it was not pressed.
      changes = 0
    case .key(let key) where key.kind != .release && key.modifiers.isEmpty:
      switch key.code {
      case .character("b"): setup.buttons = setup.buttons.next
      case .character("r"): setup.row = setup.row.next
      case .character("t"): setup.toggles = setup.toggles.next
      case .character("p"): setup.pickers = setup.pickers.next
      case .character("s"): setup.sliders = setup.sliders.next
      default: break
      }
    default:
      break
    }
  }

  private func add() {
    let place = (Double(setup.fish.count) * 0.618).truncatingRemainder(dividingBy: 1)
    setup.fish.append(Fish(setup.species, start: place, level: place))
  }

  private func bind<Value>(_ path: WritableKeyPath<Setup, Value>) -> Binding<Value> {
    Binding(get: { self.setup[keyPath: path] }, set: { self.setup[keyPath: path] = $0 })
  }

  private func settings(_ form: DemoSettingForm, spacing: Int) -> some View {
    HStack(spacing: spacing) {
      DemoSetting("Button", key: "b", choice: setup.buttons, form: form)
      DemoSetting("Row", key: "r", choice: setup.row, form: form)
      DemoSetting("Toggle", key: "t", choice: setup.toggles, form: form)
      DemoSetting("Picker", key: "p", choice: setup.pickers, form: form)
      DemoSetting("Slider", key: "s", choice: setup.sliders, form: form)
    }
  }
}
