@_spi(Kinds) import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// The editable text of a kind: what the program gave it, what a person may do to it, and
/// how a key, a paste, a press or a surface's own event changes it.
///
/// The text is the program's. A person's edit is handed to the program as an
/// ``Outcome/changed(_:)`` text, and the text drawn next is whatever the program answers
/// with; the caret follows it there. The kind's node keeps only a ``TextEntryState``.
///
/// The answer is due before the next event, which is how the runtime works: every event runs
/// the program's update and the graph's before the next one is read. The next edit builds on
/// the text the program gives, never on one it did not take. When that is the text from
/// before the edit:
///
/// - after a deletion with nothing selected, the caret goes past what the deletion took, in
///   the direction it took it, so Backspace and Delete step over a separator the program
///   puts back;
/// - after an edit that changed only the case of letters, the caret goes on, since a program
///   that keeps one case answers so;
/// - after any other edit, the edit is refused, and the caret and the selection go back to
///   where they were.
///
/// A program that answers later still, with exactly the text last sent, finds the caret
/// where that edit left it, unless the person did something since. A text sent before that
/// one may arrive first.
///
/// A person takes back and makes again their own edits of the text, which the node keeps as a
/// ``TextEditHistory``. Going back hands the program a text as any edit does. The history
/// fits the text the program holds or it is dropped: a refused edit leaves the history from
/// before it, and any text the entry did not send leaves none. A secret and a code keep no
/// history, so nothing of either outlives its deletion.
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
    /// Nothing at all, and a secret is dots even where it was revealed.
    case disabled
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

  /// A paste into a secret that cannot be edited, which is taken and does nothing.
  private static let refusedPaste = DescribedEvent(name: "paste", isSecret: true)

  /// Ctrl-C over a selection in a secret, which is taken and copies nothing.
  static let keptCopy = DescribedEvent(name: "copy", isSecret: true)

  /// A repeat of a held cut key with nothing left to cut, which is taken and does nothing.
  private static let heldCut = DescribedEvent(name: "cut", value: .name("held"))

  /// A repeat of a held key that went through the history, past the last edit there, which
  /// is taken and does nothing.
  private static let heldUndo = DescribedEvent(name: "undo", value: .name("held"))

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
  /// Whether a person may show a secret, or hide it, with a key or an event.
  package var allowsReveal = true
  /// Whether the keys that copy and cut a selection are the text's. A secret gives them
  /// nothing.
  package var copies = false

  /// Whether any key is the text's.
  private var takesKeys: Bool { access == .edits || access == .reads }

  /// Whether a person can take back what they did to the text.
  private var keepsHistory: Bool { !isSecret && rules.codeLength == nil }

  /// An entry of `text`.
  package init(_ text: String) {
    self.text = text
  }

  /// The text as a description says it: a secret as its dots, whether or not it is revealed.
  package static func described(_ text: String, isSecret: Bool) -> String {
    isSecret ? String(repeating: "•", count: text.count) : text
  }

  /// The release of a key that went through the history, which is taken.
  private static func releasedEvent(_ key: TextEditHistoryKey) -> DescribedEvent {
    DescribedEvent(name: key == .undo ? "undo" : "redo", value: .name("released"))
  }

  /// The offset in UTF-8 bytes of `offset`, a UTF-16 one, or the nearest end of the text.
  static func byteOffset(ofUTF16 offset: Int, in text: String) -> Int {
    let units = text.utf16
    let index =
      units.index(units.startIndex, offsetBy: max(offset, 0), limitedBy: units.endIndex)
      ?? units.endIndex
    return text.utf8.distance(from: text.startIndex, to: index)
  }

  /// Whether a byte of one text is at the same place in the other. Two spellings of an
  /// accented letter are equal strings and differ in length.
  private static func isSame(_ first: String, _ second: String) -> Bool {
    first.hasSameBytes(as: second)
      || first.utf8.count == second.utf8.count && first == second
  }

  /// The keys the text handles, each labelled for the key legend in `wording`.
  package func keys(in wording: Wording) -> [KeyDeclaration] {
    guard takesKeys else {
      return []
    }
    var keys: [KeyDeclaration] = []
    for binding in TextEditKeys.bindings(for: rules) {
      let event = TextEntryEvent.edit(binding.command)
      if access == .edits || !event.changesText {
        keys.append(
          KeyDeclaration(
            binding.key, label: binding.label(in: wording),
            event: event.described(isSecret: isSecret),
            priority: binding.command == .submit ? 550 : .standard,
            isListed: binding.isListed))
      }
    }
    if isSecret, allowsReveal {
      keys.append(
        KeyDeclaration(
          Self.revealKey, label: wording.legend.showOrHide,
          event: DescribedEvent(name: "reveal")))
    }
    return keys
  }

  /// Whether the text draws as dots.
  package func isMasked(_ state: TextEntryState) -> Bool {
    isSecret && (access == .disabled || !state.isRevealed)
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
    if state.isFocused, !isFocused {
      state.history.endRun()
      state.heldHistoryKeys = []
    }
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
    takeAnswer(&state)
    if !keepsHistory {
      state.dropHistory()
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
    state.sent = nil
    let before = state.edit.selection
    let caret =
      given.cursor.map { Self.byteOffset(ofUTF16: $0, in: text) } ?? state.edit.cursor
    let anchor = given.anchor.map { Self.byteOffset(ofUTF16: $0, in: text) } ?? caret
    state.edit.select(anchor: anchor, cursor: caret, in: text)
    // A program that gives back the caret it was told of moves nothing.
    if state.edit.selection != before {
      state.history.endRun()
    }
  }

  /// Takes the program's text, and puts the caret where the last edit left it when the text
  /// answers that edit, or back where it was when the edit is refused.
  private func takeAnswer(_ state: inout TextEntryState) {
    guard !Self.isSame(state.text, text) else {
      if let sent = state.sent, Self.isSame(sent.text, text) {
        state.sent = nil
        _ = state.unanswered.answers(text)
      }
      takeSpelling(&state, of: state.text)
      state.text = text
      return
    }
    if let sent = state.sent, Self.isSame(sent.text, text) {
      state.edit.takeCaret(of: sent.after)
      state.history = sent.historyAfter
      takeSpelling(&state, of: sent.text)
      state.sent = nil
      _ = state.unanswered.answers(text)
    } else if let sent = state.sent, Self.isSame(sent.from, text),
      Self.isSame(sent.text, state.text)
    {
      if let caret = sent.caretPutBack {
        state.edit.select(anchor: caret, cursor: caret, in: text)
      } else {
        state.edit.takeCaret(of: sent.before)
      }
      state.history = sent.historyBefore
      takeSpelling(&state, of: sent.from)
    } else {
      state.edit.follow(text, from: state.text)
      state.history = TextEditHistory()
      if !state.unanswered.answers(text) {
        state.sent = nil
      }
    }
    state.text = text
  }

  /// Drops the history when the program spells `old`, an equal text, in other bytes: a step
  /// is found in the text by its bytes. The caret stays, or goes to the end of the character
  /// it is inside now.
  private func takeSpelling(_ state: inout TextEntryState, of old: String) {
    guard !old.hasSameBytes(as: text) else {
      return
    }
    state.history = TextEditHistory()
    state.edit = state.edit.mapped { text.boundary(atOrAfter: $0) }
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
      described["shown"] = .bool(!isMasked(state))
    }
    return described
  }

  // MARK: Events

  /// The event a key or a paste sends the text, or `nil` when it is not the text's.
  ///
  /// A focused view is asked before the program is, so a letter typed here never runs the
  /// program's shortcut of that letter, and a key with no event here goes on to it. A
  /// secret also takes the release of a letter it was typed, and a paste it cannot be given,
  /// so no record holds either.
  package func event(for input: InputEvent, state: TextEntryState) -> DescribedEvent? {
    if case .paste = input, isSecret, access == .reads || access == .none {
      return Self.refusedPaste
    }
    // What is selected can be copied whoever has the other keys, as the pointer still selects.
    if copies, case .key(let key) = input,
      let clipboard = TextEditKeys.clipboard(for: key)
    {
      return self.event(for: clipboard, isRepeat: key.kind == .repeat, state: state)
    }
    guard takesKeys else {
      return nil
    }
    let event: TextEntryEvent
    switch input {
    case .paste(let text):
      event = .edit(.paste(text))
    case .key(var key):
      if let released = TextEditKeys.released(key),
        state.heldHistoryKeys.contains(released)
      {
        return Self.releasedEvent(released)
      }
      if isSecret, access == .edits, key.kind == .release {
        key.kind = .press
        guard case .insert? = TextEditKeys.command(for: key, rules: rules) else {
          return nil
        }
        return Self.typedRelease
      }
      if isSecret, allowsReveal, key.kind != .release,
        Self.revealKey.matches(key)
      {
        return DescribedEvent(name: "reveal")
      }
      if let binding = TextEditKeys.historyKeys.first(where: { $0.key.matches(key) }) {
        return self.event(
          for: binding.does, isRepeat: key.kind == .repeat, state: state)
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

  /// The event of a key that copies or cuts, which is not the text's while nothing is
  /// selected, but for the repeats of a held cut key: a cut leaves nothing selected, and
  /// what it repeats must not become the program's.
  private func event(
    for key: TextEditClipboardKey, isRepeat: Bool, state: TextEntryState
  ) -> DescribedEvent? {
    var state = state
    settle(&state)
    guard !state.edit.selection.isEmpty else {
      let isHeldCut = key == .cut && isRepeat && access == .edits && !isSecret
      return isHeldCut ? Self.heldCut : nil
    }
    // A secret gives its text to no key. Ctrl-C over what shows as selected does not end the
    // program either.
    guard !isSecret else {
      return key == .interrupt ? Self.keptCopy : nil
    }
    guard key == .cut else {
      return TextEntryEvent.copy.described(isSecret: false)
    }
    return access == .edits ? TextEntryEvent.cut.described(isSecret: false) : nil
  }

  /// The event of a key that goes through the history, which is not the text's while there
  /// is no edit that way, but for the repeats of a key whose press was the text's: what they
  /// would do to the program is not what the person holds the key for.
  private func event(
    for key: TextEditHistoryKey, isRepeat: Bool, state: TextEntryState
  ) -> DescribedEvent? {
    guard access == .edits, keepsHistory else {
      return nil
    }
    var state = state
    settle(&state)
    switch key {
    case .redo where state.history.canRedo:
      return TextEntryEvent.redo.described(isSecret: false)
    case .undo where state.history.canUndo:
      return TextEntryEvent.undo.described(isSecret: false)
    case .redo, .undo:
      return isRepeat && state.heldHistoryKeys.contains(key) ? Self.heldUndo : nil
    }
  }

  /// The event of a press before the character at `place`, counted as a reader counts them,
  /// or at the end of the wrapped row before it.
  package func place(_ place: Int, holdsRowEnd: Bool = false) -> DescribedEvent {
    TextEntryEvent.place(place, holdsRowEnd: holdsRowEnd).described(isSecret: isSecret)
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
    return state.isAtEnd ? .paste(ghost) : nil
  }

  /// Does what `event` says to `state`, and answers what came of the text.
  package func receive(
    _ event: DescribedEvent, state: inout TextEntryState
  ) -> Outcome {
    guard access != .disabled else {
      return .ignored
    }
    let doesNothing = [
      Self.typedRelease, Self.refusedPaste, Self.keptCopy, Self.heldCut, Self.heldUndo,
    ].contains(event)
    if doesNothing {
      return .handled
    }
    for key in [TextEditHistoryKey.undo, .redo] where event == Self.releasedEvent(key) {
      state.heldHistoryKeys.remove(key)
      return .handled
    }
    guard let event = TextEntryEvent(event), access == .edits || !event.changesText else {
      return .ignored
    }
    settle(&state)
    state.sent = nil
    if !event.changesText {
      state.history.endRun()
    }
    switch event {
    case .reveal, .toggleReveal:
      guard isSecret, allowsReveal else {
        return .ignored
      }
      state.isRevealed =
        event == .toggleReveal ? !state.isRevealed : event == .reveal(true)
      return .handled
    case .place(let place, let holdsRowEnd):
      let offset = TextEditState.offset(ofCharacter: place, in: text)
      state.edit.select(
        anchor: offset, cursor: offset, in: text, holdsRowEnd: holdsRowEnd)
      return .handled
    case .span(let span):
      // Dots show no words, so a word of a secret is all of it.
      let unit = isMasked(state) && span.unit == .word ? .line : span.unit
      state.edit.select(
        from: span.anchor.map { TextEditState.offset(ofCharacter: $0, in: text) },
        to: TextEditState.offset(ofCharacter: span.head, in: text), by: unit, in: text,
        lines: rules.lines, holdsRowEnd: span.holdsRowEnd)
      return .handled
    case .copy, .cut:
      // Both ask the host, through `clipboard(_:state:asking:over:)`.
      return .ignored
    case .undo:
      return goThroughHistory(&state, by: .undo) { $0.undo(in: text) }
    case .redo:
      return goThroughHistory(&state, by: .redo) { $0.redo(in: text) }
    case .replace(let new):
      return edit(&state) { $0.replaceAll(of: &$1, with: new, rules: rules) }
    case .edit(let command):
      let command = isMasked(state) ? maskedCommand(command) : command
      let shown = DecoratedText(text, decorations: [])
      // A range hidden until now may have ended inside a character.
      state.edit = state.edit.mapped(shown.drawn)
      return edit(&state, by: command, over: shown) {
        $0.perform(command, on: &$1, rules: rules)
      }
    }
  }

  /// `command` as dots take it: they show no words, so a move or a deletion by one goes to
  /// the end of the text and tells nothing of them.
  private func maskedCommand(_ command: TextEditCommand) -> TextEditCommand {
    guard rules.codeLength == nil else {
      return command
    }
    return switch command {
    case .delete(let movement): .delete(movement.overOneWord)
    case .move(let movement, let isExtending):
      .move(movement.overOneWord, extending: isExtending)
    case .insert, .paste, .submit: command
    }
  }

  /// Runs `change` on the program's text, and remembers the text it makes as the last sent.
  /// `command` is what it does to the text that shows, `decorated`; a whole text has none.
  func edit(
    _ state: inout TextEntryState, by command: TextEditCommand? = nil,
    over decorated: DecoratedText? = nil,
    _ change: (inout TextEditState, inout String) -> TextEditOutcome
  ) -> Outcome {
    let before = state.edit
    let historyBefore = state.history
    var new = text
    switch change(&state.edit, &new) {
    case .edited(let replaced):
      if keepsHistory {
        state.history.record(
          TextEditHistory.Kind(command, from: before), replacing: replaced, from: text,
          to: new,
          before: before, after: state.edit)
      }
      state.sent = TextEntryState.Sent(
        from: text, text: new, replaced: replaced, before: before, after: state.edit,
        historyBefore: historyBefore, historyAfter: state.history,
        pastDeletion: pastDeletion(command, from: before, over: decorated))
      state.unanswered.ask(new)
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

  // MARK: History

  /// Expects the program to empty the text, as a person asked it to by a key or a mark of
  /// the kind's own. Once it has, that is an edit to take back as any other.
  func expectClear(_ state: inout TextEntryState) {
    settle(&state)
    state.sent = nil
    guard keepsHistory, !text.isEmpty else {
      return
    }
    var after = state.edit
    after.place(at: 0)
    var history = state.history
    history.record(
      .alone, replacing: 0..<text.utf8.count, from: text, to: "", before: state.edit,
      after: after)
    state.sent = TextEntryState.Sent(
      from: text, text: "", replaced: 0..<text.utf8.count, before: state.edit,
      after: after, historyBefore: state.history, historyAfter: history)
  }

  /// Makes the text the one `step` finds in the history. A program that refuses it leaves
  /// no history, so the key is not kept for an edit that cannot be taken back.
  private func goThroughHistory(
    _ state: inout TextEntryState, by key: TextEditHistoryKey,
    _ step: (inout TextEditHistory) -> (
      text: String, caret: TextEditHistory.Caret, replaced: Range<Int>
    )?
  ) -> Outcome {
    let before = state.edit
    guard keepsHistory, let (new, caret, replaced) = step(&state.history) else {
      return .ignored
    }
    state.edit.select(anchor: caret.anchor, cursor: caret.cursor, in: new)
    state.sent = TextEntryState.Sent(
      from: text, text: new, replaced: replaced, before: before, after: state.edit,
      historyBefore: TextEditHistory(), historyAfter: state.history,
      historyKey: key)
    state.heldHistoryKeys.insert(key)
    state.unanswered.ask(new)
    state.text = new
    return .changed(new)
  }
}

/// What a node keeps for a ``TextEntry``: the caret, the selection, the scroll, the edits to
/// take back, and whether a secret shows. The text in it is the one the caret was last placed
/// in, which tells how the caret follows the program's answer; it is not the value.
package struct TextEntryState: Equatable, Sendable {
  /// The props the program last gave.
  struct Given: Equatable, Sendable {
    var cursor: Int?
    var anchor: Int?
    var isRevealed: Bool
  }

  /// The last edit handed to the program, until the program answers it with its text or the
  /// person does something else.
  struct Sent: Equatable, Sendable {
    /// The text it was made in, and the one it made.
    var from: String
    var text: String
    /// The bytes of ``from`` it replaced.
    var replaced: Range<Int>
    /// The caret before it, and after.
    var before: TextEditState
    var after: TextEditState
    /// The history that fits ``from``, and the one that fits ``text``.
    var historyBefore: TextEditHistory
    var historyAfter: TextEditHistory
    /// The key that took another edit back or made it again; `nil` for an edit of its own.
    var historyKey: TextEditHistoryKey?

    /// The place in ``from`` past what a key deleted with nothing selected, in the direction
    /// it deleted; `nil` for every other edit.
    var pastDeletion: Int?

    /// Where the caret goes when the program answers with ``from``, having put back what
    /// the edit took; `nil` when that answer refuses the edit. An edit is put back when it
    /// deleted with nothing selected, or changed only the case.
    var caretPutBack: Int? {
      guard historyKey == nil else {
        return nil
      }
      if let pastDeletion {
        return pastDeletion
      }
      let isPutBack =
        before.selection.isEmpty && TextEditChange(from: from, to: text).new.isEmpty
        || text.lowercased() == from.lowercased()
      return isPutBack ? after.cursor : nil
    }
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
  var sent: Sent?
  /// The texts handed to the program that it has not answered with, that of ``sent`` last.
  var unanswered = Unanswered<String>()
  /// The person's edits of ``text``.
  var history = TextEditHistory()
  /// The keys that went through the history and were not let go since.
  var heldHistoryKeys: Set<TextEditHistoryKey> = []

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

  /// Forgets every edit, those that fit the answer still to come as well.
  mutating func dropHistory() {
    history = TextEditHistory()
    sent?.historyBefore = history
    sent?.historyAfter = history
  }
}
