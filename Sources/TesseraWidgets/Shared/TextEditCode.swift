extension Character {
  /// This character as a cell of a code holds it: a fullwidth letter or digit in its plain
  /// form, and `nil` for what is no letter or digit and for any other character wider than
  /// a cell, which a cell could not show.
  var codeCharacter: Character? {
    var character = self
    if unicodeScalars.count == 1, let scalar = unicodeScalars.first,
      (0xFF01...0xFF5E).contains(scalar.value),
      let plain = Unicode.Scalar(scalar.value - 0xFEE0)
    {
      character = Character(plain)
    }
    return character.isLetterOrDigit && cellWidth(of: String(character)) == 1
      ? character : nil
  }
}

/// A code of fixed length while a command edits it: one character to a cell, no empty cell
/// before a full one, and one active cell.
private struct TextEditCode {
  /// The characters, no more than `length`.
  var characters: [Character]
  /// Where typing lands. It may hold a character already, to be typed over, or be the first
  /// blank one.
  var cell: Int
  let length: Int

  mutating func perform(_ command: TextEditCommand) -> TextEditOutcome {
    switch command {
    case .delete(let movement):
      delete(movement)
      return .handled
    case .insert(let typed):
      for character in typed.compactMap(\.codeCharacter) {
        if cell < characters.count {
          characters[cell] = character
        } else {
          characters.append(character)
        }
        cell = min(cell + 1, length - 1)
      }
      return .handled
    case .move(let movement, _):
      return move(movement)
    case .paste(let pasted):
      let code = pasted.lazy.compactMap(\.codeCharacter).prefix(length)
      if !code.isEmpty {
        characters = Array(code)
        cell = min(characters.count, length - 1)
      }
      return .handled
    case .submit:
      return .submitted
    }
  }

  private mutating func delete(_ movement: TextEditMovement) {
    switch movement {
    case .characterBack:
      if cell == characters.count, cell > 0 {
        cell -= 1
      }
      deleteActive()
    case .characterForward:
      deleteActive()
    case .lineEnd, .rowEnd, .textEnd, .wordForward:
      characters.removeSubrange(cell...)
    case .lineStart, .rowStart, .textStart, .wordBack:
      characters.removeFirst(cell)
      cell = 0
    case .pageDown, .pageUp, .rowDown, .rowUp:
      break
    }
  }

  /// Deletes the character in the active cell; the ones after it close up.
  private mutating func deleteActive() {
    if cell < characters.count {
      characters.remove(at: cell)
    }
  }

  private mutating func move(_ movement: TextEditMovement) -> TextEditOutcome {
    switch movement {
    case .characterBack:
      cell = max(cell - 1, 0)
    case .characterForward:
      cell = min(cell + 1, characters.count, length - 1)
    case .lineEnd, .rowEnd, .textEnd:
      cell = min(characters.count, length - 1)
    case .lineStart, .rowStart, .textStart:
      cell = 0
    case .pageDown, .pageUp, .rowDown, .rowUp, .wordBack, .wordForward:
      return .ignored
    }
    return .handled
  }
}

extension TextEditState {
  /// The cell of a code of `length` cells that the next key goes to, counted from zero: the
  /// one the caret stands on, and the last one when the caret stands after a full code.
  package func activeCell(in text: String, length: Int) -> Int {
    min(Self.characters(before: cursor, in: text), length - 1)
  }

  /// Makes `cell` the active one of a code of `length` cells, or the first empty one when it
  /// is past the text.
  package mutating func activate(cell: Int, in text: String, length: Int) {
    place(at: Self.offset(ofCharacter: min(cell, length - 1), in: text))
  }

  /// Does `command` to a code of `length` cells. A change drops what `text` holds past them.
  mutating func performOnCode(
    _ command: TextEditCommand, on text: inout String, length: Int
  ) -> TextEditOutcome {
    let characters = Array(text.prefix(length))
    var code = TextEditCode(
      characters: characters, cell: activeCell(in: text, length: length), length: length)
    let outcome = code.perform(command)
    let isEdited = code.characters != characters
    let whole = 0..<text.utf8.count
    if isEdited {
      text = String(code.characters)
    }
    if outcome == .handled {
      activate(cell: code.cell, in: text, length: length)
    }
    return isEdited ? .edited(replacing: whole) : outcome
  }
}
