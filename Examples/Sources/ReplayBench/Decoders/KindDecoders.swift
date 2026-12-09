/// The decoders of every kind, each in the file of its page.
///
/// A kind's decoder builds the kind's view with the smallest initializer, then sets each
/// prop the node carries through the kind's own variable, so a kind is one function and
/// one line per prop. The wire's spelling of a prop's value is read by the value's own
/// ``WireDecodable`` conformance, never by the kind.
enum KindDecoders {
  /// Every kind's decoder.
  static var all: [KindDecoder] {
    chromeDecoders() + dataDecoders() + elDecoders() + inputDecoders() + layoutDecoders()
      + listsDecoders() + motionDecoders() + textDecoders() + workDecoders()
  }
}
