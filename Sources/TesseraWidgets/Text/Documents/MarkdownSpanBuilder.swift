/// Lays emphasis, links, and images over the pieces of a text, which gives its spans.
struct MarkdownSpanBuilder {
  let pieces: [MarkdownInlineParser.Piece]
  let targets: [MarkdownInlineParser.Target]
  let buffer: [UInt8]
  /// Where the text the pieces are of came from.
  let origin: MarkdownOrigin

  private var spans: [MarkdownSpan] = []
  /// The text of the span the next piece may go on with.
  private var text = MarkdownText()
  private var textTraits: MarkdownSpan.Traits = []
  private var link: MarkdownLink?
  /// Where the open link starts in the source.
  private var linkSource = 0
  /// The piece after the link, and the first of its spans.
  private var linkEnd = 0
  private var linkStart = 0
  private var linkCount = 0

  init(
    pieces: [MarkdownInlineParser.Piece],
    targets: [MarkdownInlineParser.Target],
    buffer: [UInt8],
    origin: MarkdownOrigin
  ) {
    self.pieces = pieces
    self.targets = targets
    self.buffer = buffer
    self.origin = origin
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
          openLink(target, at: origin.source(of: piece.source).lowerBound)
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
      text.append(buffer[piece.text], for: piece.source, of: origin)
      return
    case .code: form = .code
    case .hardBreak: form = .hardBreak
    case .html: form = .html
    case .math: form = .math
    case .softBreak: form = .softBreak
    }
    flushText()
    var content = MarkdownText(at: origin.source(of: piece.source).lowerBound)
    content.append(buffer[piece.text], for: piece.source, of: origin)
    let isBreak = form == .hardBreak || form == .softBreak
    let (text, origin) = content.resolved(isBreak ? .lines : .prose)
    spans.append(
      MarkdownSpan(text, form: form, traits: traits, link: link, origin: origin))
  }

  private mutating func append(
    image target: MarkdownInlineParser.Target,
    from start: Int,
    traits: MarkdownSpan.Traits
  ) {
    flushText()
    let opener = pieces[start].source.upperBound
    var content = MarkdownText(at: self.origin.source(of: opener..<opener).lowerBound)
    for piece in pieces[start..<target.end] {
      content.append(buffer[piece.text], for: piece.source, of: self.origin)
    }
    let (description, origin) = content.resolved(.prose)
    let image = MarkdownImage(
      description: description, source: target.destination, title: target.title,
      origin: origin)
    spans.append(
      MarkdownSpan(
        description, form: .image(image), traits: traits, link: link, origin: origin))
  }

  private mutating func flushText() {
    guard !text.bytes.isEmpty else {
      return
    }
    let (content, origin) = text.resolved(.prose)
    spans.append(
      MarkdownSpan(content, traits: textTraits, link: link, origin: origin))
    text = MarkdownText()
  }

  private mutating func openLink(_ target: MarkdownInlineParser.Target, at source: Int) {
    flushText()
    linkSource = source
    link = MarkdownLink(
      target.destination, title: target.title, isAddress: target.isAddress,
      number: linkCount)
    linkCount += 1
    linkEnd = target.end
    linkStart = spans.count
  }

  private mutating func closeLink() {
    flushText()
    guard var closing = link else {
      return
    }
    link = nil
    // A link without text reads as its address.
    if linkStart == spans.count, let destination = closing.destination,
      !destination.isEmpty
    {
      var origin = MarkdownOrigin(at: linkSource)
      origin.append(destination.utf8.count, from: linkSource..<linkSource)
      closing.isAddress = true
      spans.append(
        MarkdownSpan(destination, traits: textTraits, link: closing, origin: origin))
      return
    }
    if !closing.isAddress, linkStart + 1 == spans.count,
      spans[linkStart].text == closing.destination
    {
      spans[linkStart].link?.isAddress = true
    }
  }
}
