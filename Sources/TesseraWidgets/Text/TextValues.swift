import TesseraCore

/// A run of lines of a code block drawn as one row.
@_spi(Kinds) public struct CodeFold: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["from", "label", "note", "open", "to", "tone"]
  }

  /// The first line, as the gutter numbers it.
  public var from: Int
  /// The last line.
  public var to: Int
  /// The row's label.
  public var label: String?
  /// The note after the row's label.
  public var note: Spans?
  /// The tone that tints the row.
  public var tone: Tone?
  /// Whether the fold starts open, when given.
  public var isOpen: Bool?  // swiftlint:disable:this discouraged_optional_boolean

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["from": .integer(from), "to": .integer(to)]
    fields["label"] = label.map(DescriptionValue.string)
    fields["note"] = note?.descriptionValue
    fields["tone"] = tone?.descriptionValue
    fields["open"] = isOpen.map(DescriptionValue.bool)
    return .record(fields)
  }

  /// The lines `from` to `to`, in the gutter's numbering, folded to one row. The row reads
  /// `label`, with a sparkline of the lines' marks and then `note`, tinted by `tone`. A
  /// fold that overlaps an earlier one or falls outside the text is dropped.
  public init(
    from: Int,
    to: Int,
    label: String? = nil,
    note: (any SpansConvertible)? = nil,
    tone: Tone? = nil
  ) {
    self.from = from
    self.to = to
    self.label = label
    self.note = note?.spans
    self.tone = tone
  }

  /// This fold open or folded. The program's choice is followed whenever it changes;
  /// without one the fold starts folded.
  public func open(_ open: Bool = true) -> Self {
    var copy = self
    copy.isOpen = open
    return copy
  }
}

/// A marked line of a code block.
@_spi(Kinds) public struct CodeMark: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["heat", "line", "ranges", "tone", "wash"]
  }

  /// The line, as the gutter numbers it.
  public var line: Int
  /// Its tone.
  public var tone: Tone?
  /// Its score, from zero to one.
  public var heat: Double?
  /// The scores that wash the row from left to right.
  public var wash: [Double]
  /// The byte ranges of the line it marks.
  public var ranges: [Range<Int>]

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["line": .integer(line)]
    fields["tone"] = tone?.descriptionValue
    fields["heat"] = heat.map(DescriptionValue.number)
    if !wash.isEmpty {
      fields["wash"] = .list(wash.map(DescriptionValue.number))
    }
    if !ranges.isEmpty {
      fields["ranges"] = .list(
        ranges.map {
          .record([
            "lowerBound": .integer($0.lowerBound), "upperBound": .integer($0.upperBound),
          ])
        }
      )
    }
    return .record(fields)
  }

  /// Marks line `line`, using the numbers the gutter shows. `tone` colors a bar and the
  /// line's number; a mark given no `tone`, `heat` or `wash` takes the accent. `heat`, from
  /// 0 to 1, tints the whole row on a ramp: nothing at 0, then amber through to a strong
  /// red. `wash` holds several such values and spreads them across the row from start to
  /// end. Either tint takes the place of the tone's. `ranges` picks out stretches of the
  /// line by UTF-8 byte offset, with the upper bound excluded.
  public init(
    line: Int,
    tone: Tone? = nil,
    heat: Double? = nil,
    wash: [Double] = [],
    ranges: [Range<Int>] = []
  ) {
    self.line = line
    self.tone = tone
    self.heat = heat
    self.wash = wash
    self.ranges = ranges
  }
}

/// A hunk of a diff given directly.
@_spi(Kinds) public struct DiffHunk: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["lines", "newStart", "oldStart"] }

  /// The first old line's number.
  public var oldStart: Int?
  /// The first new line's number.
  public var newStart: Int?
  /// The hunk's lines.
  public var lines: [String]

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = [
      "lines": .list(lines.map(DescriptionValue.string))
    ]
    fields["oldStart"] = oldStart.map(DescriptionValue.integer)
    fields["newStart"] = newStart.map(DescriptionValue.integer)
    return .record(fields)
  }

  /// A hunk made of `lines`. The first character of each says what it is: `+` added, `-`
  /// removed, a space unchanged. Anything else, including an empty string, counts as
  /// unchanged, except a leading backslash, which drops the line. Numbering begins at
  /// `oldStart` and `newStart`, or at 1.
  public init(oldStart: Int? = nil, newStart: Int? = nil, lines: [String]) {
    self.oldStart = oldStart
    self.newStart = newStart
    self.lines = lines
  }
}

/// How a diff is laid out.
@_spi(Kinds) public enum DiffMode: NamedOption {
  /// Two columns in a block of 112 cells or more, one in a narrower block. A diff is
  /// laid out this way unless the program names another mode.
  case auto
  /// Old on the left, new on the right, at any width.
  case split
  /// Old and new lines interleaved in a single column, each with one line number.
  case unified
}

/// What the text of a ``DocumentView`` is written in.
@_spi(Kinds) public struct DocumentFormat: Hashable, PropValue, Sendable {
  /// Markdown, drawn as what it marks up. A document reads its text so unless the program
  /// names another format.
  public static let markdown = Self(name: "markdown")

  /// Text that is shown as it is written: every line of it is a line, its blank lines and
  /// leading spaces are kept, a long line wraps between words, and nothing in it is a
  /// mark.
  public static let plainText = Self(name: "plainText")

  package static var propKinds: PropKinds { .name }

  package static var names: Set<String> { [markdown.name, plainText.name] }

  private let name: String

  package var descriptionValue: DescriptionValue { .name(name) }
}

/// A heading a document scrolls to its top.
@_spi(Kinds) public struct DocumentHeadingJump: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["heading", "n"] }

  /// The heading's number: counted from 0, in document order, every level counted.
  public let heading: Int
  /// The request's number: each new one scrolls again.
  public let n: Int

  package var descriptionValue: DescriptionValue {
    .record(["heading": .integer(heading), "n": .integer(n)])
  }

  /// A jump to the heading numbered `heading`, asked for as request `n`.
  public init(heading: Int, n: Int) {
    self.heading = heading
    self.n = n
  }
}

/// A comment drawn in a document's margin, anchored to a quote of its source.
@_spi(Kinds) public struct DocumentMarginComment: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["at", "id", "note", "quote"] }

  /// The program's name for the comment.
  public let id: String
  /// The commented source text.
  public let quote: String
  /// The UTF-16 offset of the quote's first character in the source, when known. For a
  /// quote that is not in the source, where the comment stands without its words.
  public let at: Int?
  /// The comment's note.
  public let note: String

  package var descriptionValue: DescriptionValue {
    var described: [String: DescriptionValue] = [
      "id": .string(id), "quote": .string(quote), "note": .string(note),
    ]
    described["at"] = at.map(DescriptionValue.integer)
    return .record(described)
  }

  /// The comment `id` with `note` on `quote`. `at` is the UTF-16 offset of the quote's
  /// first character in the source; where it is `nil` or the quote is not there, the
  /// comment is on the quote's first occurrence. A quote that is nowhere in the source
  /// leaves the comment without its words, beside the text at `at`: at the end when `at`
  /// is past it, and at the start when it is `nil`.
  ///
  /// A comment whose words the reader edits away stays at their place, and does not move
  /// to another occurrence of the quote unless `at` changes to it. In a new text from the
  /// program, a quote that was there once and is there once is the same words.
  public init(id: String, quote: String, at: Int? = nil, note: String) {
    self.id = id
    self.quote = quote
    self.at = at
    self.note = note
  }
}

/// How a text asks for the spans that cite a source to look. A ``Text`` draws no citation.
@_spi(Kinds) public enum TextCite: NamedOption {
  /// Each source gets a little numbered tag that follows the cited words. Used when no
  /// style is chosen.
  case chip
  /// Marks the cited words with a dotted line below and raised source numbers.
  case note
  /// A rounded label with the site of the first source, plus how many others there are.
  case pill
}

/// How long a text's lines may grow.
public enum TextMeasure: NamedOption {
  /// Lines no longer than 80 cells, a comfortable measure for running text.
  case prose
}

/// The lines a block of text shows before the rest is folded behind a button.
@_spi(Kinds) public struct TextPreview: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["lines", "open"] }

  /// The number of lines shown.
  public var lines: Int
  /// Whether the lines past them show. The program's choice is followed whenever it
  /// changes; without one they start folded.
  public var open: Bool?  // swiftlint:disable:this discouraged_optional_boolean

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["lines": .cells(lines)]
    fields["open"] = open.map(DescriptionValue.bool)
    return .record(fields)
  }

  /// A preview of the first `lines` lines, with the rest showing when `open` is true.
  public init(
    lines: Int,
    open: Bool? = nil  // swiftlint:disable:this discouraged_optional_boolean
  ) {
    self.lines = lines
    self.open = open
  }
}

/// How a text breaks into lines.
public enum TextWrap: NamedOption {
  /// Breaks anywhere.
  case character
  /// Never wraps: only the text's own newlines start new rows.
  case none
  /// Wraps at spaces, splitting a word only when it cannot fit on any line. This applies
  /// when nothing else is set.
  case word
}
