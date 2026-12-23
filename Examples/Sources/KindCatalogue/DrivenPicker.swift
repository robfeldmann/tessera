import Tessera
@_spi(Kinds) import TesseraWidgets

extension ListsPage {
  /// A page whose button opens a sheet of models, with the program owning what is chosen.
  ///
  /// The sheet finds its rows itself. `ctrl-r` puts it in the loading state and out of it,
  /// `ctrl-d` asks whether to remove the selected model, and `ctrl-b` is disabled.
  /// `Lose model` removes the selected model with no question, as another program would
  /// while the sheet is open. The two last rows say what the program holds and what the
  /// sheet told it last.
  @MainActor
  package final class DrivenPicker: Application {
    private static let names = [
      "Haiku", "Sonnet", "Opus", "Flash", "Pro", "大きい", "Mini", "Nano", "Codex", "Coder",
      "Scout", "Maverick",
    ]

    private var models = DrivenPicker.names.enumerated().map { index, name in
      let model = PickerItem("\(name) \(index + 1)", id: "m\(index + 1)")
        .detail(index.isMultiple(of: 2) ? "quick" : "thorough")
        .mark(PickerMark(name, seed: name))
        .facts(["ctx": .number(Double(8_000 * (index + 1)))])
      return index == 3 ? model.disabled(reason: "Not on this plan") : model
    }
    private var isOpen = false
    private var model = "m2"
    private var selection = "m2"
    private var asks = false
    private var isLoading = false
    private var told = "nothing"

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Button("Change model") { self.open() }.keyboardShortcut("enter")
        Button("Lose model") { self.models.removeAll { $0.id == self.selection } }
          .keyboardShortcut("l")
        Spacer()
        Text("model \(model)")
        Text("told \(told)")
        if isOpen {
          sheet
        }
      }
    }

    private var sheet: some View {
      Picker(items: models, selection: selection)
        .title("Model")
        .placeholder("Filter models…")
        .noun("models")
        .state(isLoading ? .loading : .ready)
        .current([model])
        .columns([PickerColumn(id: "ctx", head: "ctx", format: .num)])
        .confirm(asks ? PickerConfirm("Remove \(selection)?", label: "Remove") : nil)
        .actions([
          PickerAction("Use", id: "use").keyboardShortcut("enter").primary(),
          PickerAction("Remove", id: "remove").keyboardShortcut("ctrl", "d").danger(),
          PickerAction("Refresh", id: "refresh").keyboardShortcut("ctrl", "r"),
          PickerAction("Back", id: "back").keyboardShortcut("ctrl", "b")
            .disabled(reason: "Nothing to go back to"),
        ])
        .onEdit { text, _ in self.told = "edit \(text)" }
        .onSelect {
          self.told = "select \($0)"
          self.selection = $0
        }
        .onActivate { self.choose($0) }
        .onAction { self.act($0) }
        .onClose {
          self.told = "close"
          self.isOpen = false
        }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}

    private func open() {
      selection = model
      isOpen = true
    }

    private func choose(_ id: String) {
      told = "activate \(id)"
      model = id
      isOpen = false
    }

    private func act(_ id: String) {
      told = "action \(id)"
      switch id {
      case "use":
        model = selection
        isOpen = false
      case "refresh": isLoading.toggle()
      case "remove": asks = true
      case "cancel": asks = false
      case "ok":
        asks = false
        models.removeAll { $0.id == selection }
      default: break
      }
    }
  }
}
