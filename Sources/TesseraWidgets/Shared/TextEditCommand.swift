/// Where a caret goes, from where it stands.
///
/// A line is a source line, ended by a line break; a row is what one line of the field shows,
/// so a source line that wraps has several. Of a field that does not wrap, they are the same.
package enum TextEditMovement: String, Equatable, Sendable {
  case characterBack
  case characterForward
  case lineEnd
  case lineStart
  /// Down by the rows the field shows less one.
  case pageDown
  /// Up by the rows the field shows less one.
  case pageUp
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

  /// The movement in a text that is one word, whatever it holds.
  var overOneWord: Self {
    switch self {
    case .wordBack: .textStart
    case .wordForward: .textEnd
    default: self
    }
  }
}

/// One thing a user does to an editable text.
package enum TextEditCommand: Equatable, Sendable {
  /// Deletes the selection, or what lies between the caret and where the movement takes it.
  case delete(TextEditMovement)
  /// Puts typed text in place of the selection, or at the caret.
  case insert(String)
  /// Moves the caret; `extending` keeps the other end of the selection where it is.
  case move(TextEditMovement, extending: Bool)
  /// Puts pasted text, or a completion, in place of the selection, or at the caret. A code
  /// takes a paste as its whole text.
  case paste(String)
  /// Hands the text to the application as finished. It changes neither text nor caret.
  case submit
}

/// What a command did.
package enum TextEditOutcome: Equatable, Sendable {
  /// These bytes of the text were replaced. What stands in their place is as many bytes
  /// longer or shorter as the text now is.
  case edited(replacing: Range<Int>)
  /// The command was the field's to handle, and the text is as it was.
  case handled
  /// The command had nowhere to go, so its key belongs to whatever holds the field: a caret
  /// on the first row told to go up, a page of a text that shows whole. A deletion with
  /// nothing to delete is handled, so a held Backspace never turns into the application's.
  case ignored
  /// The text is submitted.
  case submitted
}

/// A number of characters a field is made for, counted as a reader counts them: an emoji
/// family, a flag, or a letter with its accents is one.
package enum TextEditLimit: Equatable, Sendable {
  /// The field takes no more than this many, counted in the text an insertion results in:
  /// what is inserted past them is dropped.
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
  /// What Enter does. In a field of several rows, Ctrl-J and Enter with Shift or Alt break
  /// the line whatever this is.
  package enum Enter: Equatable, Sendable {
    /// Nothing: the key goes to whatever holds the field.
    case bubbles
    /// It breaks the line, in a field with several.
    case insertsLineBreak
    /// It submits.
    case submits
  }

  /// How the text is divided into rows. A text of a single row takes no line breaks: each
  /// one in what is inserted becomes a space.
  package var lines: TextEditLines
  /// How many characters the field is made for.
  package var limit: TextEditLimit?
  /// What Enter does.
  package var enter: Enter
  /// How many rows of a text of several the field shows, which is what a page is measured by.
  /// `nil` for a field as tall as its text, which has no page to move by.
  package var visibleRows: Int?
  /// The cells of a field that takes a code and not a text, at least one.
  ///
  /// A code is letters and digits, one to a cell, and anything else typed or pasted is
  /// dropped. The caret stands on a cell, from the first to the first empty one or the last,
  /// and what is typed replaces the character there. Nothing is selected, words mean nothing,
  /// and Enter is not the field's. The other rules do not apply.
  package var codeLength: Int?

  /// Creates rules.
  package init(
    lines: TextEditLines = .single,
    limit: TextEditLimit? = nil,
    enter: Enter = .bubbles,
    visibleRows: Int? = nil,
    codeLength: Int? = nil
  ) {
    self.lines = lines
    self.limit = limit
    self.enter = enter
    self.visibleRows = visibleRows
    self.codeLength = codeLength
  }
}
