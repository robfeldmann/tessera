@_spi(Kinds) import TesseraCore
import TesseraTerminalInput

/// Something a person presses to make something happen: a label, an icon, a keycap for the
/// key that does the same, and a role. Its look is its ``ButtonRole``'s, or, without one, the
/// ``ButtonStyle`` that ``TesseraCore/View/buttonStyle(_:)`` sets.
///
/// A button is one row as wide as its content, caps included, and never narrows: a row
/// too narrow for it clips it at its edge. It takes no focus. It binds the key it draws,
/// wherever focus is, and a click on it does the same as the key. Neither does anything
/// while the button is disabled or busy. The key acts at once. The pointer acts on the
/// release: a press runs nothing and holds the pointer, and letting go on the button runs
/// the action, so a press is taken back by dragging off first. A busy button shows a spinner
/// in its icon's place, or its key's, or ahead of its label.
///
/// The button that is let go on is the one at the same place in the view tree, whatever its
/// label or action has become since the press, and the action it has then is the one that
/// runs.
public struct Button: CopyForwardingView, Disablable, InteractiveKind, StyledView {
  package static var role: String { "button" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("title", \.title),
      KindProp("icon", \.icon),
      KindProp("keyboardShortcut", \.keys),
      KindProp("variant", \.variant),
      KindProp("controlSize", \.controlSize),
      KindProp("pressed", \.isPressed),
      KindProp("disabled", \.disabled),
      KindProp("busy", \.isBusy),
    ]
  }

  /// The label.
  package var title: String?
  /// A symbol that leads the label. A button given only this shows just the symbol.
  package var icon: IconName?
  /// The keys of a chord drawn as one keycap after the label.
  package var keys: [String] = []
  /// What the button is for, which decides its look whatever the style around it.
  package var role: ButtonRole?
  /// The button's size.
  package var controlSize: ControlSize?
  /// Whether the button is drawn pressed, as a toggle that is on.
  package var isPressed = false
  /// Whether the button is dimmed and inert, and why.
  package var disabled: Disabling?
  /// Whether the button shows a spinner and refuses clicks.
  package var isBusy = false
  /// Whether a destructive button draws as a solid chip in `destructive`, as a `primary` one
  /// draws a solid accent chip, where it is the one button that makes the change.
  package var isSolid = false
  private var isHolderFocused = false
  /// Whether the button binds the key it shows. One in a field does not: the field binds it,
  /// while the field has focus.
  package var bindsKey = true
  /// Whether the button answers a question, so that a press too soon after another does
  /// nothing: see ``PointerEvent/isTooSoonToAnswer``.
  package var answersQuestion = false
  /// Whether the button ends in a caret after its label and key, as one that opens a menu.
  package var hasCaret = false
  /// What the key legend says of the button's key for a while, as of a button that says
  /// what it copied.
  package var confirmation: KeyDeclaration.Confirmation?
  /// The title the key legend keeps for the key while the button reads something else.
  package var legendTitle: String?
  /// Whether the view that holds the button answers its click.
  private var isAnsweredByHolder = false
  private var cutsLabel = false

  /// Whether the cells of the keycap are left blank, as a questionnaire's button that
  /// cannot be pressed names no key and keeps its width.
  package var blanksKey = false
  /// Whether the cells of the two ends are left blank, as those of a questionnaire's
  /// button that cannot be pressed are where a bracket would read as a key.
  package var blanksEnds = false
  /// The text the button puts on the clipboard when it is clicked.
  private var copiedText: String?
  /// The style the view that draws the button gives it, over the environment's.
  package var ownStyle: ButtonStyle?
  /// The style of the environment the button stands in.
  private var inheritedStyle = ButtonStyle.automatic
  /// The help written on the button itself, over the one a modifier around it sets.
  package var ownHelp: String?
  /// The words of the environment the view sits in.
  var wording = Wording()

  /// The look the button is drawn and sent as, `nil` for an ordinary button.
  package var variant: ButtonVariant? {
    ButtonVariant(role: role, style: ownStyle ?? inheritedStyle)
  }

  /// What the button does when it is clicked or its key is pressed.
  package var action: (() -> Void)?

  public var body: some View {
    EnvironmentReader { environment in
      let drawn = disabled(in: environment)
      ButtonKeys(
        button: drawn, help: tooltip(in: environment), charset: environment.charset
      ) {
        (environment.hidesButtonKeys ? drawn.setting(\.keys, []) : drawn).cells(
          in: environment)
      }
    }
  }

  /// A button for `role`, labelled `title` after `icon`, that runs `action`.
  public init(
    _ title: String, icon: IconName? = nil, role: ButtonRole? = nil,
    action: (() -> Void)? = nil
  ) {
    self.title = title
    self.icon = icon
    self.role = role
    self.action = action
  }

  /// A button for `role` that shows only `icon` and runs `action`.
  public init(icon: IconName, role: ButtonRole? = nil, action: (() -> Void)? = nil) {
    self.icon = icon
    self.role = role
    self.action = action
  }

  /// This button bound to the key `first`, or to the chord of `first` and `more`, and
  /// showing it as one keycap after its label: `keyboardShortcut("r")`,
  /// `keyboardShortcut("cmd", "enter")`.
  ///
  /// Keys are named as for ``TesseraCore/View/keyBinding(_:_:label:priority:when:isEnabled:action:)``.
  /// A name Tessera does not know is drawn in the keycap, and no key press matches it.
  public func keyboardShortcut(_ first: String, _ more: String...) -> Self {
    setting(\.keys, [first] + more)
  }

  /// This button bound to the chord `keys` and showing it as one keycap after its label.
  /// An empty chord is none.
  public func keyboardShortcut(_ keys: [String]) -> Self {
    setting(\.keys, keys)
  }

  /// This button's size. A button has a small and a standard one: `.xs` is the small one and
  /// `.lg` the standard one.
  @_spi(Kinds) public func controlSize(_ size: ControlSize) -> Self {
    setting(\.controlSize, size.cappedAtStandard)
  }

  /// This button drawn pressed when `pressed` is true.
  public func pressed(_ pressed: Bool = true) -> Self {
    setting(\.isPressed, pressed)
  }

  /// This button dimmed and inert when `disabled` is true.
  ///
  /// The last `disabled` written on the control wins; one on a view around it always
  /// holds.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? .yes : nil)
  }

  /// This button dimmed and inert because of `reason`. A terminal draws nothing of the
  /// reason: put it beside the button where a person needs to read it.
  ///
  /// The last `disabled` written on the control wins; one on a view around it always
  /// holds.
  public func disabled(reason: String) -> Self {
    setting(\.disabled, .reason(reason))
  }

  /// This button showing a spinner and refusing clicks when `busy` is true.
  public func busy(_ busy: Bool = true) -> Self {
    setting(\.isBusy, busy)
  }

  /// This button with `text` as its help: the tooltip in a terminal that draws views
  /// itself from their description, and the name of a button that shows only an icon.
  ///
  /// The first `help` written on the button wins, over one on a view around it too.
  public func help(_ text: String) -> Self {
    setting(\.ownHelp, ownHelp ?? text)
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    inheritedStyle = environment.buttonStyle
    wording = environment.wording
  }

  /// This button in `style` wherever it stands, as a view of the library draws its own.
  package func ownStyle(_ style: ButtonStyle) -> Self {
    setting(\.ownStyle, style)
  }

  /// This button drawn as the focus of the view that holds it, while `isFocused`.
  package func focusedByHolder(_ isFocused: Bool) -> Self {
    setting(\.isHolderFocused, isFocused)
  }

  /// This button, when its role is destructive, drawn as a solid chip in `destructive`.
  package func solid() -> Self {
    setting(\.isSolid, true)
  }

  /// This button showing `keys`, and leaving its click to the view that holds it.
  package func answeredByHolder(keys: [String]) -> Self {
    var button = self
    button.keys = keys
    button.isAnsweredByHolder = true
    return button
  }

  /// This button putting `text` on the clipboard when it is clicked.
  package func copying(_ text: String) -> Self {
    setting(\.copiedText, text)
  }

  /// This button cutting its label with `…` where it is offered fewer cells than it has.
  package func cuttingLabel() -> Self {
    setting(\.cutsLabel, true)
  }
}

// MARK: - Help

extension Button: _NodePropsView {
  package func nodeProps(over given: (any NodeProps)?) -> (any NodeProps)? {
    guard let ownHelp else {
      return given
    }
    var props = given as? CommonProps ?? CommonProps()
    props.help = ownHelp
    return props
  }

  /// The button's help in `environment`, which holds that of the modifiers around it.
  private func tooltip(in environment: EnvironmentValues) -> String? {
    ownHelp ?? environment.commonProps.help
  }
}

// MARK: - Interaction

extension Button {
  /// The event a click on the button and its key send.
  static let click = DescribedEvent(name: "click")

  /// The event a press on the button sends, which its release on the button follows with
  /// ``click``: the button takes the press and runs nothing.
  static let press = DescribedEvent(name: "press")

  /// The event a press on a busy button sends: it is taken, and neither it nor its release
  /// does anything, even if the button is no longer busy by then.
  static let refusal = DescribedEvent(name: "consume")

  package var isDisabled: Bool {
    disabled != nil
  }

  /// The key the button binds, labelled in the key legend by its title. Routing does not
  /// read this: the `ButtonKeys` view in the button's body declares the key, labelled by
  /// the tooltip when the button has no title.
  package var keyBindings: [KeyDeclaration] {
    keyBindings(help: nil, charset: .unicode)
  }

  /// No key of its own: ``ButtonKeys``, inside its body, declares it, because the label of
  /// an icon button is a tooltip, which the button reads from its environment.
  package var declaredKeys: [KeyDeclaration] {
    []
  }

  /// The key the button shows, whether or not it is enabled.
  package var ownedKeys: [KeyPattern] {
    boundKey.map { [$0] } ?? []
  }

  /// The key the button binds, whether or not it is enabled; `nil` when it has none.
  var boundKey: KeyPattern? {
    bindsKey ? KeyPattern(chord: keys) : nil
  }

  /// Presses, and the pointer over a button that a click runs. A destructive button and a busy
  /// one look the same under it: `destructive` never underlines.
  package var pointerEvents: PointerInterest {
    isBusy || (variant == .danger && !isPressed) ? .presses : [.hover, .presses]
  }

  /// A press does the same wherever it lands, so one on the label is one here.
  package var actsOnLabelPress: Bool {
    true
  }

  /// The whole button is one part.
  package func hoverPart(at pointer: PointerEvent) -> Int? {
    0
  }

  /// Whether the button takes a press on the blank row beside it, which `environment` alone
  /// decides: a disabled button answers as it would enabled.
  package func takesNearPresses(in environment: EnvironmentValues) -> Bool {
    environment.buttonPressArea == .adjacentRows
  }

  /// What the key legend says the button's key does, with `help`, its tooltip, for a button
  /// that is only an icon.
  func legendLabel(help: String?, wording: Wording) -> String {
    (legendTitle ?? title ?? help).map(wording.legend.buttonTitle) ?? wording.legend.press
  }

  /// The key the button binds, labelled in the key legend by its title, or, for an icon
  /// button, by `help`, its tooltip. Whether the key is drawn depends on whether the icon
  /// is, which `charset` decides. A busy button still declares its key, which it takes and
  /// answers with nothing, and the legend does not list it, whether or not the key is drawn.
  func keyBindings(help: String?, charset: Charset) -> [KeyDeclaration] {
    guard disabled == nil, let pattern = boundKey else {
      return []
    }
    return [
      KeyDeclaration(
        pattern,
        label: legendLabel(help: help, wording: wording),
        event: Self.click,
        isDrawn: drawsKey(in: charset), isListed: !isBusy,
        confirmation: confirmation)
    ]
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    switch pointer.kind {
    case .press(.left):
      var refused = Self.refusal
      refused.isTooSoon = answersQuestion && pointer.isTooSoonToAnswer
      return isBusy || refused.isTooSoon ? refused : Self.press
    case .release(.left), .release(nil):
      let acts =
        pointer.pressEvent == Self.press && pointer.isOnPressedView && !isBusy
      return acts ? Self.click : nil
    default:
      return nil
    }
  }

  package func receive(
    _ event: DescribedEvent, asking host: inout HostRequests
  ) -> EventDisposition {
    let disposition = receive(event)
    if disposition == .handled, event == Self.click, !isBusy, let copiedText {
      host.copy(copiedText)
    }
    return disposition
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    guard disabled == nil, [Self.click, Self.press, Self.refusal].contains(event) else {
      return .ignored
    }
    // A busy button takes its key and runs nothing.
    if event == Self.click, isAnsweredByHolder {
      return .ignored
    }
    if event == Self.click, !isBusy {
      action?()
    }
    return .handled
  }
}

// MARK: - Drawing

extension Button {
  /// The look the button draws in: disabled first, then pressed, then its variant.
  var look: ButtonLook {
    if disabled != nil {
      return variant == .quiet && !isPressed ? .disabledQuiet : .disabled
    }
    if isPressed {
      return .pressed
    }
    if isHolderFocused {
      return .focused
    }
    switch variant {
    case .danger: return isSolid ? .solidDanger : .danger
    case .primary: return .primary
    case .quiet: return .quiet
    case .default, nil: return .standard
    }
  }

  /// Whether the button draws an icon in `charset`: an icon with no glyph there is not
  /// drawn, and the button is as one with no icon.
  private func drawsIcon(in charset: Charset) -> Bool {
    icon.map { !$0.glyph(in: charset).isNone } ?? false
  }

  /// Whether the button shows its key: it does unless the spinner takes its cells.
  private func drawsKey(in charset: Charset) -> Bool {
    !(isBusy && !drawsIcon(in: charset))
  }

  /// The number of cells the button takes in `environment`, which holds its tooltip.
  func width(in environment: EnvironmentValues) -> Int {
    cells(in: environment).runs.reduce(0) { $0 + $1.width }
  }

  /// The cells the button draws in `environment`.
  ///
  /// On a fill that reverse video paints, as every fill is with no colour, a chip that
  /// reverse video paints draws without it, between brackets: reversed again, the chip
  /// would draw as the fill does. A button in a group draws so too, and the group's caps
  /// are the brackets. A button with no fill of its own draws between brackets as well.
  func cells(in environment: EnvironmentValues) -> ButtonCells {
    let group = environment.buttonGroup
    var palette = ButtonPalette.make(look, group: group, roles: environment.styleRoles)
    let unreverses = palette.unreverses(look, in: environment)
    if unreverses {
      palette = palette.unreversed()
    }
    let runs = runs(in: environment, palette: palette, bracketed: unreverses)
    guard let group, group.shape == .joined, !group.isFirst else {
      return ButtonCells(
        runs: runs, isCapped: group == nil && look.drawsCaps, clearsReverse: unreverses)
    }
    return ButtonCells(
      runs: runs, dividerWidth: runs.first?.width ?? 0, clearsReverse: unreverses)
  }

  /// The runs of cells the button draws in `environment` in `palette`, caps and group
  /// padding included; with `bracketed`, the caps are the ASCII brackets.
  private func runs(
    in environment: EnvironmentValues, palette: ButtonPalette, bracketed: Bool
  ) -> [ButtonRun] {
    let charset = environment.charset
    let group = environment.buttonGroup
    var body = bodyRuns(in: environment, palette: palette)
    if let group {
      return groupRuns(body, group: group, environment: environment, palette: palette)
    }
    if !look.drawsCaps {
      return body
    }
    if environment.kindLooks.buttonSize == .padded, controlSize != .sm {
      let pad = ButtonRun(text: " ", style: palette.label)
      body = [pad] + body + [pad]
    }
    let ends = palette.ends(in: charset, bracketed: bracketed)
    let leading = blanksEnds ? " " : ends.caps.leading
    let trailing = blanksEnds ? " " : ends.caps.trailing
    return [ButtonRun(text: leading, style: ends.leading)] + body
      + [ButtonRun(text: trailing, style: ends.trailing)]
  }

  /// A button in a group: its divider, or its padding in a toolbar, around its content.
  private func groupRuns(
    _ body: [ButtonRun], group: ButtonGroupContext, environment: EnvironmentValues,
    palette: ButtonPalette
  ) -> [ButtonRun] {
    switch group.shape {
    case .joined:
      guard !group.isFirst else {
        return body
      }
      let mark = dividerGlyph(in: environment)
      return [ButtonRun(text: " \(mark) ", style: palette.divider)] + body
    case .toolbar:
      let pad = ButtonRun(text: " ", style: palette.label)
      return [pad] + body + [pad]
    }
  }

  private func dividerGlyph(in environment: EnvironmentValues) -> String {
    if environment.charset == .ascii {
      return "|"
    }
    switch environment.kindLooks.buttonsDivider {
    case .dotted: return "┊"
    case .light: return "│"
    }
  }

  /// The icon, label and key of the button.
  private func bodyRuns(
    in environment: EnvironmentValues, palette: ButtonPalette
  ) -> [ButtonRun] {
    let charset = environment.charset
    let glyph = icon?.glyph(in: charset) ?? .none
    var label = title
    if label == nil, glyph.isNone {
      label = tooltip(in: environment)
    }
    let spinner = SpinnerFrames.braille.frame(0, in: charset)
    // The spinner takes the icon's place; a button with no icon gives it the key's cells,
    // or, with no key either, leads its label.
    let leadsWithSpinner = isBusy && (drawsIcon(in: charset) || keys.isEmpty)
    var runs: [ButtonRun] = []
    if environment.kindLooks.buttonDanger == .warnMark,
      look == .danger || look == .solidDanger
    {
      runs += markRuns(.warning, charset: charset, palette: palette)
    }
    let mark = leadsWithSpinner ? spinner : glyph
    if !mark.isNone {
      let text = mark.endsInGap ? String(mark.text.dropLast()) : mark.text
      runs.append(ButtonRun(text: text, style: palette.icon, spins: leadsWithSpinner))
      if label != nil {
        runs.append(ButtonRun(text: " ", style: palette.gap))
      }
    }
    if let label {
      let isHovered = environment.hoveredPart != nil && pointerInterest.contains(.hover)
      runs.append(
        ButtonRun(
          text: label,
          style: isHovered
            ? palette.hoveredLabel : palette.label,
          cutMark: cutsLabel ? charset.cutMark : nil))
    }
    if !keys.isEmpty {
      let key = keyText(environment)
      let cells = ButtonRun(text: key, style: palette.key).width
      var text = key
      var style = palette.key
      let spins = isBusy && !drawsKey(in: charset)
      if spins {
        let frame = spinner.text.trimmingCharacters(in: .whitespaces)
        text = frame + String(repeating: " ", count: max(0, cells - frame.count))
        style = palette.icon
      }
      if blanksKey {
        text = String(repeating: " ", count: cells)
      }
      runs.append(ButtonRun(text: "  ", style: palette.key))
      runs.append(ButtonRun(text: text, style: style, spins: spins))
    }
    if hasCaret {
      // Two cells after a label, one after a keycap.
      if !runs.isEmpty {
        runs.append(ButtonRun(text: keys.isEmpty ? "  " : " ", style: palette.key))
      }
      runs.append(ButtonRun(text: charset == .ascii ? "v" : "▾", style: palette.key))
    }
    return runs
  }

  /// The runs of the mark `icon` and the gap after it, none when the charset has no glyph
  /// for it.
  private func markRuns(
    _ icon: IconName, charset: Charset, palette: ButtonPalette
  ) -> [ButtonRun] {
    let glyph = icon.glyph(in: charset)
    guard !glyph.isNone else {
      return []
    }
    let text = glyph.endsInGap ? String(glyph.text.dropLast()) : glyph.text
    return [
      ButtonRun(text: text, style: palette.icon),
      ButtonRun(text: " ", style: palette.gap),
    ]
  }

  /// The chord as a keycap shows it: the keys' glyphs a cell apart, their words joined by
  /// hyphens in ASCII.
  private func keyText(_ environment: EnvironmentValues) -> String {
    let charset = environment.charset
    return KeyGlyph.keycapLabels(keys, in: charset, wording: environment.wording)
      .joined(separator: charset == .ascii ? "-" : " ")
  }
}

/// The view inside a button's body that declares its key, since only there is the tooltip
/// the key legend labels an icon button with known.
struct ButtonKeys<Content: View>: DescribedView, CopyForwardingView {
  var button: Button
  var help: String?
  var charset: Charset
  var content: Content

  var viewDescription: ViewDescription {
    ViewDescription(role: "buttonKeys")
  }

  var declaredKeys: [KeyDeclaration] {
    button.keyBindings(help: help, charset: charset)
  }

  var ownedKeys: [KeyPattern] {
    button.ownedKeys
  }

  /// A button scrolled out of sight keeps its key, so a list of actions longer than its
  /// window still answers each one's key.
  var keepsKeysWhileScrolledAway: Bool {
    true
  }

  var body: some View {
    content
  }

  init(
    button: Button, help: String?, charset: Charset, @ViewBuilder content: () -> Content
  ) {
    self.button = button
    self.help = help
    self.charset = charset
    self.content = content()
  }

  func receive(
    _ event: DescribedEvent, asking host: inout HostRequests
  ) -> EventDisposition {
    button.receive(event, asking: &host)
  }
}

// MARK: - Answers

extension PointerEvent {
  /// Whether a press is too soon after another to answer a question. The rest of a
  /// multiple click is no answer to the question it opened, also when the pointer slipped
  /// onto a button from the cell beside it.
  var isTooSoonToAnswer: Bool {
    isSoonAfterPress
  }
}

// MARK: - The environment

private enum HidesButtonKeysKey: EnvironmentKey {
  static let defaultValue = false
}

private enum WrapsButtonLabelsKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  /// Whether the buttons of this subtree draw no keycap, as a footer too narrow for them
  /// asks. Their keys stay bound.
  var hidesButtonKeys: Bool {
    get { self[HidesButtonKeysKey.self] }
    set { self[HidesButtonKeysKey.self] = newValue }
  }

  /// Whether a button too narrow for its cells takes more rows rather than lose the end of
  /// its label, as in a footer whose buttons are stacked.
  var wrapsButtonLabels: Bool {
    get { self[WrapsButtonLabelsKey.self] }
    set { self[WrapsButtonLabelsKey.self] = newValue }
  }
}
