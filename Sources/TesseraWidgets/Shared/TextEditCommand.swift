/// Where a caret goes, from where it stands.
///
/// A line is a source line, ended by a line break; a row is what one line of the field shows,
/// so a source line that wraps has several. Of a field that does not wrap, they are the same.
package enum TextEditMovement: Equatable, Sendable {
  case characterBack
  case characterForward
  case lineEnd
  case lineStart
  case rowDown
  case rowEnd
  case rowStart
  case rowUp
  case textEnd
  case textStart
  /// To the start of the word before the caret, or of the one it stands in.
  case wordBack
  /// To the end of the word after the caret, or of the one it stands in.
  case wordForward
}

/// One thing a user does to an editable text.
package enum TextEditCommand: Equatable, Sendable {
  /// Deletes the selection, or what lies between the caret and where the movement takes it.
  case delete(TextEditMovement)
  /// Puts typed text in place of the selection, or at the caret.
  case insert(String)
  /// Moves the caret; `extending` keeps the other end of the selection where it is.
  case move(TextEditMovement, extending: Bool)
  /// Puts pasted text in place of the selection, or at the caret. A field that overwrites
  /// takes a paste as its whole text.
  case paste(String)
  /// Hands the text to the application as finished. It changes neither text nor caret.
  case submit
}

/// What a command did.
package enum TextEditOutcome: Equatable, Sendable {
  /// The text changed.
  case edited
  /// The command was the field's to handle, and the text is as it was.
  case handled
  /// The command had nothing to do, so its key belongs to whatever holds the field: a caret
  /// on the first row told to go up, a deletion with nothing to delete.
  case ignored
  /// The text is submitted.
  case submitted
}

/// A number of characters a field is made for, counted as a reader counts them: an emoji
/// family, a flag, or a letter with its accents is one.
package enum TextEditLimit: Equatable, Sendable {
  /// The field takes no more than this many: what an insertion holds past them is dropped.
  case caps(Int)
  /// The field takes any number, and says how the text stands to this one.
  case counts(Int)

  /// The characters `text` may still grow by, negative when it is past the limit.
  package func remaining(in text: String) -> Int {
    switch self {
    case .caps(let limit), .counts(let limit): limit - text.count
    }
  }
}

/// What a kind of field allows, and how it is divided into rows.
package struct TextEditRules: Equatable, Sendable {
  /// What Enter does.
  package enum Enter: Equatable, Sendable {
    /// Nothing: the key goes to whatever holds the field.
    case bubbles
    /// It breaks the line, in a field with several.
    case insertsLineBreak
    /// It submits, and with Shift or Alt breaks the line of a field with several.
    case submits
  }

  /// How the text is divided into rows. A text of a single row takes no line breaks: each
  /// one in what is inserted becomes a space.
  package var lines: TextEditLines
  /// How many characters the field is made for.
  package var limit: TextEditLimit?
  /// What Enter does.
  package var enter: Enter
  /// Whether typing replaces the character the caret stands on, as in a code of fixed length.
  ///
  /// Backspace then deletes the character the caret stands on, or the one before it at the
  /// end of the text.
  package var overwrites: Bool

  /// Creates rules.
  package init(
    lines: TextEditLines = .single,
    limit: TextEditLimit? = nil,
    enter: Enter = .bubbles,
    overwrites: Bool = false
  ) {
    self.lines = lines
    self.limit = limit
    self.enter = enter
    self.overwrites = overwrites
  }
}
