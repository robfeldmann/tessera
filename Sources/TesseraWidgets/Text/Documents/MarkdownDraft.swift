import TesseraLayout

/// A block whose structure is known and whose text is still source.
struct MarkdownDraft {
  enum Content {
    case code(MarkdownCode)
    /// Definitions of link references, which draw nothing and still part the blocks
    /// around them.
    case definitions
    case heading(level: Int, Prose)
    case html(MarkdownSpan)
    case list([Item], start: Int?, isTight: Bool)
    case math(MarkdownSpan)
    case paragraph(Prose)
    case quote([MarkdownDraft])
    case rule
    case table(Table)
  }

  struct Item {
    var blocks: [MarkdownDraft]
    var lines: Range<Int>
  }

  /// The source of a run of text.
  struct Prose {
    var text: MarkdownText
    /// Whether the text may go on in source that has yet to arrive.
    var isOpen = false
  }

  struct Table {
    var alignments: [HorizontalAlignment?]
    var header: [Prose]
    var rows: [[Prose]]
  }

  var content: Content
  var lines: Range<Int>
}

/// What a link reference stands for.
struct MarkdownDefinition: Equatable {
  var destination: String
  var title: String?
}
