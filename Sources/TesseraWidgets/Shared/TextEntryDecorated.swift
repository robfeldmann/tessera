import TesseraCore
import TesseraTerminalCore

/// A ``TextEntry`` drawn less the ranges its kind hides, as a ``DecoratedText`` has it.
///
/// A person moves over, selects, deletes and replaces the text that shows, and an edit that
/// leaves some of it keeps what is hidden. A text of which nothing shows holds nothing once
/// a person deletes in it: a deletion of all that shows, or one with nothing to see, empties
/// the text, and what replaces all that shows replaces the hidden text too.
///
/// A character goes where the caret stands:
///
/// - after a hidden range, when a move or a press put the caret where the range is;
/// - before it, when the character typed last ends there;
/// - where the first selected character that shows stood, when it replaces a selection, so
///   before every range hidden inside the selection.
///
/// A whole text a surface reports with a `change` is the program's text, hidden characters
/// included.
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
    state.edit = state.edit.drawn(as: decorated)
    return (entry, state)
  }

  /// The place in the program's text past what `command` deletes from `edit` with nothing
  /// selected, in the direction it deletes; `nil` for any other command, and for one that
  /// takes a code's active cell and leaves the caret there.
  func pastDeletion(
    _ command: TextEditCommand?, from edit: TextEditState, over decorated: DecoratedText?
  ) -> Int? {
    guard case .delete(let movement)? = command, let decorated else {
      return nil
    }
    let shown = edit.drawn(as: decorated)
    guard shown.selection.isEmpty else {
      return nil
    }
    let deleted = shown.deletion(by: movement, in: decorated.text, rules: rules)
    let isForward = deleted.upperBound > shown.cursor
    guard isForward || rules.codeLength == nil else {
      return nil
    }
    return decorated.source(isForward ? deleted.upperBound : deleted.lowerBound)
  }

  /// The event of a press before the character at `place` of the text that shows.
  package func place(
    _ place: Int, holdsRowEnd: Bool = false, in decorated: DecoratedText
  ) -> DescribedEvent {
    self.place(programPlace(place, in: decorated), holdsRowEnd: holdsRowEnd)
  }

  /// The place in the program's text of the character at `place` of the text that shows.
  private func programPlace(_ place: Int, in decorated: DecoratedText) -> Int {
    let offset = decorated.source(
      TextEditState.offset(ofCharacter: place, in: decorated.text))
    return TextEditState.characters(before: offset, in: text)
  }

  /// The character of the text that shows at `place`, or before the end of the wrapped row
  /// there, which is the one a word or a line is taken at.
  private func unitPlace(_ place: Int, holdsRowEnd: Bool, unit: TextEditUnit) -> Int {
    unit != .character && holdsRowEnd ? max(place - 1, 0) : place
  }

  /// The event of a press on the text, before the character at `place` of what shows.
  ///
  /// One press puts the caret there, two select the word and three the line. With Shift the
  /// selection goes on from where it began.
  package func press(
    at place: Int, holdsRowEnd: Bool, by pointer: PointerEvent, state: TextEntryState,
    in decorated: DecoratedText
  ) -> DescribedEvent {
    let isExtending = pointer.modifiers.contains(.shift)
    let unit = isExtending ? .character : TextEditUnit(clickCount: pointer.clickCount)
    let head = programPlace(
      unitPlace(place, holdsRowEnd: holdsRowEnd, unit: unit), in: decorated)
    var anchor = head
    if isExtending {
      var state = state
      settle(&state)
      anchor = TextEditState.characters(before: state.edit.anchor, in: text)
    }
    return TextEntryEvent.span(
      TextEditSpan(anchor: anchor, head: head, unit: unit, holdsRowEnd: holdsRowEnd)
    ).described(isSecret: isSecret)
  }

  /// The event of a drag to before the character at `place` of what shows, or `nil` when the
  /// press it follows was not on the text.
  package func drag(
    to place: Int, holdsRowEnd: Bool, following press: DescribedEvent?,
    in decorated: DecoratedText
  ) -> DescribedEvent? {
    guard let press, case .span(var span)? = TextEntryEvent(press) else {
      return nil
    }
    span.head = programPlace(
      unitPlace(place, holdsRowEnd: holdsRowEnd, unit: span.unit), in: decorated)
    span.holdsRowEnd = holdsRowEnd
    return TextEntryEvent.span(span).described(isSecret: isSecret)
  }

  /// Copies or cuts what shows of the selection, asking `host`, or `nil` when `event` asks
  /// for neither.
  ///
  /// The selection stays after a copy. A cut deletes, as one edit, only what the host
  /// accepted.
  package func clipboard(
    _ event: DescribedEvent, state: inout TextEntryState, asking host: inout HostRequests,
    over decorated: (TextEntryState) -> DecoratedText
  ) -> Outcome? {
    if event == Self.keptCopy {
      return .handled
    }
    let isCut: Bool
    switch TextEntryEvent(event) {
    case .copy: isCut = false
    case .cut: isCut = true
    default: return nil
    }
    guard access != .disabled, access == .edits || !isCut, !isSecret else {
      return .ignored
    }
    settle(&state)
    let decorated = decorated(state)
    let selection = state.edit.selection
    let lower = decorated.drawn(selection.lowerBound)
    let upper = decorated.drawn(selection.upperBound)
    guard lower < upper else {
      return .ignored
    }
    let isAccepted = host.copy(
      String(decorated.text[decorated.text.range(lower..<upper)]))
    guard isCut, isAccepted else {
      return .handled
    }
    state.sent = nil
    let deletion = TextEditCommand.delete(.characterForward)
    return edit(&state, by: deletion, over: decorated) {
      $0.perform(deletion, on: &$1, shownAs: decorated, rules: rules)
    }
  }

  /// Does what `event` says to `state`, its moves and edits over the text that shows, which
  /// `decorated` answers for a state, and answers what came of the text.
  package func receive(
    _ event: DescribedEvent, state: inout TextEntryState,
    over decorated: (TextEntryState) -> DecoratedText
  ) -> Outcome {
    if case .span(let span)? = TextEntryEvent(event), access != .disabled {
      settle(&state)
      return select(span, state: &state, over: decorated(state))
    }
    guard case .edit(let command) = TextEntryEvent(event), command != .submit,
      access == .edits || !TextEntryEvent.edit(command).changesText
    else {
      return receive(event, state: &state)
    }
    settle(&state)
    let decorated = decorated(state)
    guard !decorated.hiddenBytes.isEmpty else {
      return receive(event, state: &state)
    }
    state.sent = nil
    guard case .move = command else {
      return edit(&state, by: command, over: decorated) {
        $0.perform(command, on: &$1, shownAs: decorated, rules: rules)
      }
    }
    var (entry, shown) = shown(state, as: decorated)
    let outcome = entry.receive(event, state: &shown)
    state.edit = shown.edit.placed(
      cursor: decorated.source(shown.edit.cursor),
      anchor: decorated.source(shown.edit.anchor))
    return outcome
  }

  /// Selects what `span` says of the text that shows.
  private func select(
    _ span: TextEditSpan, state: inout TextEntryState, over decorated: DecoratedText
  ) -> Outcome {
    guard !decorated.hiddenBytes.isEmpty else {
      return receive(
        TextEntryEvent.span(span).described(isSecret: isSecret), state: &state)
    }
    func shownPlace(_ place: Int) -> Int {
      let offset = decorated.drawn(TextEditState.offset(ofCharacter: place, in: text))
      return TextEditState.characters(before: offset, in: decorated.text)
    }
    var drawn = span
    drawn.anchor = shownPlace(span.anchor)
    drawn.head = shownPlace(span.head)
    var (entry, shown) = shown(state, as: decorated)
    let outcome = entry.receive(
      TextEntryEvent.span(drawn).described(isSecret: isSecret), state: &shown)
    state.sent = nil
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

extension TextEditState {
  /// This state over the text `decorated` shows of the program's.
  fileprivate func drawn(as decorated: DecoratedText) -> Self {
    placed(cursor: decorated.drawn(cursor), anchor: decorated.drawn(anchor))
  }

  /// Does `command`, which edits, to the part of `text` that `decorated` shows of it.
  fileprivate mutating func perform(
    _ command: TextEditCommand, on text: inout String, shownAs decorated: DecoratedText,
    rules: TextEditRules
  ) -> TextEditOutcome {
    let before = self
    let shown = drawn(as: decorated)
    let all = 0..<decorated.text.utf8.count
    if case .delete(let movement) = command {
      let deleted = shown.deletion(by: movement, in: decorated.text, rules: rules)
      guard deleted != all else {
        text = ""
        place(at: 0)
        return .edited
      }
      guard !deleted.isEmpty else {
        return .handled
      }
      let (kept, offset) = decorated.removing(deleted)
      text = kept
      place(at: kept.boundary(atOrAfter: offset))
      return .edited
    }

    var new = text
    var offset = decorated.outsideHidden(cursor)
    if !all.isEmpty, shown.selection == all {
      (new, offset) = ("", 0)
    } else if !shown.selection.isEmpty {
      (new, offset) = decorated.removing(shown.selection)
    }
    place(at: offset)
    // The limit counts the program's text, so what is typed goes into that.
    let outcome = perform(command, on: &new, rules: rules)
    if outcome == .edited {
      text = new
    } else {
      self = before
    }
    return outcome
  }
}
