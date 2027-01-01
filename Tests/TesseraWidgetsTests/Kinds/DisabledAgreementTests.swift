import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The kind a toggle builds once its style is known.
private func toggle(disabled: Disabling?) -> ToggleControl {
  ToggleControl(
    isOn: false, label: nil, hint: nil, labels: nil, disabled: disabled,
    style: BuiltInToggleStyle.automatic
  ) { _ in }
}

/// The kind a picker builds once its style is known.
private func picker(_ form: PickerControl.Form, disabled: Disabling?) -> PickerControl {
  PickerControl(
    form,
    menu: PickerMenu(
      chosen: PickerMenuValue(value: "a", text: "a"),
      options: [PickerMenuOption(value: "a")], disabled: disabled
    ) { _ in })
}

/// Holds `kind` to the rule that it is disabled when its `disabled` prop holds a value.
private func expectAgreement<Kind: InteractiveKind>(
  _ kind: Kind, isDisabled: Bool, sourceLocation: SourceLocation = #_sourceLocation
) {
  let prop = Kind.props.first { $0.name == "disabled" }.flatMap { $0.value(kind) }

  #expect(kind.isDisabled == isDisabled, "\(Kind.role)", sourceLocation: sourceLocation)
  #expect((prop != nil) == isDisabled, "\(Kind.role)", sourceLocation: sourceLocation)
}

struct DisabledAgreementTests {
  @Test
  func `a kind is disabled exactly when its disabled prop holds a value`() {
    expectAgreement(Button("b"), isDisabled: false)
    expectAgreement(Button("b").disabled(), isDisabled: true)
    expectAgreement(Button("b").disabled(reason: "why"), isDisabled: true)
    expectAgreement(DateView(), isDisabled: false)
    expectAgreement(DateView().disabled(), isDisabled: true)
    expectAgreement(Item("a"), isDisabled: false)
    expectAgreement(Item("a").disabled(), isDisabled: true)
    expectAgreement(Menu("m", items: [MenuItem(act: "a")]), isDisabled: false)
    expectAgreement(Menu("m", items: [MenuItem(act: "a")]).disabled(), isDisabled: true)
    expectAgreement(OneTimeCodeField(text: "1", length: 4), isDisabled: false)
    expectAgreement(OneTimeCodeField(text: "1", length: 4).disabled(), isDisabled: true)
    for form in [PickerControl.Form.menu, .radioGroup(.vertical), .segments] {
      expectAgreement(picker(form, disabled: nil), isDisabled: false)
      expectAgreement(picker(form, disabled: .yes), isDisabled: true)
    }
    expectAgreement(Slider(value: 1, in: 0...10), isDisabled: false)
    expectAgreement(Slider(value: 1, in: 0...10).disabled(), isDisabled: true)
    expectAgreement(toggle(disabled: nil), isDisabled: false)
    expectAgreement(toggle(disabled: .yes), isDisabled: true)
    // A list has no `disabled` of its own: its rows are disabled one by one.
    expectAgreement(List { Item("a").disabled() }, isDisabled: false)
  }

  @Test
  func `a text control says it is disabled exactly when its state says so`() {
    #expect(!Input(text: "v").isDisabled)
    #expect(Input(text: "v").stateDescription["disabled"] == nil)
    #expect(Input(text: "v").disabled().isDisabled)
    #expect(Input(text: "v").disabled().stateDescription["disabled"] != nil)
    #expect(!Editor(text: "v").isDisabled)
    #expect(Editor(text: "v").stateDescription["disabled"] == nil)
    #expect(Editor(text: "v").disabled(reason: "why").isDisabled)
    #expect(Editor(text: "v").disabled(reason: "why").stateDescription["disabled"] != nil)
  }
}
