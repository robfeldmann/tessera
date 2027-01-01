import TesseraCore
import TesseraTerminalInput

/// What the builder of a field's buttons takes: ``Button``s, alone or under `if`, `switch`
/// and `ForEach`.
///
/// ```swift
/// Editor(text: $draft)
///   .buttons {
///     if isSending {
///       Button("Stop", role: .destructive) { stop() }
///     } else {
///       Button("Send", role: .primary) { send() }
///     }
///   }
/// ```
///
/// A field draws its buttons itself, in its own rows, so it takes no other view.
public protocol ButtonContent: View {
  /// The buttons, for the field that draws them.
  func _attachedButtons() -> _AttachedButtons
}

/// The buttons of a ``ButtonContent``, which only Tessera reads.
public struct _AttachedButtons {
  package let buttons: [AttachedButton]

  /// The buttons `content` holds, in order, each known by its place in the builder.
  package init(in content: some View) {
    var found: [AttachedButton] = []
    Self.collect(content, at: [], into: &found)
    Self.shareKeys(of: &found)
    buttons = found
  }

  /// Leaves a key that several enabled buttons name to the first of them. The others don't
  /// show it, since it doesn't press them, and keep its cells, so that nothing moves when
  /// the first is disabled or enabled.
  private static func shareKeys(of buttons: inout [AttachedButton]) {
    guard buttons.count > 1 else {
      return
    }
    var taken: [KeyPattern] = []
    for index in buttons.indices {
      guard case .own(var button) = buttons[index].content, button.disabled == nil,
        let key = button.ownedKeys.first
      else {
        continue
      }
      if taken.contains(key) {
        button.bindsKey = false
        // A busy button draws its spinner in the cells of its key.
        button.blanksKey = !button.isBusy
        buttons[index].content = .own(button)
      } else {
        taken.append(key)
      }
    }
  }

  private static func collect(
    _ view: some View, at path: [_ViewSlot], into found: inout [AttachedButton]
  ) {
    if let button = view as? Button {
      found.append(AttachedButton(id: AnyHashable(path), content: .own(button)))
    } else if let structural = view as? any _StructuralView {
      structural._visitChildren(in: EnvironmentValues(), environmentOverrides: []) {
        collect($0.view, at: path + [$0.slot], into: &found)
      }
    }
  }
}

extension Button: ButtonContent {
  public func _attachedButtons() -> _AttachedButtons { _AttachedButtons(in: self) }
}

extension EmptyView: ButtonContent {
  public func _attachedButtons() -> _AttachedButtons { _AttachedButtons(in: self) }
}

extension TupleView: ButtonContent where repeat each Content: ButtonContent {
  public func _attachedButtons() -> _AttachedButtons { _AttachedButtons(in: self) }
}

extension Optional: ButtonContent where Wrapped: ButtonContent {
  public func _attachedButtons() -> _AttachedButtons { _AttachedButtons(in: self) }
}

extension ConditionalView: ButtonContent
where TrueContent: ButtonContent, FalseContent: ButtonContent {
  public func _attachedButtons() -> _AttachedButtons { _AttachedButtons(in: self) }
}

extension ForEach: ButtonContent where Content: ButtonContent {
  public func _attachedButtons() -> _AttachedButtons { _AttachedButtons(in: self) }
}

/// A button attached to an input or an editor.
package struct AttachedButton {
  enum Content {
    /// A button of the program, which runs its own action.
    case own(Button)
    /// A button a host sent, whose press calls the field's `onAction` with its act.
    case sent(EditorButton)
  }

  /// Which button this is from one value of the field to the next.
  let id: AnyHashable
  fileprivate(set) var content: Content

  /// The button, when it is one of the program's.
  var own: Button? {
    if case .own(let button) = content { button } else { nil }
  }

  /// The tooltip, which also names a button that shows only an icon.
  var help: String? {
    switch content {
    case .own(let button): button.ownHelp
    case .sent(let button): button.help
    }
  }

  /// Whether the button's key comes before the field's own.
  ///
  /// The program chose the key of its own button and its action, so Enter on `Send` sends
  /// where the field would break the line.
  var claimsKey: Bool {
    if case .own = content { true } else { false }
  }

  /// The buttons a host sent, each known by its place.
  static func sent(_ buttons: [EditorButton]) -> [Self] {
    buttons.enumerated().map {
      Self(id: AnyHashable($0.offset), content: .sent($0.element))
    }
  }
}

extension AttachedButton {
  /// The name a button of a builder goes by where acts are told apart by name, from its
  /// place there.
  var actionByPlace: ActionName {
    let path = id.base as? [_ViewSlot] ?? []
    return ActionName("action-\(path.map(\.description).joined(separator: "/"))")
  }
}

extension [AttachedButton] {
  private static func act(at index: Int) -> ActionName { ActionName("button-\(index)") }

  /// The keys the program names for its buttons, each pressing its button once a press,
  /// for a view that draws the buttons itself and has the keys.
  func shortcutDeclarations(in wording: Wording) -> [KeyDeclaration] {
    compactMap { attached in
      guard let button = attached.own, button.disabled == nil,
        let pattern = button.ownedKeys.first
      else {
        return nil
      }
      let words = [button.title, button.ownHelp].compactMap(\.self).first { !$0.isEmpty }
      var declaration = KeyDeclaration(
        pattern,
        label: words.map(wording.legend.buttonTitle) ?? wording.legend.press,
        event: DescribedEvent(
          name: "action", value: .string(attached.actionByPlace.name)),
        priority: 520, isDrawn: true, isListed: !button.isBusy)
      declaration.actsOnce = true
      return declaration
    }
  }

  /// The buttons as they are described, each in the style it draws in and with the key it
  /// shows in a field that `typesText` or not. A button of the program is described by an
  /// act that names its place.
  func described(in style: ButtonStyle, typesText: Bool) -> [EditorButton] {
    enumerated().map { index, attached in
      switch attached.content {
      case .sent(let button):
        return button.styled(style)
      case .own(let button):
        var described = EditorButton(
          Self.act(at: index), text: button.title, icon: button.icon, role: button.role,
          style: button.ownStyle ?? style)
        described.keys =
          button.blanksKey ? [] : button.leavingKeys(toTyping: typesText).keys
        described.help = button.ownHelp
        described.disabled = button.disabled
        described.isBusy = button.isBusy
        return described
      }
    }
  }

  /// The place of the button a described `event` presses.
  func index(of event: DescribedEvent) -> Int? {
    let acts = enumerated().map { index, attached in
      switch attached.content {
      case .own: Self.act(at: index)
      case .sent(let button): button.action
      }
    }
    return event.action(among: acts).flatMap { acts.firstIndex(of: $0) }
  }
}

extension Button {
  /// This button of the program as a field draws it: in the field's `style` where it has
  /// none of its own, and inert when the field is.
  ///
  /// A key that never reaches the button is taken off it, as ``leavingKeys(toTyping:)``
  /// says.
  func attached(
    style: ButtonStyle, wording: Wording, fieldDisabled: Disabling?, typesText: Bool
  ) -> Self {
    var button = leavingKeys(toTyping: typesText)
    // The button is measured outside the graph, where it takes nothing from around it.
    button.ownStyle = ownStyle ?? style
    button.wording = wording
    button.disabled = fieldDisabled ?? disabled
    return button
  }

  /// This button without its key, neither shown nor bound, when the key never reaches a
  /// button of a field: Tab and Shift-Tab, which move the focus, and, in a field that
  /// `typesText`, a character.
  fileprivate func leavingKeys(toTyping typesText: Bool) -> Self {
    guard let key = KeyPattern(chord: keys), key.modifiers.subtracting(.shift).isEmpty
    else {
      return self
    }
    switch key.code {
    case .tab: return setting(\.keys, [])
    case .character where typesText: return setting(\.keys, [])
    default: return self
    }
  }
}
