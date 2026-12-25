import TesseraCore

/// A run of text in a Markdown block that has one look.
package struct MarkdownSpan: Equatable, Sendable {
  /// What a span is, apart from its emphasis.
  package enum Form: Equatable, Sendable {
    case code
    /// A line break the source asks for.
    case hardBreak
    /// An HTML tag or comment, as written.
    case html
    /// An image inside a line; the span's text is its description.
    case image(MarkdownImage)
    /// The span a program put in place of the text; the span's text is its content.
    case mark(TextSpan)
    /// A formula as written, its delimiters included.
    case math
    /// The end of a source line inside a paragraph.
    case softBreak
    case text
  }

  /// The emphasis on a span, which adds up.
  package struct Traits: OptionSet, Sendable {
    package static let emphasis = Self(rawValue: 1 << 0)
    package static let strikethrough = Self(rawValue: 1 << 1)
    package static let strong = Self(rawValue: 1 << 2)

    package let rawValue: UInt8

    package init(rawValue: UInt8) {
      self.rawValue = rawValue
    }
  }

  /// The text; a line break for either form of break.
  package var text: String
  package var form: Form
  package var traits: Traits
  package var link: MarkdownLink?
  /// Where the text came from.
  package var origin: MarkdownOrigin

  package init(
    _ text: String,
    form: Form = .text,
    traits: Traits = [],
    link: MarkdownLink? = nil,
    origin: MarkdownOrigin = MarkdownOrigin()
  ) {
    self.text = text
    self.form = form
    self.traits = traits
    self.link = link
    self.origin = origin
  }
}

/// The link a span belongs to.
package struct MarkdownLink: Equatable, Sendable {
  /// Where the link goes, or `nil` while its address is still arriving.
  package var destination: String?
  package var title: String?
  /// Whether the link's text is its address.
  package var isAddress: Bool
  /// The link's number among those of its text. Neighbouring spans with the same number
  /// are one link; two links side by side may share a destination.
  package var number: Int

  package init(
    _ destination: String?,
    title: String? = nil,
    isAddress: Bool = false,
    number: Int = 0
  ) {
    self.destination = destination
    self.title = title
    self.isAddress = isAddress
    self.number = number
  }
}
