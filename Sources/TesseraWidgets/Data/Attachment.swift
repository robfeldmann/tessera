@_spi(Kinds) import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// A file that goes with something else, such as work handed in or a picture beside a
/// note: its name, its type, its size, how its upload stands, and what can be done with it.
///
/// ```swift
/// Attachment("harbour-map.pdf", size: 2_400_000)
///   .state(.uploading(sent))
///   .onRemove { cancel() }
/// ```
///
/// It draws as ``TesseraCore/View/attachmentStyle(_:)`` says: a chip with everything on a
/// row where that fits, a pill for a file waiting to be sent, or a tile that shows the
/// file's type. Its buttons are those of ``actions(_:)``, then Retry where the upload
/// failed and ``onRetry(_:)`` says what that does, then a × where ``onRemove(_:)`` does.
///
/// An attachment with a button is one Tab stop: ← and → or `h` and `l` move over its
/// buttons, Enter and Space press the one under the cursor, Delete and Backspace remove a
/// removable one, and the key of a button presses it. Each of these acts once however long
/// it is held, so that a held Delete does not go on to the file that takes this one's
/// place. The cursor never starts on the ×: with no other button it stands on the name,
/// where Enter and Space go on to the view around it.
public struct Attachment: InteractiveKind, StatefulView, StyledView {
  package static var role: String { "attachment" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("name", \.name),
      KindProp("variant", \.variant),
      KindProp("fileExtension", \.fileExtension),
      KindProp("mime", \.mime),
      KindProp("size", \.size),
      KindProp("meta", \.detail),
      KindProp("blob", \.blob),
      KindProp("path", \.path),
      KindProp("state", \.phase),
      KindProp("progress", \.stateProgress),
      KindProp("error", \.stateReason),
      KindProp("removable", \.canRemove),
      KindProp("actions", \.describedActions),
    ]
  }

  /// The file's name.
  @_spi(Kinds) public var name: String
  /// The extension it shows as its type; by default the name's, else the media type's.
  @_spi(Kinds) public var fileExtension: String?
  /// The file's media type, which tells its type when neither the extension nor the name
  /// does.
  @_spi(Kinds) public var mime: String?
  /// The size in bytes.
  @_spi(Kinds) public var size: Int?
  /// The words in place of the size.
  @_spi(Kinds) public var detail: String?
  /// The SHA-256 of an image to draw as its thumbnail.
  @_spi(Kinds) public var blob: String?
  /// The file it stands for, in the program's files.
  @_spi(Kinds) public var path: String?
  /// How its upload stands.
  private var upload: AttachmentState?
  /// Whether it draws a × without ``onRemove(_:)``, for a host that removes it.
  @_spi(Kinds) public var isRemovable = false
  /// The icon buttons a host is asked to run, before those of the program.
  @_spi(Kinds) public var actions: [IconAct] = []

  private var programButtons: [AttachedButton] = []
  private var onAction: ((ActionName) -> Void)?
  private var onRemoveAction: (() -> Void)?
  private var onRetryAction: (() -> Void)?

  private var style = AttachmentStyle.automatic
  private var buttonStyle = ButtonStyle.automatic
  private var wording = Wording()

  /// The look the attachment is sent as.
  package var variant: AttachmentVariant? {
    style.variant
  }

  private var phase: AttachmentPhase? {
    upload?.phase
  }

  private var stateProgress: Double? {
    upload?.progress
  }

  private var stateReason: String? {
    upload?.reason
  }

  private var canRemove: Bool {
    isRemovable || onRemoveAction != nil
  }

  private var describedActions: [IconAct] {
    actions
      + programButtons.compactMap { attached in
        guard let button = attached.own, button.disabled == nil else {
          return nil
        }
        return IconAct(
          Self.action(of: attached), icon: button.icon,
          help: button.ownHelp ?? button.title)
      }
  }

  /// Where the cursor was moved to, which the graph holds per node.
  package var viewState = AttachmentCursor()

  /// The attachment as it draws.
  private var figures: AttachmentFigures {
    let shape = variant ?? .chip
    let separator = wording.decimalSeparator
    let words = wording.attachment
    let phase = phase ?? .idle
    let isBusy = phase == .uploading || phase == .processing
    let written = detail?.isEmpty == true ? nil : detail
    let meta =
      written ?? size.map { words.written(size: $0, decimalSeparator: separator) }
    let fraction = stateProgress.flatMap { $0.isNaN ? nil : min(max($0, 0), 1) }
    let reason = stateReason ?? ""
    return AttachmentFigures(
      variant: shape, name: name,
      type: AttachmentFigures.type(ext: fileExtension, name: name, mime: mime)
        ?? words.file,
      state: phase, meta: meta,
      activity: phase == .uploading ? words.uploading : written ?? words.processing,
      progress: isBusy ? fraction : nil,
      error: reason.isEmpty ? words.failed : reason, buttons: buttons, wording: wording)
  }

  /// The buttons in their order: those of the program, `Retry` and the ×.
  private var buttons: [AttachmentButton] {
    var buttons = actions.map {
      AttachmentButton(
        action: $0.action, title: $0.help ?? $0.action.name, icon: $0.icon)
    }
    for attached in programButtons {
      guard var button = attached.own else {
        continue
      }
      button.ownStyle = button.ownStyle ?? buttonStyle
      buttons.append(
        AttachmentButton(
          action: Self.action(of: attached),
          title: button.title
            ?? (button.icon == nil ? button.ownHelp ?? "" : ""),
          icon: button.icon,
          program: AttachmentProgramFace(
            look: button.look, role: button.role,
            keys: button.bindsKey ? button.keys : [],
            help: button.ownHelp, isBusy: button.isBusy, disabled: button.disabled)))
    }
    if phase == .error, onRetryAction != nil || onAction != nil {
      buttons.append(AttachmentButton(action: "retry", title: wording.attachment.retry))
    }
    if canRemove {
      buttons.append(
        AttachmentButton(
          action: "remove", title: wording.attachment.remove, isRemove: true))
    }
    return buttons
  }

  /// Whether anything runs when a button is pressed.
  private var isInteractive: Bool {
    onAction != nil || onRemoveAction != nil || onRetryAction != nil
      || !programButtons.isEmpty
  }

  package var takesFocus: Bool {
    isInteractive && !stops(of: buttons).isEmpty
  }

  package var keyBindings: [KeyDeclaration] {
    let buttons = buttons
    let stops = stops(of: buttons)
    guard isInteractive, !stops.isEmpty else {
      return []
    }
    let cursor = cursor(among: buttons)
    let legend = wording.legend
    var keys: [KeyDeclaration] = []
    func event(_ name: String, _ action: ActionName?) -> DescribedEvent {
      DescribedEvent(name: name, value: action.map { .string($0.name) })
    }
    func declare(
      _ code: KeyCode, _ label: String, _ name: String, _ action: ActionName?,
      priority: KeyLegendPriority,
      isListed: Bool = true
    ) {
      var declaration = KeyDeclaration(
        KeyPattern(code), label: label, event: event(name, action), priority: priority,
        isListed: isListed)
      declaration.actsOnce = true
      keys.append(declaration)
    }
    // Enter names what it does. The × takes the word of Delete, so the two share an entry.
    func label(of button: AttachmentButton) -> String {
      button.isRemove
        ? legend.remove : button.spokenTitle.map(legend.buttonTitle) ?? legend.press
    }
    // The name stands before the buttons, and is passed only while it is all there is
    // besides the ×. An arrow with nowhere to go is left to the view around this one.
    var canMoveBack = false
    let place = cursor.flatMap(stops.firstIndex)
    if let cursor, let place,
      place > 0 || buttons[cursor].isRemove && stops.count == 1
    {
      let action = place > 0 ? buttons[stops[place - 1]].action : nil
      keys += RowKeys.declarations(
        .left, label: legend.action, event: event("move", action), priority: 510)
      canMoveBack = true
    }
    let next = place.map { $0 + 1 } ?? 0
    if next < stops.count {
      let action = buttons[stops[next]].action
      keys += RowKeys.declarations(
        .right, label: legend.action, event: event("move", action), priority: 510,
        isListed: !canMoveBack)
    }
    if let cursor {
      let action = buttons[cursor].action
      let name = label(of: buttons[cursor])
      declare(.enter, name, "action", action, priority: 530)
      declare(.character(" "), name, "action", action, priority: 530, isListed: false)
    }
    if canRemove {
      // Named apart from a press of the ×, since it leaves the cursor where it is.
      declare(.delete, legend.remove, "delete", "remove", priority: 520)
      declare(
        .backspace, legend.remove, "delete", "remove", priority: 520, isListed: false)
    }
    // A key the program names for a button is that button's, before the keys above.
    let shortcuts = programShortcuts
    guard !shortcuts.isEmpty else {
      return keys
    }
    let taken = shortcuts.map(\.key)
    return shortcuts + keys.filter { !taken.contains($0.key) }
  }

  private var programShortcuts: [KeyDeclaration] {
    programButtons.compactMap { attached in
      guard let button = attached.own, button.disabled == nil,
        let pattern = button.ownedKeys.first
      else {
        return nil
      }
      let words = [button.title, button.ownHelp].compactMap(\.self).first { !$0.isEmpty }
      var declaration = KeyDeclaration(
        pattern,
        label: words.map(wording.legend.buttonTitle)
          ?? wording.legend.press,
        event: DescribedEvent(
          name: "action", value: .string(Self.action(of: attached).name)),
        priority: 520, isDrawn: true, isListed: !button.isBusy)
      declaration.actsOnce = true
      return declaration
    }
  }

  package var stateDescription: [String: DescriptionValue] {
    let buttons = buttons
    guard takesFocus else {
      return [:]
    }
    let cursor = cursor(among: buttons)
    return [
      "cursor": cursor.map { buttons[$0].action.descriptionValue } ?? .string("name")
    ]
  }

  package var pointerEvents: PointerInterest {
    !isInteractive || figures.buttons.isEmpty ? [] : [.hover, .presses]
  }

  public var body: some View {
    EnvironmentReader { environment in
      let figures = figures
      let isColored = environment.styleRoles.inputs.tier != .monochrome
      let picture =
        figures.variant == .tile && isColored
        ? blob.flatMap { environment.pictures[$0] } : nil
      let focus =
        environment.isFocused && takesFocus
        ? cursor(among: figures.buttons).map(AttachmentFocus.button) ?? .name : nil
      let leaf = AttachmentLeaf(
        figures: figures, hovered: environment.hoveredPart, focus: focus,
        link: environment.commonProps.link, hasPicture: picture != nil)
      if let picture {
        let size = PictureSize(width: picture.width, height: picture.height)
        AttachmentPictureLayout(size: size) {
          leaf
          if environment.drawsPictures {
            PlacedPicture(
              picture.transmission, width: picture.width,
              height: picture.height, natural: size)
          } else {
            AttachmentPlate(pixels: picture.pixels, size: size)
          }
        }
      } else {
        leaf
      }
    }
  }

  /// A file called `name`.
  ///
  /// - Parameters:
  ///   - name: The file's name, whose extension tells the type it shows. One too long for
  ///     its place wraps, or is cut in the middle with the extension left whole.
  ///   - size: How many bytes it holds, shown as `212 kB` or `2.4 MB`; with `nil` no size
  ///     is shown.
  public init(_ name: String, size: Int? = nil) {
    self.name = name
    self.size = size
  }

  /// The file `name`, `size` bytes long, of the media type `mime`.
  @_spi(Kinds) public init(_ name: String, size: Int? = nil, mime: String?) {
    self.name = name
    self.size = size
    self.mime = mime
  }

  /// The name a button of the builder goes by, from its place there.
  private static func action(of attached: AttachedButton) -> ActionName {
    let path = attached.id.base as? [_ViewSlot] ?? []
    return ActionName("action-\(path.map(\.description).joined(separator: "/"))")
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.attachmentStyle
    buttonStyle = environment.buttonStyle
    wording = environment.wording
  }

  package func reconcile(_ state: inout AttachmentCursor, isFocused: Bool) {
    guard isFocused else {
      state.place = nil
      return
    }
    let buttons = buttons
    let stops = stops(of: buttons)
    switch state.place {
    case .button(let action) where !stops.contains { buttons[$0].action == action }:
      state.place = .name
    // The button the cursor is shown on stays its place, so that its going is seen.
    case nil:
      state.place = cursor(among: buttons).map { .button(buttons[$0].action) }
    default:
      break
    }
  }

  package func receive(
    _ event: DescribedEvent, state: inout AttachmentCursor
  ) -> EventDisposition {
    switch event.name {
    case "delete":
      if state.place == .button("remove") {
        state.place = .name
      }
      return receive(DescribedEvent(name: "action", value: event.value))
    case "move":
      guard let value = event.value else {
        state.place = .name
        return .handled
      }
      guard case .string(let name) = value,
        let button = buttons.first(where: { $0.action.name == name })
      else {
        return .ignored
      }
      state.place = .button(button.action)
      return .handled
    default:
      let disposition = receive(event)
      if disposition == .handled, event.name == "action",
        let button = buttons.first(where: { event.action(among: [$0.action]) != nil }),
        !button.isDisabled
      {
        // The chip goes where a press was; off a ×, so that no second one follows.
        state.place = button.isRemove ? .name : .button(button.action)
      }
      return disposition
    }
  }

  /// This attachment with `detail` in place of its size: what a reader should know about
  /// it, such as `3 pages`.
  ///
  /// While a file is uploading, the words are hidden. While it is being read, they say what
  /// is being done. A failed file says why instead.
  ///
  /// - Parameter detail: The words; with `nil` or none, the size stands.
  public func detail(_ detail: String?) -> Self {
    setting(\.detail, detail)
  }

  /// This attachment as `state` says its upload stands. Without this it is at rest.
  ///
  /// - Parameter state: On its way, being read, arrived, or failed and why.
  public func state(_ state: AttachmentState) -> Self {
    setting(\.upload, state)
  }

  /// This attachment with a × that runs `action`, and with Delete and Backspace running it
  /// while the attachment is focused.
  ///
  /// The program takes the file out of what it shows; the attachment does not hide itself.
  public func onRemove(_ action: @escaping () -> Void) -> Self {
    setting(\.onRemoveAction, action)
  }

  /// This attachment with a Retry button, shown while its upload has failed, that runs
  /// `action`.
  public func onRetry(_ action: @escaping () -> Void) -> Self {
    setting(\.onRetryAction, action)
  }

  /// This attachment with `actions` among its buttons, before Retry and the ×.
  ///
  /// Each is a ``Button`` as anywhere else, with its title, icon, role, key, help, and
  /// being busy or disabled. A disabled one is dimmed and the cursor passes over it. Its
  /// key presses it while the attachment is focused, once a press.
  ///
  /// ```swift
  /// Attachment("harbour-map.pdf", size: 2_400_000)
  ///   .actions {
  ///     Button("Open") { open() }.keyboardShortcut("o")
  ///   }
  /// ```
  ///
  /// - Parameter actions: The buttons, in order.
  public func actions<Actions: ButtonContent>(
    @ViewBuilder _ actions: () -> Actions
  ) -> Self {
    setting(\.programButtons, _AttachedButtons(in: actions()).buttons)
  }

  /// This attachment with `ext` as the extension it shows and uses for its file family; a
  /// leading dot is dropped.
  @_spi(Kinds) public func fileExtension(_ ext: String?) -> Self {
    setting(\.fileExtension, ext)
  }

  /// This attachment with the image blob id `blob` as its thumbnail.
  @_spi(Kinds) public func blob(_ blob: String?) -> Self {
    setting(\.blob, blob)
  }

  /// This attachment with the file `path` it stands for.
  @_spi(Kinds) public func path(_ path: String?) -> Self {
    setting(\.path, path)
  }

  /// This attachment with a × a host answers, when `removable` is true.
  @_spi(Kinds) public func removable(_ removable: Bool = true) -> Self {
    setting(\.isRemovable, removable)
  }

  /// This attachment with the icon buttons `actions` before its ×, in order.
  @_spi(Kinds) public func actions(_ actions: [IconAct]) -> Self {
    setting(\.actions, actions)
  }

  /// This attachment calling `action` with the act a reader runs: `remove` for the × of a
  /// removable one, `retry` for the Retry of a failed one, or that of one of its actions.
  /// `remove` and `retry` are reserved: an action of the program takes another name.
  @_spi(Kinds) public func onAction(
    _ action: @escaping (_ action: ActionName) -> Void
  ) -> Self {
    setting(\.onAction, action)
  }

  /// The places among `buttons` the cursor stops at: all but the disabled ones.
  private func stops(of buttons: [AttachmentButton]) -> [Int] {
    buttons.indices.filter { !buttons[$0].isDisabled }
  }

  /// The button under the cursor among `buttons`, or `nil` while it stands on the name.
  /// Before it has a place it is the Retry of a failed file, else the first button that
  /// removes nothing.
  private func cursor(among buttons: [AttachmentButton]) -> Int? {
    let stops = stops(of: buttons)
    switch viewState.place {
    case .button(let action):
      return stops.first { buttons[$0].action == action }
    case .name:
      return nil
    case nil:
      if phase == .error,
        let retry = stops.first(where: { buttons[$0].action == "retry" })
      {
        return retry
      }
      return stops.first { !buttons[$0].isRemove }
    }
  }

  private func plan(in size: TerminalSize, charset: Charset) -> AttachmentPlan {
    // Whether `surface` paints moves no cell.
    figures.plan(width: size.columns, charset: charset, isFilled: true)
  }

  package func hoverPart(at pointer: PointerEvent) -> Int? {
    guard isInteractive else {
      return nil
    }
    let buttons = figures.buttons
    let targets = plan(in: pointer.size, charset: pointer.charset).targets
    return targets.firstIndex {
      $0.rect.contains(pointer.position) && !buttons[$0.button].isDisabled
    }
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    guard isInteractive else {
      return []
    }
    let buttons = figures.buttons
    return plan(in: size, charset: charset).targets.map {
      let button = buttons[$0.button]
      var props = ["act": button.action.descriptionValue]
      props["disabled"] = button.program?.disabled?.descriptionValue
      return DescribedPart(
        role: "button", label: button.spokenTitle ?? wording.legend.press, rect: $0.rect,
        props: props)
    }
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let action = plan(in: pointer.size, charset: pointer.charset)
      .button(at: pointer.position)
      .map { figures.buttons[$0].action.name }
    let press = action.map { DescribedEvent(name: "press", value: .string($0)) }
    switch pointer.kind {
    case .press(.left):
      return press
    case .release(.left), .release(nil):
      guard pointer.isOnPressedView, let action, pointer.pressEvent == press else {
        return nil
      }
      return DescribedEvent(name: "action", value: .string(action))
    default:
      return nil
    }
  }

  // A further press of the click that acted presses nothing that took this one's place.
  package func activates(by event: DescribedEvent) -> Bool {
    event.name == "action"
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    guard isInteractive else {
      return .ignored
    }
    // The press is taken so that its release runs the act.
    if event.name == "press" {
      return .handled
    }
    let buttons = buttons
    guard let action = event.action(among: buttons.map(\.action)),
      let button = buttons.first(where: { $0.action == action })
    else {
      return .ignored
    }
    // A button that cannot be pressed keeps the press from the views around it.
    guard !button.isDisabled, button.program?.isBusy != true else {
      return .handled
    }
    if button.program != nil {
      programButtons.first { Self.action(of: $0) == action }?.own?.action?()
    } else {
      if action == "remove" {
        onRemoveAction?()
      } else if action == "retry" {
        onRetryAction?()
      }
      onAction?(action)
    }
    return .handled
  }
}

/// What an ``Attachment`` keeps for itself: where its cursor is.
package struct AttachmentCursor: Equatable, Sendable {
  enum Place: Equatable, Sendable {
    case button(ActionName)
    case name
  }

  /// `nil` while nothing has settled it.
  var place: Place?
}
