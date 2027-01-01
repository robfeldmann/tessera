import TesseraCore

/// Lines of a ``Code`` that start folded to one row, which a reader opens and closes.
public struct CodeFold: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["from", "label", "note", "open", "to", "tone"]
  }

  /// The first line, as the gutter numbers it.
  package var from: Int
  /// The last line.
  package var to: Int
  package var label: String?
  @_spi(Kinds) public var note: Spans?
  package var tone: Tone?
  // swiftlint:disable:next discouraged_optional_boolean
  @_spi(Kinds) public var isOpen: Bool?

  /// The lines folded, in the gutter's numbering.
  public var lines: ClosedRange<Int> { from...to }

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["from": .integer(from), "to": .integer(to)]
    fields["label"] = label.map(DescriptionValue.string)
    fields["note"] = note?.descriptionValue
    fields["tone"] = tone?.descriptionValue
    fields["open"] = isOpen.map(DescriptionValue.bool)
    return .record(fields)
  }

  /// A fold of `lines`, in the gutter's numbering. Its row says `label`, or names the
  /// lines without one, then `note`, and `tone` tints it.
  /// A fold that starts inside an earlier one, or outside the text, is not used.
  public init(
    _ lines: ClosedRange<Int>,
    label: String? = nil,
    note: (any SpansConvertible)? = nil,
    tone: Tone? = nil
  ) {
    self.from = lines.lowerBound
    self.to = lines.upperBound
    self.label = label
    self.note = note?.spans
    self.tone = tone
  }

  /// This fold open, or folded. A fold starts folded without this. A reader opens and closes
  /// it; a changed value here is followed.
  public func expanded(_ isExpanded: Bool = true) -> Self {
    var copy = self
    copy.isOpen = isExpanded
    return copy
  }
}

/// A marked line of a ``Code``.
public struct CodeMark: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["heat", "line", "ranges", "tone", "wash"]
  }

  /// The line, as the gutter numbers it.
  @_spi(Kinds) public var line: Int
  @_spi(Kinds) public var tone: Tone?
  /// Scores from zero to one that a host tints the row by: one tints the whole row,
  /// several are spread from left to right. Cells draw neither.
  @_spi(Kinds) public var heat: [Double] = []
  @_spi(Kinds) public var ranges: [Range<Int>]

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["line": .integer(line)]
    fields["tone"] = tone?.descriptionValue
    // Over the wire one score is `heat`, and several are a `wash`.
    if heat.count == 1 {
      fields["heat"] = .number(heat[0])
    } else if !heat.isEmpty {
      fields["wash"] = .list(heat.map(DescriptionValue.number))
    }
    if !ranges.isEmpty {
      fields["ranges"] = .list(
        ranges.map {
          .record([
            "lowerBound": .integer($0.lowerBound), "upperBound": .integer($0.upperBound),
          ])
        })
    }
    return .record(fields)
  }

  /// Marks line `line`, in the gutter's numbering, with a bar and a number in the color of
  /// `tone`, the accent without one. `ranges` picks out stretches of the line by their UTF-8
  /// byte offsets in it, as ``SyntaxToken`` counts, the upper bound left out.
  public init(line: Int, tone: Tone? = nil, ranges: [Range<Int>] = []) {
    self.line = line
    self.tone = tone
    self.ranges = ranges
  }

  /// A mark with the tint of its row, for a host that sends one: see ``heat``.
  @_spi(Kinds) public init(
    line: Int, tone: Tone? = nil, heat: [Double], ranges: [Range<Int>] = []
  ) {
    self.init(line: line, tone: tone, ranges: ranges)
    self.heat = heat
  }
}

/// A hunk of a diff given directly.
public struct DiffHunk: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["lines", "newStart", "oldStart"] }

  /// The first old line's number.
  @_spi(Kinds) public var oldStart: Int?
  /// The first new line's number.
  @_spi(Kinds) public var newStart: Int?
  /// The hunk's lines.
  @_spi(Kinds) public var lines: [String]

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
  /// unchanged, except a leading backslash, which drops the line. A line break at the end
  /// of an entry ends it, and what follows a break inside one is a further line of the
  /// same kind.
  ///
  /// `oldStart` and `newStart` mean what they do after `@@` in the unified format, so
  /// numbers from a patch's header work unchanged: each is the number of the side's first
  /// line, or, for a side with no lines, of the line before the change, 0 at the start of
  /// the file. Without one, the hunk starts at the top of the file.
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
public struct DocumentFormat: Hashable, PropValue, Sendable {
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
public struct DocumentComment: Hashable, Identifiable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["at", "id", "note", "quote"] }

  /// The program's name for the comment.
  public let id: String
  /// The commented source text.
  public let quote: String
  /// The UTF-16 offset of the quote's first character in the source, when known. The comment
  /// is on the occurrence of the quote nearest to it, and on the first without it. An edit of
  /// the source does not move it. For a quote that is not in the source, it is where the
  /// comment stands without its words.
  public let at: Int?
  /// The comment's note.
  public var note: String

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

/// What a view of lines does with a line too long for its width.
public enum LongLines: Sendable {
  /// The line ends at the edge.
  case cut
  /// The lines scroll sideways, over a bar that says how far.
  case scroll
  /// The line goes on onto the rows below.
  case wrap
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
