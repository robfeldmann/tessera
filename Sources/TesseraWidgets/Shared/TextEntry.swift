import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// The editable text of a kind: what the program gave it, what a person may do to it, and
/// how a key, a paste, a press or a surface's own event changes it.
///
/// The text is the program's. A person's edit is handed to the program as an
/// ``Outcome/changed(_:)`` text, and the text drawn next is whatever the program answers
/// with; the caret follows it there. The kind's node keeps only a ``TextEntryState``.
///
/// A kind builds one from its props in its body, its keys and its `receive`, and
///
/// - keeps a ``TextEntryState``, made from the entry and brought up to date with
///   ``reconcile(_:isFocused:)``;
/// - returns ``event(for:state:)`` from `describedEvent(for:)`, declares ``keys``, and hands
///   what it receives to ``receive(_:state:)``;
/// - draws, and finds the character under the pointer, with a ``TextEntryDrawing``.
///
/// What a kind adds around the text, a clear mark or a list under it, stays the kind's.
package struct TextEntry: Equatable {
  /// What a person may do to the text.
  package enum Access: Equatable, Sendable {
    /// Read, move, select and edit it.
    case edits
    /// Nothing by key: a mode whose keys are the program's commands moves the caret by the
    /// props alone.
    case none
    /// Read, move and select.
    case reads
  }

  /// What an event did.
  package enum Outcome: Equatable, Sendable {
    /// The person made the text this one, for the program to take or not.
    case changed(String)
    /// The event was the text's to handle, and the text is as it was.
    case handled
    /// The event is not the text's, so its key goes on to whatever holds the kind.
    case ignored
    /// The person hands the text over as finished.
    case submitted
  }

  /// The key that shows a secret, or hides it.
  private static let revealKey = KeyPattern(.character("r"), modifiers: .control)

  /// The release of a letter typed into a secret, which is taken and does nothing.
  private static let typedRelease = DescribedEvent(name: "release", isSecret: true)

  /// The text the program gave.
  package var text: String
  /// How the text is divided into rows, how long it may be, and what Enter does.
  package var rules = TextEditRules()
  /// What a person may do to it.
  package var access = Access.edits
  /// The caret the program gave, a UTF-16 offset. It moves the caret when it changes.
  package var cursor: Int?
  /// The end of the selection opposite the caret the program gave, a UTF-16 offset.
  package var anchor: Int?
  /// A completion of the text, which Right takes at the end of it.
  package var ghost: String?
  /// Whether the text is a secret: it is laid out as dots until it is revealed, and no
  /// described event, state or prop says what it is.
  package var isSecret = false
  /// Whether the program shows a secret's text. It shows or hides it when it changes.
  package var isRevealed = false

  /// The keys the text handles, each labelled for the key legend.
  package var keys: [KeyDeclaration] {
    guard access != .none else {
      return []
    }
    var keys: [KeyDeclaration] = []
    for binding in TextEditKeys.bindings(for: rules) {
      let event = TextEntryEvent.edit(binding.command)
      if access == .edits || !event.changesText {
        keys.append(
          KeyDeclaration(
            binding.key, label: binding.label, event: event.described(isSecret: isSecret),
            isListed: binding.isListed))
      }
    }
    if isSecret {
      keys.append(
        KeyDeclaration(
          Self.revealKey, label: "show or hide", event: DescribedEvent(name: "reveal")))
    }
    return keys
  }

  /// An entry of `text`.
  package init(_ text: String) {
    self.text = text
  }

  /// The text as a description says it: a secret as its dots, whether or not it is revealed.
  package static func described(_ text: String, isSecret: Bool) -> String {
    isSecret ? String(repeating: "•", count: text.count) : text
  }

  /// The offset in UTF-8 bytes of `offset`, a UTF-16 one, or the nearest end of the text.
  static func byteOffset(ofUTF16 offset: Int, in text: String) -> Int {
    let units = text.utf16
    let index =
      units.index(units.startIndex, offsetBy: max(offset, 0), limitedBy: units.endIndex)
      ?? units.endIndex
    return text.utf8.distance(from: text.startIndex, to: index)
  }

  /// Whether the text draws as dots.
  package func isMasked(_ state: TextEntryState) -> Bool {
    isSecret && !state.isRevealed
  }

  /// The text laid out as it draws.
  package func layout(_ state: TextEntryState, mask: Character = "•") -> TextEditLayout {
    isMasked(state)
      ? TextEditLayout(masking: text, with: mask)
      : TextEditLayout(text, lines: rules.lines)
  }

  // MARK: State

  /// Brings the node's state up to date with the program's text and props. A text of one row
  /// that is not focused reads from its start, so the scroll is forgotten there.
  package func reconcile(_ state: inout TextEntryState, isFocused: Bool) {
    settle(&state)
    state.isFocused = isFocused
    if !isFocused, rules.lines == .single {
      state.edit.scrollToStart()
    }
  }

  /// Scrolls by the least that shows the caret in `size` cells.
  package func revealCaret(_ state: inout TextEntryState, size: TerminalSize) {
    state.edit.revealCaret(in: layout(state), size: size)
  }

  /// Takes the program's text and those of its props that changed since `state` last saw
  /// them. A prop that stays as it was moves nothing, so a caret the program placed once is
  /// the person's from then on.
  package func settle(_ state: inout TextEntryState) {
    if state.text != text {
      state.edit.follow(text, from: state.text)
      state.text = text
    }
    let given = TextEntryState.Given(
      cursor: cursor, anchor: anchor, isRevealed: isRevealed)
    guard given != state.given else {
      return
    }
    let last = state.given
    state.given = given
    if given.isRevealed != last.isRevealed {
      state.isRevealed = given.isRevealed
    }
    guard given.cursor != last.cursor || given.anchor != last.anchor else {
      return
    }
    let caret =
      given.cursor.map { Self.byteOffset(ofUTF16: $0, in: text) } ?? state.edit.cursor
    let anchor = given.anchor.map { Self.byteOffset(ofUTF16: $0, in: text) } ?? caret
    state.edit.select(anchor: anchor, cursor: caret, in: text)
  }

  /// What the node's state says in a description: where the caret and the selection's other
  /// end stand, in characters, and whether a secret shows. Never the text.
  package func stateDescription(_ state: TextEntryState) -> [String: DescriptionValue] {
    var state = state
    settle(&state)
    var described: [String: DescriptionValue] = [
      "cursor": .integer(TextEditState.characters(before: state.edit.cursor, in: text))
    ]
    if !state.edit.selection.isEmpty {
      described["anchor"] = .integer(
        TextEditState.characters(before: state.edit.anchor, in: text))
    }
    if isSecret {
      described["shown"] = .bool(state.isRevealed)
    }
    return described
  }

  // MARK: Events

  /// The event a key or a paste sends the text, or `nil` when it is not the text's.
  ///
  /// A focused view is asked before the program is, so a letter typed here never runs the
  /// program's shortcut of that letter, and a key with no event here goes on to it. A
  /// secret also takes the release of a letter it was typed, so no record holds that.
  package func event(for input: InputEvent, state: TextEntryState) -> DescribedEvent? {
    guard access != .none else {
      return nil
    }
    let event: TextEntryEvent
    switch input {
    case .paste(let text):
      event = .edit(.paste(text))
    case .key(var key):
      if isSecret, access == .edits, key.kind == .release {
        key.kind = .press
        guard case .insert? = TextEditKeys.command(for: key, rules: rules) else {
          return nil
        }
        return Self.typedRelease
      }
      if isSecret, key.kind != .release, Self.revealKey.matches(TextEditKeys.chord(key)) {
        return DescribedEvent(name: "reveal")
      }
      guard let command = TextEditKeys.command(for: key, rules: rules) else {
        return nil
      }
      event = .edit(completion(for: command, state: state) ?? command)
    default:
      return nil
    }
    guard access == .edits || !event.changesText else {
      return nil
    }
    return event.described(isSecret: isSecret)
  }

  /// The event of a press before the character at `place`, counted as a reader counts them.
  package func place(_ place: Int) -> DescribedEvent {
    TextEntryEvent.place(place).described(isSecret: isSecret)
  }

  /// The event that shows a secret, or hides it when `state` shows it.
  package func toggleReveal(_ state: TextEntryState) -> DescribedEvent {
    TextEntryEvent.reveal(!state.isRevealed).described(isSecret: isSecret)
  }

  /// The insertion of the ghost, when `command` goes right from the end of the text.
  private func completion(
    for command: TextEditCommand, state: TextEntryState
  ) -> TextEditCommand? {
    guard command == .move(.characterForward, extending: false), access == .edits,
      let ghost, !ghost.isEmpty
    else {
      return nil
    }
    var state = state
    settle(&state)
    return state.isAtEnd ? .insert(ghost) : nil
  }

  /// Does what `event` says to `state`, and answers what came of the text.
  package func receive(
    _ event: DescribedEvent, state: inout TextEntryState
  ) -> Outcome {
    if event == Self.typedRelease {
      return .handled
    }
    guard let event = TextEntryEvent(event), access == .edits || !event.changesText else {
      return .ignored
    }
    settle(&state)
    switch event {
    case .reveal, .toggleReveal:
      guard isSecret else {
        return .ignored
      }
      state.isRevealed =
        event == .toggleReveal ? !state.isRevealed : event == .reveal(true)
      return .handled
    case .place(let place):
      let offset = TextEditState.offset(ofCharacter: place, in: text)
      state.edit.select(anchor: offset, cursor: offset, in: text)
      return .handled
    case .replace(let new):
      return new == text ? .handled : changed(to: new, state: &state)
    case .edit(let command):
      var new = text
      switch state.edit.perform(command, on: &new, rules: rules) {
      case .edited:
        state.text = new
        return .changed(new)
      case .handled:
        return .handled
      case .ignored:
        return .ignored
      case .submitted:
        return .submitted
      }
    }
  }

  private func changed(to new: String, state: inout TextEntryState) -> Outcome {
    state.edit.follow(new, from: text)
    state.text = new
    return .changed(new)
  }
}

/// What a node keeps for a ``TextEntry``: the caret, the selection, the scroll, and whether
/// a secret shows. The text in it is the one the caret was last placed in, which tells how
/// the caret follows the program's answer; it is not the value.
package struct TextEntryState: Equatable, Sendable {
  /// The props the program last gave.
  struct Given: Equatable, Sendable {
    var cursor: Int?
    var anchor: Int?
    var isRevealed: Bool
  }

  /// The caret, the selection and the scroll.
  package internal(set) var edit: TextEditState
  /// The text the caret was last placed in.
  package internal(set) var text: String
  /// Whether a secret's text shows.
  package internal(set) var isRevealed: Bool
  /// Whether the node has focus, which decides what part of the text shows.
  package internal(set) var isFocused = false

  var given: Given

  /// Whether the caret stands at the end of the text with nothing selected.
  package var isAtEnd: Bool {
    edit.selection.isEmpty && edit.cursor == text.utf8.count
  }

  /// What a node keeps for `entry` before anything happened to it.
  package init(_ entry: TextEntry) {
    edit = TextEditState(text: entry.text)
    text = entry.text
    isRevealed = entry.isRevealed
    given = Given(cursor: nil, anchor: nil, isRevealed: entry.isRevealed)
    entry.settle(&self)
  }
}
