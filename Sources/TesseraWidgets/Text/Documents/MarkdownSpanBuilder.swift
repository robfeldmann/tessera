/// Lays emphasis, links, and images over the pieces of a text, which gives its spans.
struct MarkdownSpanBuilder {
  let pieces: [MarkdownInlineParser.Piece]
  let targets: [MarkdownInlineParser.Target]
  let buffer: [UInt8]

  private var spans: [MarkdownSpan] = []
  /// The text of the span the next piece may go on with.
  private var text: [UInt8] = []
  private var textTraits: MarkdownSpan.Traits = []
  private var link: MarkdownLink?
  /// The piece after the link, and the first of its spans.
  private var linkEnd = 0
  private var linkStart = 0
  private var linkCount = 0

  init(
    pieces: [MarkdownInlineParser.Piece],
    targets: [MarkdownInlineParser.Target],
    buffer: [UInt8]
  ) {
    self.pieces = pieces
    self.targets = targets
    self.buffer = buffer
  }

  consuming func build() -> [MarkdownSpan] {
    var emphasis: Int32 = 0
    var strikethrough: Int32 = 0
    var strong: Int32 = 0
    var imageEnd = 0
    for (index, piece) in pieces.enumerated() {
      emphasis += piece.emphasis
      strikethrough += piece.strikethrough
      strong += piece.strong
      guard index >= imageEnd else {
        continue
      }
      var traits: MarkdownSpan.Traits = []
      if emphasis > 0 { traits.insert(.emphasis) }
      if strikethrough > 0 { traits.insert(.strikethrough) }
      if strong > 0 { traits.insert(.strong) }
      if link != nil, index >= linkEnd {
        closeLink()
      }
      if let target = piece.target.map({ targets[$0] }) {
        if target.isImage {
          append(image: target, from: index, traits: traits)
          imageEnd = target.end
          continue
        }
        if link == nil {
          openLink(target)
        }
      }
      append(piece, traits: traits)
    }
    closeLink()
    return spans
  }

  private mutating func append(
    _ piece: MarkdownInlineParser.Piece,
    traits: MarkdownSpan.Traits
  ) {
    let form: MarkdownSpan.Form
    switch piece.form {
    case .text:
      guard !piece.text.isEmpty else {
        return
      }
      if traits != textTraits {
        flushText()
        textTraits = traits
      }
      text.append(contentsOf: buffer[piece.text])
      return
    case .code: form = .code
    case .hardBreak: form = .hardBreak
    case .html: form = .html
    case .math: form = .math
    case .softBreak: form = .softBreak
    }
    flushText()
    let isBreak = form == .hardBreak || form == .softBreak
    spans.append(
      MarkdownSpan(
        isBreak ? "\n" : MarkdownText.string(buffer[piece.text], .prose),
        form: form, traits: traits, link: link))
  }

  private mutating func append(
    image target: MarkdownInlineParser.Target,
    from start: Int,
    traits: MarkdownSpan.Traits
  ) {
    flushText()
    var description: [UInt8] = []
    for piece in pieces[start..<target.end] {
      description.append(contentsOf: buffer[piece.text])
    }
    let image = MarkdownImage(
      description: MarkdownText.string(description[...], .prose),
      source: target.destination, title: target.title)
    spans.append(
      MarkdownSpan(image.description, form: .image(image), traits: traits, link: link))
  }

  private mutating func flushText() {
    guard !text.isEmpty else {
      return
    }
    spans.append(
      MarkdownSpan(MarkdownText.string(text[...], .prose), traits: textTraits, link: link)
    )
    text.removeAll(keepingCapacity: true)
  }

  private mutating func openLink(_ target: MarkdownInlineParser.Target) {
    flushText()
    link = MarkdownLink(
      target.destination, title: target.title, isAddress: target.isAddress,
      number: linkCount)
    linkCount += 1
    linkEnd = target.end
    linkStart = spans.count
  }

  private mutating func closeLink() {
    flushText()
    guard let closing = link else {
      return
    }
    link = nil
    if !closing.isAddress, linkStart + 1 == spans.count,
      spans[linkStart].text == closing.destination
    {
      spans[linkStart].link?.isAddress = true
    }
  }
}
