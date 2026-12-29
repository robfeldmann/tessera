@_spi(Kinds) import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

// MARK: - The page

extension SettingsDemo {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      head
      ScrollView(
        offset: Binding(
          get: { TerminalPosition(column: 0, row: self.scrollRow) },
          set: { self.scrollRow = $0.row })
      ) {
        form
      }
      .id("form")
      // Holds what follows on the last rows under a page shorter than the screen.
      Spacer(minLength: 0)
      Status {
        KeyLegend().keyLegendStyle(.keycaps)
      }
      sheetView
      toast
    }
    .frame(minWidth: .fraction(1), minHeight: .fraction(1))
    // A finger on a phone often lands a row off, so there a button answers one row past
    // its own.
    .buttonPressArea(isCompact ? .adjacentRows : .drawn)
    .keyBinding("ctrl", "t", label: "rotate token") { self.askForCode() }
    .keyBinding("ctrl", "shift", "z", label: "undo", priority: 3, isEnabled: canUndo) {
      self.undo()
    }
    // For a terminal that sends Ctrl-Shift-Z as it sends Ctrl-Z. The legend lists the
    // first.
    .keyBinding("ctrl", "_", label: "undo", priority: 3, isEnabled: canUndo) {
      self.undo()
    }
    .keyBinding("esc", label: "leave", priority: 4) { self.leave() }
    .kindLooksDrawing(drawing)
  }

  /// The service, what is unsaved or wrong, the menu and Save; at 40 columns the buttons
  /// have a row of their own. A long name is cut before the count beside it.
  @ViewBuilder private var head: some View {
    if isCompact {
      Col(alignment: .stretch, spacing: .none) {
        Row(alignment: .center, spacing: .sm) {
          title
          state.shrink(0)
        }
        .justify(.between)
        actions.justify(.end)
      }
    } else {
      Row(alignment: .center, spacing: .sm) {
        Row(alignment: .center, spacing: .md) {
          title
          state.shrink(0)
        }
        actions
      }
      .justify(.between)
    }
  }

  private var title: some View {
    Text([
      TextSpan(saved.name, tokens: [.title]), TextSpan(" settings", tokens: [.muted]),
    ])
    .lineLimit(1)
  }

  @ViewBuilder private var state: some View {
    if !problems.isEmpty {
      Badge(Self.count(problems.count, "problem")).tone(.error)
    } else if !changes.isEmpty {
      Badge(Self.count(changes.count, isCompact ? "unsaved" : "unsaved change"))
        .tone(.warning)
    } else {
      Text([
        TextSpan(isCompact ? "Saved" : "All changes saved", tokens: [.muted])
      ])
    }
  }

  private var actions: Row<some View> {
    Row(alignment: .center, spacing: .sm) {
      Menu(
        "More",
        items: [
          MenuItem("discard", label: "Discard changes", icon: .undo)
            .disabled(changes.isEmpty),
          MenuItem("rotate", label: "Rotate API token...", icon: .repeat)
            .keyboardShortcut("ctrl", "t"),
          .header("Appearance"),
          MenuItem("terminal", label: "Colour").radio("look")
            .checked(drawing == .terminal),
          MenuItem("noColor", label: "No colour").radio("look")
            .checked(drawing == .noColor),
          MenuItem("ascii", label: "ASCII").radio("look").checked(drawing == .ascii),
          "-",
          MenuItem("leave", label: "Leave").keyboardShortcut("esc"),
        ]
      )
      .caret()
      .align(.end)
      .keyboardShortcut(["ctrl", "o"])
      .onAction { id, _ in self.runMenu(id) }
      Button("Save", role: .primary) { self.save() }
        .keyboardShortcut("ctrl", "s")
        .disabled(changes.isEmpty)
    }
  }

  private static func count(_ count: Int, _ noun: String) -> String {
    count == 1 || noun == "unsaved" ? "\(count) \(noun)" : "\(count) \(noun)s"
  }

  private func runMenu(_ id: String) {
    switch id {
    case "discard": discard()
    case "rotate": askForCode()
    case "terminal": drawing = .terminal
    case "noColor": drawing = .noColor
    case "ascii": drawing = .ascii
    default: leave()
    }
  }
}

// MARK: - The form

extension SettingsDemo {
  private var form: some View {
    Col(alignment: .stretch, spacing: .sm) {
      service
      deploys
      access
    }
    // The last column keeps the fields' borders off the scroll indicator.
    .padding(EdgeInsets(top: 1, leading: 0, bottom: 1, trailing: 1))
    .frame(maxWidth: 80, alignment: .leading)
  }

  @ViewBuilder private var service: some View {
    field(.name, isRequired: true) {
      Input(binding(\.name)).placeholder("What the dashboard calls it")
    }
    field(.email, isRequired: draft.sendsAlerts, hint: "Where alerts go") {
      Input(binding(\.email)).placeholder("ops@example.com")
    }
    field(
      .region,
      warning: draft.region == SettingsChoices.crowdedRegion
        ? "\(draft.region) is nearly at capacity" : nil
    ) {
      Picker(selection: binding(\.region), options: SettingsChoices.regions)
    }
  }

  @ViewBuilder private var deploys: some View {
    field(.branch) {
      Row(alignment: .center, spacing: .sm) {
        Text([TextSpan(draft.branch, tokens: [.mono])])
        Button("Change") { self.chooseBranch() }.keyboardShortcut("ctrl", "p")
      }
      .justify(.between)
    }
    field(.retries, hint: "At most \(ServiceSettings.retryLimit)") {
      Input(binding(\.retries)).stepper()
        .onAction { self.stepRetries(by: $0.name == "inc" ? 1 : -1) }
    }
    field(.scaleUp, hint: "Processor use that adds a pod") {
      Slider(value: draft.scaleUp, in: 10...100, step: 5)
        .unit("%")
        .onChange {
          if case .single(let share) = $0 {
            self.set(\.scaleUp, to: share)
          }
        }
    }
  }

  @ViewBuilder private var access: some View {
    field(.token) {
      Input(binding(\.token)).secret()
    }
    field(.alerts, hint: "An email on each failed deploy") {
      Toggle(isOn: draft.sendsAlerts)
        .onChange { self.set(\.sendsAlerts, to: $0) }
        .toggleStyle(.segmented)
    }
    field(.freeze, hint: "No deploys before this day") {
      Row(alignment: .center, spacing: .sm) {
        Col(alignment: .start, spacing: .none) {
          DateView(draft.freezeUntil)
            .today(SettingsChoices.today)
            .earliest(SettingsChoices.today)
            .placeholder("No freeze")
            .onChange { self.set(\.freezeUntil, to: $0) }
          if isCompact, draft.freezeUntil != nil {
            clearFreeze
          }
        }
        if !isCompact, draft.freezeUntil != nil {
          clearFreeze
        }
      }
    }
    field(.notes) {
      Editor(binding(\.notes)).placeholder("What should the next person know?").maxLines(
        5)
    }
  }

  private var clearFreeze: some View {
    Button("Clear") { self.set(\.freezeUntil, to: nil) }.keyboardShortcut("ctrl", "l")
  }

  /// The row of `field`, which says what is wrong with it, or else its `warning` or `hint`,
  /// and takes focus by either of its names.
  private func field(
    _ field: SettingsField, isRequired: Bool = false, hint: String? = nil,
    warning: String? = nil, @ViewBuilder control: () -> some View
  ) -> some View {
    var row = Field(field.label, content: control).required(isRequired)
    if let problem = problems[field] {
      row = row.error(problem)
    } else if let warning {
      row = row.warning(warning)
    } else if let hint {
      row = row.hint(hint)
    }
    let focus = Binding(get: { self.focus }, set: { self.focus = $0 })
    return
      row
      .fieldStyle(.grid)
      .focused(focus, equals: .field(field))
      .focused(focus, equals: .problem(field))
  }
}

// MARK: - Over the page

extension SettingsDemo {
  @ViewBuilder private var sheetView: some View {
    switch sheet {
    case .branches: branchSheet
    case .leaving: leavingCard
    case .rotating: rotatingCard
    case nil: EmptyView()
    }
  }

  @ViewBuilder private var toast: some View {
    switch notice {
    case .discarded:
      Toast("Changes discarded")
        .onAction("undo") { self.undo() }
        .shortcutHint("ctrl", "shift", "z")
        .tone(.info)
    // Each rotation has a toast of its own, so one follows a toast that was pressed away.
    case .rotated: Toast("Token rotated").id(rotations)
    case .saved:
      Toast("Settings saved")
        .onAction("undo") { self.undo() }
        .shortcutHint("ctrl", "shift", "z")
    case nil: EmptyView()
    }
  }

  private var branchSheet: some View {
    PickerSheet(items: SettingsChoices.branches, selection: branchCursor)
      .title("Deploys from")
      .placeholder("Filter branches...")
      .noun("branches")
      .current([draft.branch])
      .actions([
        PickerSheetAction("Use", id: "use").keyboardShortcut("enter").primary()
      ])
      .onSelect { self.branchCursor = $0 }
      .onActivate { self.useBranch($0) }
      .onAction { _ in self.useBranch(self.branchCursor) }
      .onClose { self.closeSheet() }
  }

  private var leavingCard: some View {
    Overlay("Leave without saving?", icon: .warn) {
      Text("Not saved: \(changes.map(\.label).joined(separator: ", ")).")
    } foot: {
      Row(spacing: .sm) {
        Button("Discard", role: .danger) { self.discardAndLeave() }
          .keyboardShortcut("ctrl", "d")
        Button("Save and leave", role: .primary) { self.saveAndLeave() }
          .keyboardShortcut("enter")
      }
      .justify(.end)
    }
    .modal()
    .onClose { self.closeSheet() }
  }

  private var rotatingCard: some View {
    Overlay("Rotate the API token?", icon: .repeat, size: .sm) {
      Col(spacing: .sm) {
        Text("The token in use stops working at once. Enter the code from your app.")
        Otp(
          Binding(get: { self.code }, set: { self.code = $0 }),
          length: SettingsChoices.rotationCode.count
        )
        .state(isCodeWrong ? .error : nil)
        .hint(
          isCodeWrong
            ? "Wrong code. It is \(SettingsChoices.rotationCode) here."
            : "In this demo it is \(SettingsChoices.rotationCode).")
      }
    } foot: {
      Row(spacing: .sm) {
        Button("Cancel") { self.closeSheet() }
          .keyboardShortcut("esc")
          .buttonStyle(.plain)
        Button("Rotate", role: .primary) { self.rotateToken() }
          .keyboardShortcut("enter")
          .disabled(code.count < SettingsChoices.rotationCode.count)
      }
      .justify(.end)
    }
    .modal()
    .onClose { self.closeSheet() }
  }
}
