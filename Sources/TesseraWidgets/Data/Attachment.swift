@_spi(Kinds) import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// A file that goes with something else, such as work handed in or a picture beside a
/// note: its name, its type, its size and how its upload stands (`attachment`).
///
/// It draws as ``TesseraCore/View/attachmentStyle(_:)`` says: a chip with everything on a
/// row where that fits, a pill for a file waiting to be sent, or a tile that shows the
/// picture. The ×, the Retry of a failed one and each of its actions run an act when the
/// pointer is let go on them. It opens no file; with the `link` modifier its name is a
/// link the terminal opens. The program hands a tile's picture over with
/// ``TesseraCore/View/pictures(_:)``.
///
/// One that runs acts and has a button is one Tab stop: ← and → or `h` and `l` move over
/// its buttons, Enter and Space press the one under the cursor, and Delete and Backspace
/// remove a removable one. The cursor never starts on the ×: with no other button it
/// stands on the name, where Enter and Space go on to the program.
///
/// ```swift
/// Attachment("harbour.png", size: 212_000)
///   .blob(harbour.id)
///   .state(.uploading)
///   .progress(sent)
///   .removable()
///   .onAction { act in handle(act) }
/// ```
@_spi(Kinds) public struct Attachment: InteractiveKind, StatefulView, StyledView {
  package static var role: String { "attachment" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("name", \.name),
      KindProp("variant", \.variant),
      KindProp("fileExtension", \.fileExtension),
      KindProp("mime", \.mime),
      KindProp("size", \.size),
      KindProp("meta", \.meta),
      KindProp("blob", \.blob),
      KindProp("path", \.path),
      KindProp("state", \.state),
      KindProp("progress", \.progress),
      KindProp("error", \.error),
      KindProp("removable", \.isRemovable),
      KindProp("actions", \.actions),
    ]
  }

  /// The file's name, also its tooltip and accessible name.
  public var name: String
  /// The extension it shows as its type; by default the name's, else the MIME type's.
  public var fileExtension: String?
  /// The file's media type, which tells its type when neither the extension nor the name
  /// does.
  public var mime: String?
  /// The size in bytes.
  public var size: Int?
  /// The meta line at rest, in place of the size.
  public var meta: String?
  /// The blob id of the thumbnail of an image file.
  public var blob: String?
  /// The file on the program's machine, which a surface that can open it offers.
  public var path: String?
  /// How the upload stands.
  public var state: AttachmentState?
  /// The progress while busy, from 0 to 1.
  public var progress: Double?
  /// What went wrong, shown in the error state.
  public var error: String?
  /// Whether it has a × that runs the `remove` act.
  public var isRemovable = false
  /// The icon buttons before the ×, in order.
  public var actions: [IconAct] = []

  private var style = AttachmentStyle.automatic
  /// The words of the environment the view sits in.
  private var wording = Wording()

  /// The look the attachment is sent as.
  package var variant: AttachmentVariant? {
    style.variant
  }

  private var onAction: ((ActionName) -> Void)?

  /// Where the cursor was moved to, which the graph holds per node.
  package var viewState = AttachmentCursor()

  /// The attachment as it draws.
  private var figures: AttachmentFigures {
    let shape = variant ?? .chip
    let separator = wording.decimalSeparator
    let wording = wording.attachment
    let state = state ?? .idle
    let isBusy = state == .uploading || state == .processing
    let words = meta?.isEmpty == true ? nil : meta
    let meta =
      words ?? size.map { wording.written(size: $0, decimalSeparator: separator) }
    let fraction = progress.flatMap { $0.isNaN ? nil : min(max($0, 0), 1) }
    let error = error ?? ""
    return AttachmentFigures(
      variant: shape, name: name,
      type: AttachmentFigures.type(ext: fileExtension, name: name, mime: mime)
        ?? wording.file,
      state: state, meta: meta,
      activity: state == .uploading ? wording.uploading : words ?? wording.processing,
      progress: isBusy ? fraction : nil,
      error: error.isEmpty ? wording.failed : error, buttons: buttons)
  }

  /// The buttons in their order: those of the program, `Retry` and the ×.
  private var buttons: [AttachmentButton] {
    // A tile has no room for the program's actions.
    var buttons =
      variant == .tile
      ? []
      : actions.map {
        AttachmentButton(
          action: $0.action, title: $0.help ?? $0.action.name, icon: $0.icon)
      }
    if state == .error {
      buttons.append(AttachmentButton(action: "retry", title: wording.attachment.retry))
    }
    if isRemovable {
      buttons.append(
        AttachmentButton(
          action: "remove", title: wording.attachment.remove, isRemove: true))
    }
    return buttons
  }

  package var takesFocus: Bool {
    onAction != nil && !buttons.isEmpty
  }

  package var keyBindings: [KeyDeclaration] {
    let buttons = buttons
    guard onAction != nil, !buttons.isEmpty else {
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
      keys.append(
        KeyDeclaration(
          KeyPattern(code), label: label, event: event(name, action), priority: priority,
          isListed: isListed))
    }
    // Enter names what it does. The × takes the word of Delete, so the two share an entry.
    func label(of button: AttachmentButton) -> String {
      button.isRemove ? legend.remove : legend.buttonTitle(button.title)
    }
    // The name stands before the buttons, and is passed only while it is all there is
    // besides the ×. An arrow with nowhere to go is left to the view around this one.
    var canMoveBack = false
    if let cursor, cursor > 0 || buttons[cursor].isRemove && buttons.count == 1 {
      let action = cursor > 0 ? buttons[cursor - 1].action : nil
      keys += RowKeys.declarations(
        .left, label: legend.action, event: event("move", action), priority: 510)
      canMoveBack = true
    }
    let next = cursor.map { $0 + 1 } ?? 0
    if next < buttons.count {
      let action = buttons[next].action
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
    if isRemovable {
      // Named apart from a press of the ×, since it leaves the cursor where it is.
      declare(.delete, legend.remove, "delete", "remove", priority: 520)
      declare(
        .backspace, legend.remove, "delete", "remove", priority: 520, isListed: false)
    }
    return keys
  }

  package var stateDescription: [String: DescriptionValue] {
    let buttons = buttons
    guard onAction != nil, !buttons.isEmpty else {
      return [:]
    }
    let cursor = cursor(among: buttons)
    return [
      "cursor": cursor.map { buttons[$0].action.descriptionValue } ?? .string("name")
    ]
  }

  package var pointerEvents: PointerInterest {
    onAction == nil || figures.buttons.isEmpty ? [] : [.hover, .presses]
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

  /// The file `name`, `size` bytes long, of the MIME type `mime`.
  public init(_ name: String, size: Int? = nil, mime: String? = nil) {
    self.name = name
    self.size = size
    self.mime = mime
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.attachmentStyle
    wording = environment.wording
  }

  package func reconcile(_ state: inout AttachmentCursor, isFocused: Bool) {
    guard isFocused else {
      state.place = nil
      return
    }
    let buttons = buttons
    switch state.place {
    case .button(let action) where !buttons.contains { $0.action == action }:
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
        let button = buttons.first(where: { event.action(among: [$0.action]) != nil })
      {
        // The chip goes where a press was; off a ×, so that no second one follows.
        state.place = button.isRemove ? .name : .button(button.action)
      }
      return disposition
    }
  }

  /// This attachment with `ext` as the extension it shows and uses for its file family; a
  /// leading dot is dropped.
  public func fileExtension(_ ext: String?) -> Self {
    setting(\.fileExtension, ext)
  }

  /// This attachment with `meta` as its meta line at rest.
  public func meta(_ meta: String?) -> Self {
    setting(\.meta, meta)
  }

  /// This attachment with the image blob id `blob` as its thumbnail.
  public func blob(_ blob: String?) -> Self {
    setting(\.blob, blob)
  }

  /// This attachment with the file `path` it stands for.
  public func path(_ path: String?) -> Self {
    setting(\.path, path)
  }

  /// This attachment as `state`: what is under way, that it arrived, or why it failed.
  public func state(_ state: AttachmentState) -> Self {
    setting(\.state, state)
  }

  /// This attachment `progress` of the way through, for the busy states; values outside 0
  /// to 1 are clamped. With `nil` a spinner shows work whose end is not known.
  public func progress(_ progress: Double?) -> Self {
    setting(\.progress, progress)
  }

  /// This attachment with `message` to report a failure, shown while the state is the
  /// error one.
  public func error(_ message: String?) -> Self {
    setting(\.error, message)
  }

  /// This attachment with a × that runs the `remove` act when `removable` is true.
  public func removable(_ removable: Bool = true) -> Self {
    setting(\.isRemovable, removable)
  }

  /// This attachment with the icon buttons `actions` before its ×, in order.
  public func actions(_ actions: [IconAct]) -> Self {
    setting(\.actions, actions)
  }

  /// This attachment calling `action` with the act a reader runs: `remove` for the × of a
  /// removable one, `retry` for the Retry of a failed one, or that of one of its actions.
  /// `remove` and `retry` are reserved: an action of the program takes another name.
  public func onAction(_ action: @escaping (_ action: ActionName) -> Void) -> Self {
    setting(\.onAction, action)
  }

  /// The button under the cursor among `buttons`, or `nil` while it stands on the name.
  /// Before it has a place it is the Retry of a failed file, else the first button that
  /// removes nothing.
  private func cursor(among buttons: [AttachmentButton]) -> Int? {
    switch viewState.place {
    case .button(let action):
      return buttons.firstIndex { $0.action == action }
    case .name:
      return nil
    case nil:
      if state == .error, let retry = buttons.firstIndex(where: { $0.action == "retry" })
      {
        return retry
      }
      return buttons.firstIndex { !$0.isRemove }
    }
  }

  private func plan(in size: TerminalSize, charset: Charset) -> AttachmentPlan {
    // Whether `surface` paints moves no cell.
    figures.plan(width: size.columns, charset: charset, isFilled: true)
  }

  package func hoverPart(at pointer: PointerEvent) -> Int? {
    guard onAction != nil else {
      return nil
    }
    return plan(in: pointer.size, charset: pointer.charset).targets.firstIndex {
      $0.rect.contains(pointer.position)
    }
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    guard onAction != nil else {
      return []
    }
    let buttons = figures.buttons
    return plan(in: size, charset: charset).targets.map {
      DescribedPart(
        role: "button", label: buttons[$0.button].title, rect: $0.rect,
        props: ["act": buttons[$0.button].action.descriptionValue])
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

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    guard let onAction else {
      return .ignored
    }
    var acts = actions.map(\.action)
    if isRemovable {
      acts.append("remove")
    }
    if state == .error {
      acts.append("retry")
    }
    // The press is taken so that its release runs the act.
    if event.name == "press" {
      return .handled
    }
    guard let action = event.action(among: acts) else {
      return .ignored
    }
    onAction(action)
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
