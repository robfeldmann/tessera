import TesseraCore
import TesseraTerminalCore

/// A ``TextEntry`` drawn less the ranges its kind hides, as a ``DecoratedText`` has it.
///
/// The caret never stops inside hidden text: it moves over the text that shows, and an edit
/// changes the program's text around the caret, hidden characters included.
extension TextEntry {
  /// The entry and `state` over the text that shows, for a ``TextEntryDrawing``.
  package func shown(
    _ state: TextEntryState, as decorated: DecoratedText
  ) -> (entry: TextEntry, state: TextEntryState) {
    var state = state
    settle(&state)
    state.sent = nil
    guard !decorated.hiddenBytes.isEmpty else {
      return (self, state)
    }
    var entry = self
    entry.text = decorated.text
    state.text = decorated.text
    state.edit = state.edit.placed(
      cursor: decorated.drawn(state.edit.cursor),
      anchor: decorated.drawn(state.edit.anchor)
    )
    return (entry, state)
  }

  /// The event of a press before the character at `place` of the text that shows.
  package func place(
    _ place: Int, holdsRowEnd: Bool = false, in decorated: DecoratedText
  ) -> DescribedEvent {
    let offset = decorated.source(
      TextEditState.offset(ofCharacter: place, in: decorated.text))
    return self.place(
      TextEditState.characters(before: offset, in: text), holdsRowEnd: holdsRowEnd)
  }

  /// Does what `event` says to `state`, its moves over the text that shows, which
  /// `decorated` answers for a state, and answers what came of the text.
  package func receive(
    _ event: DescribedEvent, state: inout TextEntryState,
    over decorated: (TextEntryState) -> DecoratedText
  ) -> Outcome {
    guard case .edit(.move) = TextEntryEvent(event) else {
      return receive(event, state: &state)
    }
    settle(&state)
    let decorated = decorated(state)
    guard !decorated.hiddenBytes.isEmpty else {
      return receive(event, state: &state)
    }
    state.sent = nil
    var (entry, shown) = shown(state, as: decorated)
    let outcome = entry.receive(event, state: &shown)
    state.edit = shown.edit.placed(
      cursor: decorated.source(shown.edit.cursor),
      anchor: decorated.source(shown.edit.anchor))
    return outcome
  }

  /// Scrolls by the least that shows the caret in `size` cells of the text that shows.
  package func revealCaret(
    _ state: inout TextEntryState, size: TerminalSize, over decorated: DecoratedText
  ) {
    var (entry, shown) = shown(state, as: decorated)
    entry.revealCaret(&shown, size: size)
    settle(&state)
    state.edit = shown.edit.placed(cursor: state.edit.cursor, anchor: state.edit.anchor)
  }
}
