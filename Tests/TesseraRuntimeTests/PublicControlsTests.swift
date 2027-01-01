import Tessera
import Testing

/// Every public form of the buttons and the toggle, written as a program writes it, with
/// `import Tessera` alone.
@MainActor
struct PublicControlsTests {
  @Test
  func `disabled written on a control keeps its type`() {
    // The control's own `disabled(_:)` wins over the one every view takes, so what follows
    // may be the control's too.
    let button = Button("Save") {}.disabled().busy()
    let toggle = Toggle("Wrap", isOn: true).disabled().hint("Fold long lines")
    _ = (button, toggle)
  }

  @Test
  func `every public form of a button compiles`() {
    let buttons: [Button] = [
      Button("Save"),
      Button("Save", icon: .plus, role: .primary) {},
      Button(icon: .trash, role: .destructive) {},
      Button("Refresh").keyboardShortcut("r"),
      Button("Deploy").keyboardShortcut("cmd", "enter"),
      Button("Deploy").keyboardShortcut(["cmd", "enter"]),
      Button("Follow").pressed().busy(false),
      Button("Publish").disabled(reason: "Log in first").disabled(false),
    ]
    let group = Buttons(label: "Pane actions") {
      Button(icon: .trash) {}
    }
    _ = (buttons, group.buttonsStyle(.automatic).buttonsStyle(.joined))
    _ = group.buttonsStyle(.toolbar).buttonStyle(.plain).buttonStyle(.automatic)
      .disabled()
    _ = (ButtonRole.allCases, EnabledReader().disabled())
  }

  @Test
  func `every public form of a toggle compiles`() {
    struct Event { var notifies = false }
    let toggles: [Toggle] = [
      Toggle(isOn: true),
      Toggle("Wrap", isOn: .constant(false)),
      Toggle("All", sources: .constant([Event()]), isOn: \.notifies),
      Toggle("Some", isOn: true).mixed().labels(off: "Never", on: "Always"),
      Toggle("Sync", isOn: false).disabled(reason: "Managed by your team").onChange { _ in
      },
    ]
    _ = toggles[0].toggleStyle(.automatic).toggleStyle(.switch).toggleStyle(
      .compactSwitch)
    _ = toggles[0].toggleStyle(.checkbox).toggleStyle(.segmented).toggleStyle(
      LampToggleStyle())
  }

  @Test
  func `the words of the controls are the program's to change`() {
    var wording = Wording()
    wording.legend.press = "appuyer"
    wording.legend.buttonTitle = \.self
    wording.legend.toggle = "basculer"
    wording.legend.choose = "choisir"
    wording.toggle.off = "Non"
    wording.toggle.on = "Oui"
    #expect(wording != Wording())
  }
}

private struct EnabledReader: View {
  var body: some View {
    EnvironmentReader { environment in
      Text(environment.isEnabled ? "on" : "off")
    }
  }
}

private struct LampToggleStyle: Equatable, ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    let state = configuration.isMixed ? "-" : configuration.isOn ? "*" : "o"
    let extras = [
      configuration.label, configuration.hint,
      configuration.isFocused ? "focused" : nil,
      configuration.isEnabled ? nil : "off limits",
    ]
    return BuiltInToggleStyle.switch.makeBody(configuration: configuration)
      .help(([state] + extras.compactMap(\.self)).joined(separator: " "))
  }
}

/// Every public form of the picker and the slider, written as a program writes it, with
/// `import Tessera` alone.
@MainActor
struct PublicChoiceControlsTests {
  private enum Theme { case light, dark }

  @Test
  func `every form of a picker and a slider is written without SPI`() {
    var theme = Theme.light
    var chosen: Theme?
    let binding = Binding(get: { theme }, set: { theme = $0 })
    let options = [
      PickerOption("Light", value: Theme.light),
      PickerOption("Dark", value: Theme.dark).icon(.plus).hint("For night").group("Night")
        .disabled(false).disabled(reason: "Not yet"),
    ]
    let picker = Picker("Theme", selection: binding, options: options)
      .placeholder("Pick one").searchable().controlSize(.sm).axis(.horizontal)
      .disabled().disabled(reason: "Log in first").onChange { _ in }
    _ = Picker(selection: theme, options: options)
    _ = Picker(
      selection: Binding(get: { chosen }, set: { chosen = $0 }), options: options)
    _ = Picker("Fruit", selection: "apple", options: ["apple", "pear"])
    _ = picker.pickerStyle(.automatic).pickerStyle(.menu).pickerStyle(.quietMenu)
      .pickerStyle(.radioGroup).pickerStyle(.segmented)

    var level = 4.0
    var range = 2.0...6.0
    let slider = Slider("Level", value: level, in: 0...10, step: 1).unit("%")
      .format(.duration).ticks(.divisions(4)).disabled().disabled(reason: "Locked")
      .onChange { value in
        if case .single(let number) = value { level = number }
        if case .range(let bounds) = value { range = bounds }
      }
    _ = Slider(values: range)
    _ = Slider(values: range, in: 0...10)
    _ = Slider(value: Binding(get: { level }, set: { level = $0 }))
    _ = Slider(values: Binding(get: { range }, set: { range = $0 }))
    _ = slider.ticks(.at([0, 50])).sliderStyle(.automatic).sliderStyle(.accent)

    var wording = Wording()
    wording.picker.noOptions = "Aucune"
    wording.picker.nothingFound = "Rien"
    wording.picker.search = "Chercher"
    wording.picker.select = "Choisir"
    wording.legend.open = "ouvrir"
    wording.legend.close = "fermer"
    wording.legend.move = "aller"
    wording.legend.cancel = "annuler"
    wording.legend.lower = "moins"
    wording.legend.higher = "plus"
    wording.legend.otherThumb = "autre"
    #expect(wording != Wording())
  }

  @Test
  func `every public form of a list compiles`() {
    enum Room { case den, pond }
    var room = Room.den
    var chosen: Room?
    let required = List(selection: Binding(get: { room }, set: { room = $0 })) {
      Text("Rooms")
      Item("Den").detail("Dry").value("2").icon(.moon).hint("d").hint(["g", "d"]).id(
        Room.den)
      Item("Pond").disabled().onSelect {}.id(Room.pond)
    }
    .empty("No rooms").max(lines: 3).onSelect { _ in }.onActivate { _ in }
    _ = required.rowActivates(on: .firstPress).rowActivates(on: .secondPress)
    _ = List(selection: Binding(get: { chosen }, set: { chosen = $0 })) {
      ForEach([Room.den, .pond], id: \.self) { Item("\($0)") }
    }
    _ = List(selection: room) { Item("Den").id(Room.den) }.onSelect { room = $0 }
    _ = List { Text("Den") }

    var wording = Wording()
    wording.legend.page = "Seite"
    _ = Text("Den").wording(wording)
  }
}
