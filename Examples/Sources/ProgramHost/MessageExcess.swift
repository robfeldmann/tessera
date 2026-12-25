import TernWire

/// Takes what is over the protocol's limit of a message out of a program's output.
///
/// The decoder abandons a message once it is too long and gives the rest of it as other
/// output, which would be read as text. The rest is dropped here, up to the message's end,
/// and a cancel character in its place makes the decoder abandon the message.
struct MessageExcess {
  private enum State {
    case ground
    /// After `ESC`.
    case escape
    /// After `ESC _` and the first `matched` bytes of `tsp;`.
    case introducer(matched: Int)
    /// After `length` bytes of a message.
    case message(length: Int)
    /// Behind the limit of a message.
    case excess
  }

  private static let escape: UInt8 = 0x1B
  private static let bell: UInt8 = 0x07
  private static let cancel: UInt8 = 0x18
  private static let introducer = Array("\(TSPProtocol.identifier);".utf8)
  /// The most bytes the decoder takes behind the introducer.
  private static let limit = TSPProtocol.stringLimit - introducer.count

  private var state = State.ground

  /// The next piece of the output, `bytes`, without what is over the limit.
  mutating func removed(from bytes: [UInt8]) -> [UInt8] {
    // Set once something is taken out, which for most programs is never.
    var kept: [UInt8] = []
    var isCut = false
    for (index, byte) in bytes.enumerated() {
      let next = next(after: byte)
      if !isCut, case .excess = next {
        isCut = true
        kept = Array(bytes[..<index])
      }
      switch (state, next) {
      case (.excess, .excess):
        break
      case (_, .excess):
        kept.append(Self.cancel)
      default:
        if isCut { kept.append(byte) }
      }
      state = next
    }
    return isCut ? kept : bytes
  }

  private func next(after byte: UInt8) -> State {
    if byte == Self.escape {
      return .escape
    }
    switch state {
    case .ground:
      return .ground
    case .escape:
      return byte == UInt8(ascii: "_") ? .introducer(matched: 0) : .ground
    case .introducer(let matched):
      guard byte == Self.introducer[matched] else {
        return .ground
      }
      return matched + 1 == Self.introducer.count
        ? .message(length: 0) : .introducer(matched: matched + 1)
    case .message(let length):
      if byte == Self.bell {
        return .ground
      }
      return length == Self.limit ? .excess : .message(length: length + 1)
    case .excess:
      return byte == Self.bell ? .ground : .excess
    }
  }
}
