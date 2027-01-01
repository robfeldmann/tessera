import TesseraCore
import TesseraLayout

/// A choice of one from a set of options, with its label beside it.
///
/// ```swift
/// Picker("Theme", selection: $settings.theme, options: [
///   PickerOption("Light", value: .light),
///   PickerOption("Dark", value: .dark),
///   PickerOption("Same as the terminal", value: .terminal),
/// ])
/// ```
///
/// The program owns the choice. A picker draws it and asks for another one: it writes the
/// binding, if it was given one, and then does the action of ``onChange(_:)``. A picker
/// given a plain value shows another when the program answers that action with it. A picker
/// over a constant binding shows its choice and takes no focus, key or press. A choice that
/// no option has is left as it is: the menu shows a `String` as it is written and its
/// placeholder for any other value, and radio buttons and segments show nothing chosen.
///
/// How it looks comes from the nearest ``TesseraCore/View/pickerStyle(_:)``, on the picker
/// itself or on any view around it. With none set, a picker draws its menu.
///
/// The menu's trigger is one row that takes focus. Enter, Space, the down arrow or a click
/// opens the menu under it, or above it where there is no room below. The open menu takes every key: the arrows and the page keys move
/// the cursor, Enter or a press chooses, and Escape or a press outside closes it.
/// ``searchable(_:)`` makes what a person types a query that narrows the options.
///
/// ``PickerStyle/radioGroup`` keeps every option in sight, with the label over them. The
/// group takes focus once: an arrow key moves to the next option and chooses it, past the
/// last to the first, and passes by the disabled ones. Home and End choose the first and the
/// last, and Space the option with the focus when nothing is chosen yet. A click on an
/// option chooses it. A click on the label only gives the group the focus.
///
/// ``PickerStyle/segmented`` puts short options side by side in one row. It takes the focus,
/// keys and clicks as radio buttons do, but the left and right arrows stop at the ends and
/// the up and down arrows do nothing. Segments that do not fit beside their label stand
/// under it, and a row that does not hold them all shows the menu instead.
///
/// A disabled picker takes no focus, key or press. Modifiers for one style do nothing in the
/// others.
public struct Picker<Value: Hashable>: View {
  private let label: String?
  private let selection: Binding<Value?>
  private let isConstant: Bool
  private let options: [PickerOption<Value>]
  private var placeholder: String?
  private var disabled: Disabling?
  package var controlSize: ControlSize?
  private var isOpen = false
  private var active: Value?
  private var isSearchable = false
  private var query: String?
  private var cursor: Int?
  private var total: Int?
  private var emptyText: String?
  private var axis = Axis.vertical
  private var changeAction: ((Value) -> Void)?
  private var toggleAction: ((Bool) -> Void)?
  private var editAction: ((String, Int) -> Void)?

  public var body: some View {
    EnvironmentReader { environment in
      control(environment.pickerStyle.look)
    }
  }

  /// A picker named `label` that shows `selection`, one of `options`, or nothing chosen for
  /// `nil`. The program answers what a person asks for in ``onChange(_:)``.
  public init(
    _ label: String? = nil, selection: Value?, options: [PickerOption<Value>]
  ) {
    self.label = label
    self.selection = Binding(get: { selection }, set: { _ in })
    isConstant = false
    self.options = distinct(options)
  }

  /// A picker named `label` that shows and changes the value of `selection`, one of
  /// `options`.
  public init(
    _ label: String? = nil, selection: Binding<Value>, options: [PickerOption<Value>]
  ) {
    self.label = label
    self.selection = Binding(
      get: { selection.wrappedValue },
      set: { asked in
        if let asked {
          selection.wrappedValue = asked
        }
      })
    isConstant = selection.isConstant
    self.options = distinct(options)
  }

  /// A picker named `label` that shows and changes the value of `selection`, which is `nil`
  /// until one of `options` is chosen. Nothing in the picker sets it back to `nil`.
  public init(
    _ label: String? = nil, selection: Binding<Value?>, options: [PickerOption<Value>]
  ) {
    self.label = label
    self.selection = selection
    isConstant = selection.isConstant
    self.options = distinct(options)
  }

  /// This picker showing `placeholder` while nothing is chosen, and on its search line
  /// while that is empty. The placeholder of a searchable picker is worded for both. Radio
  /// buttons and segments do not draw it.
  public func placeholder(_ placeholder: String) -> Self {
    setting(\.placeholder, placeholder)
  }

  /// This picker dimmed and inert when `disabled` is true.
  ///
  /// The last `disabled` written on the control wins; one on a view around it always
  /// holds.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? .yes : nil)
  }

  /// This picker dimmed and inert, with `reason` in italic under it.
  ///
  /// The last `disabled` written on the control wins; one on a view around it always
  /// holds.
  public func disabled(reason: String) -> Self {
    setting(\.disabled, .reason(reason))
  }

  /// This picker doing `perform` with the value a person chooses, when it is another than
  /// the current one, after it is written to the binding the picker was given.
  public func onChange(_ perform: @escaping (_ value: Value) -> Void) -> Self {
    setting(\.changeAction, perform)
  }

  // MARK: The radio group

  /// This picker's radio buttons in a row or, as they stand by default, in a column. A row
  /// that does not hold every option, or that has one with a hint or a reason, is a column.
  public func axis(_ axis: Axis) -> Self {
    setting(\.axis, axis)
  }

  // MARK: The menu

  /// This picker's menu with a trigger of this size: a small one is as wide as its choice. A picker
  /// has no large size, so `.lg` is the standard one, and no extra small one, so `.xs` is
  /// the small one.
  public func controlSize(_ size: ControlSize) -> Self {
    setting(\.controlSize, size.cappedAtStandard)
  }

  /// This picker with a query that searches the options, typed in its field, or on a line
  /// of the menu in ``PickerStyle/quietMenu`` or with a small trigger, when `searchable` is
  /// true.
  public func searchable(_ searchable: Bool = true) -> Self {
    setting(\.isSearchable, searchable)
  }

  /// This picker with `query` in its search line.
  @_spi(Kinds) public func query(_ query: String) -> Self {
    setting(\.query, query)
  }

  /// This picker with the caret of its search line `offset` UTF-16 units into the query.
  @_spi(Kinds) public func cursor(_ offset: Int) -> Self {
    setting(\.cursor, offset)
  }

  /// This picker counting `total` options in the whole set, for a program that matches the
  /// query itself and gives only the options it found.
  @_spi(Kinds) public func total(_ total: Int) -> Self {
    setting(\.total, total)
  }

  /// This picker showing `text` in its menu when it has no options.
  @_spi(Kinds) public func emptyText(_ text: String) -> Self {
    setting(\.emptyText, text)
  }

  /// This picker with the option of `value` highlighted in its menu.
  @_spi(Kinds) public func active(_ value: Value?) -> Self {
    setting(\.active, value)
  }

  /// This picker with its menu showing when `open` is true. It wins over what a person did
  /// when it changes. The menu of a picker over a constant binding stays shut.
  @_spi(Kinds) public func open(_ open: Bool = true) -> Self {
    setting(\.isOpen, open)
  }

  /// This picker doing `perform` with whether its menu is now open, when a person opens or
  /// closes it. A menu that closes because the picker lost the focus, was disabled or
  /// changed its style does not report it. Segments drawn as a menu, where their row is too
  /// narrow, never do.
  @_spi(Kinds) public func onToggle(_ perform: @escaping (_ isOpen: Bool) -> Void) -> Self
  {
    setting(\.toggleAction, perform)
  }

  /// This picker doing `perform` with the query and the place of its caret, counted in
  /// characters, for each change a person makes to it. Closing the menu empties the query,
  /// which is reported at once, or as the menu next opens when no person closed it.
  @_spi(Kinds) public func onEdit(
    _ perform: @escaping (_ query: String, _ caret: Int) -> Void
  ) -> Self {
    setting(\.editAction, perform)
  }

  /// The picker in the style `look`. It is one view in every style, so that a change of
  /// style keeps its focus.
  private func control(_ look: PickerStyle.Look) -> PickerControl {
    let chosen = named(selection.wrappedValue)
    let identities =
      options.contains(where: \.isNamedByLabel)
      ? options.map {
        PickerIdentity(
          value: ValueKey(value: $0.value), base: $0.base, text: $0.text)
      } : []
    let options = options.map(\.described)
    let change: ((String) -> Void)? = isConstant ? nil : ask
    let form: PickerControl.Form
    switch look {
    case .automatic, .menu, .quietMenu:
      return PickerControl(
        .menu,
        menu: PickerMenu(
          chosen: chosen, options: options, identities: identities,
          variant: look == .quietMenu ? .quiet : nil, label: label,
          placeholder: placeholder, controlSize: controlSize, disabled: disabled,
          isOpen: isOpen && !isConstant,
          active: named(active), isSearchable: isSearchable,
          query: query, cursor: cursor, total: total, emptyText: emptyText,
          change: change, toggled: toggleAction, edited: editAction))
    case .radioGroup: form = .radioGroup(axis)
    case .segmented: form = .segments
    }
    return PickerControl(
      form,
      menu: PickerMenu(
        chosen: chosen, options: options, identities: identities, label: label,
        placeholder: placeholder,
        disabled: disabled, change: change))
  }

  /// `value` with the text it is sent as: that of its option, or a `String` as it is
  /// written, unless that is the text of an option with another value.
  private func named(_ value: Value?) -> PickerMenuValue? {
    value.map { value in
      if let option = options.first(where: { $0.value == value }) {
        return PickerMenuValue(value: value, text: option.text)
      }
      let text = value as? String
      return PickerMenuValue(
        value: value, text: options.contains { $0.text == text } ? nil : text)
    }
  }

  /// Asks for the value of the option of the present list that is sent as `text`.
  private func ask(for text: String) {
    guard let option = options.first(where: { $0.text == text && $0.disabled == nil }),
      option.value != selection.wrappedValue
    else {
      return
    }
    selection.wrappedValue = option.value
    changeAction?(option.value)
  }

  private func setting<Setting>(
    _ keyPath: WritableKeyPath<Self, Setting>, _ value: Setting
  ) -> Self {
    var copy = self
    copy[keyPath: keyPath] = value
    return copy
  }
}

/// `options` with a text each, which the choice is sent and answered by: an option whose
/// text an earlier one has is sent with a number after it.
private func distinct<Value>(_ options: [PickerOption<Value>]) -> [PickerOption<Value>] {
  var names = PickerTexts()
  var options = options
  for (index, text) in names.claim(options.map(\.base)).enumerated() {
    options[index].text = text
  }
  return options
}

/// An option of a ``Picker``: a value of the program's, and what the picker shows for it.
///
/// A string literal is an option whose label is its value. For a list of the program's own,
/// write `themes.map { PickerOption($0.name, value: $0) }`.
///
/// A terminal that draws its own controls is sent a text for each option and answers with
/// it: a value that is a `String`, else a `String` raw value, else the label. An option
/// whose text an earlier one has is sent with a number after it.
///
/// Options may show the same label: their values tell them apart, so an open menu stays on
/// the option it was on when the list changes.
public struct PickerOption<Value: Hashable> {
  let label: String
  let value: Value
  /// What the option is sent as and answered with.
  fileprivate(set) var text: String
  /// The text before any number.
  let base: String
  /// Whether the text is the label, which other options may share.
  let isNamedByLabel: Bool
  private var icon: IconName?
  private var hint: String?
  private var group: String?
  private(set) var disabled: Disabling?

  /// The option as the kind `select` describes it.
  var described: PickerMenuOption {
    PickerMenuOption(
      value: text, label: label == text ? nil : label, hint: hint, icon: icon,
      group: group, disabled: disabled)
  }

  /// The option `value`, shown as `label`.
  public init(_ label: String, value: Value) {
    let ownText =
      value as? String ?? (value as? any RawRepresentable)?.rawValue as? String
    self.init(
      label: label, value: value, text: ownText ?? label, isNamedByLabel: ownText == nil)
  }

  /// The option `value`, shown as `label` and sent as `id`.
  @_spi(Kinds) public init(_ label: String, value: Value, id: String) {
    self.init(label: label, value: value, text: id, isNamedByLabel: false)
  }

  private init(label: String, value: Value, text: String, isNamedByLabel: Bool) {
    self.label = label
    self.value = value
    self.text = text
    base = text
    self.isNamedByLabel = isNamedByLabel
  }

  /// This option with `icon` before its label in the menu, and on the closed picker while
  /// it is chosen.
  public func icon(_ icon: IconName) -> Self {
    setting(\.icon, icon)
  }

  /// This option with `hint`, a few quiet words about it: at the far end of its row in the
  /// menu, and under its label in a radio group. Segments do not draw it.
  public func hint(_ hint: String) -> Self {
    setting(\.hint, hint)
  }

  /// This option under the heading `group` in the menu, with those around it that name the
  /// same one.
  public func group(_ group: String) -> Self {
    setting(\.group, group)
  }

  /// This option dimmed and ruled out when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? .yes : nil)
  }

  /// This option dimmed and ruled out, with `reason` in place of its hint. Segments do not
  /// draw the reason.
  public func disabled(reason: String) -> Self {
    setting(\.disabled, .reason(reason))
  }

  private func setting<Setting>(
    _ keyPath: WritableKeyPath<Self, Setting>, _ value: Setting
  ) -> Self {
    var copy = self
    copy[keyPath: keyPath] = value
    return copy
  }
}

extension PickerOption: Sendable where Value: Sendable {}

extension PickerOption: ExpressibleByExtendedGraphemeClusterLiteral,
  ExpressibleByStringLiteral, ExpressibleByUnicodeScalarLiteral
where Value == String {
  /// The option whose value and label are `value`.
  public init(stringLiteral value: String) {
    self.init(label: value, value: value, text: value, isNamedByLabel: false)
  }
}
