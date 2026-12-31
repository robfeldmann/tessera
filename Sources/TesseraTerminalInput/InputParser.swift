import TesseraTerminalCore

/// Parses raw terminal input bytes into semantic terminal events.
public struct InputParser: Sendable {
  private enum State: Sendable {
    case apc(accumulated: [UInt8])
    case bracketedPaste(matchedEndMarkerBytes: Int)
    /// The bytes so far are in `csiBuffer`.
    case csi
    case escape
    case ground
    case osc(accumulated: [UInt8])
    case ss3(accumulated: [UInt8])
    /// The bytes so far of a character, after the ESC of Alt if it had one.
    case utf8(expectedCount: Int, accumulated: [UInt8])
  }

  private enum AssociatedTextResult: Equatable {
    case invalid
    case valid(String?)

    var value: String? {
      guard case .valid(let value) = self else {
        return nil
      }
      return value
    }
  }

  private struct CSIParameters: Sendable {
    var rawBytes: [UInt8]
    var parameters: [[Int?]]

    init?(rawBytes: [UInt8]) {
      self.rawBytes = rawBytes
      parameters = []
      var currentParameter: [Int?] = []
      var value: Int?
      var hasDigits = false

      func finishSubparameter() {
        currentParameter.append(hasDigits ? value : nil)
        value = nil
        hasDigits = false
      }

      func finishParameter() {
        finishSubparameter()
        parameters.append(currentParameter)
        currentParameter = []
      }

      for byte in rawBytes {
        switch byte {
        case 0x30...0x39:
          let digit = Int(byte - 0x30)
          let (shifted, shiftOverflow) = (value ?? 0).multipliedReportingOverflow(by: 10)
          let (sum, sumOverflow) = shifted.addingReportingOverflow(digit)
          guard !shiftOverflow, !sumOverflow else {
            return nil
          }
          value = sum
          hasDigits = true

        case 0x3A:
          finishSubparameter()

        case 0x3B:
          finishParameter()

        default:
          return nil
        }
      }

      finishParameter()
    }
  }

  private static let bracketedPasteStartMarker: [UInt8] = [
    0x1B, 0x5B, 0x32, 0x30, 0x30, 0x7E,
  ]
  private static let bracketedPasteEndMarker: [UInt8] = [
    0x1B, 0x5B, 0x32, 0x30, 0x31, 0x7E,
  ]

  /// The idle flushes after which a paste may have lost its end: a second, with one every
  /// 25 ms of idle input.
  package static let pasteIdleLimit = 40

  private static let apcByteCap = 4_096
  private static let apcIntroducer: [UInt8] = [0x1B, 0x5F]
  private static let altUnderscoreKey = InputEvent.key(
    Key(code: .character("_"), modifiers: .alt)
  )
  /// The longest CSI sequence the parser buffers, far above what any report or key takes.
  private static let csiByteCap = 4_096
  /// The longest OSC reply the parser buffers: `4;15;rgba:ffff/ffff/ffff/ffff` is 29
  /// bytes after the introducer, so anything longer is not a color reply.
  private static let oscByteCap = 64
  private static let oscIntroducer: [UInt8] = [0x1B, 0x5D]
  private static let altRightBracketKey = InputEvent.key(
    Key(code: .character("]"), modifiers: .alt)
  )

  private var state: State = .ground
  private var bracketedPasteBuffer: [UInt8] = []
  private var csiBuffer: [UInt8] = []
  /// The idle flushes since the paste under way last grew.
  private var pasteIdleFlushes = 0
  /// Whether input went idle after the ESC that a whole reply waits on. The ESC is then the
  /// Escape key, unless the `\` that ends the reply still comes.
  private var isReplyEscapeIdle = false

  /// Whether the parser is waiting to disambiguate a bare Escape byte, or an Escape
  /// followed by `]` or `_`, which is either that key with Alt or the start of a reply.
  package var isWaitingForEscape: Bool {
    switch state {
    case .escape:
      true
    case .osc(let accumulated):
      accumulated == Self.oscIntroducer
    case .apc(let accumulated):
      accumulated == Self.apcIntroducer
    case .bracketedPaste, .csi, .ground, .ss3, .utf8:
      false
    }
  }

  /// Creates an empty parser.
  public init() {}

  /// Parses a single raw byte using a fresh parser.
  public static func parse(_ byte: UInt8) -> InputEvent? {
    var parser = Self()
    return parser.feed(byte).first
  }

  /// Whether `read`, all the bytes of one read, is Ctrl-C and nothing else.
  ///
  /// The rest of a slow paste passes for the key only if the character comes by itself.
  static func isInterrupt(_ read: [UInt8]) -> Bool {
    // Longer than any way to write the key.
    guard read.count <= 64 else {
      return false
    }
    var parser = Self()
    let events = parser.feed(contentsOf: read) + parser.flush()
    return !events.isEmpty
      && events.allSatisfy { event in
        guard case .key(let reported) = event else {
          return false
        }
        let key = reported.standard
        return key.code == .character("c")
          && key.modifiers.subtracting([.capsLock, .numLock]) == .control
      }
  }

  /// Feeds one byte into the parser.
  public mutating func feed(_ byte: UInt8) -> [InputEvent] {
    switch state {
    case .apc(let accumulated):
      return parseAPC(byte, accumulated: accumulated)

    case .bracketedPaste(let matchedEndMarkerBytes):
      guard
        let event = parseBracketedPaste(
          byte,
          matchedEndMarkerBytes: matchedEndMarkerBytes
        )
      else {
        return []
      }
      return [event]

    case .csi:
      return parseCSI(byte)

    case .osc(let accumulated):
      return parseOSC(byte, accumulated: accumulated)

    case .escape:
      return parseEscape(byte)

    case .ground:
      return parseGround(byte)

    case .ss3(let accumulated):
      return parseSS3(byte, accumulated: accumulated)

    case .utf8(let expectedCount, var accumulated):
      guard byte.isUTF8Continuation else {
        return restart(at: byte, abandoning: accumulated)
      }

      accumulated.append(byte)
      guard accumulated.count == expectedCount else {
        state = .utf8(expectedCount: expectedCount, accumulated: accumulated)
        return []
      }

      state = .ground
      let hasAlt = accumulated.first == 0x1B
      guard
        let string = String(
          validating: accumulated.dropFirst(hasAlt ? 1 : 0), as: UTF8.self),
        let character = string.first
      else {
        return [.unknown(accumulated)]
      }

      return [.key(Key(code: .character(character), modifiers: hasAlt ? .alt : []))]
    }
  }

  /// Feeds a sequence of bytes into the parser.
  public mutating func feed<S: Sequence>(
    contentsOf bytes: S
  ) -> [InputEvent] where S.Element == UInt8 {
    if case .bracketedPaste = state {
      if pasteIdleFlushes >= Self.pasteIdleLimit {
        pasteIdleFlushes = 0
        let read = Array(bytes)
        // Only Ctrl-C ends a paste that stalled: the rest of a slow one must not be typed.
        let abandoned = Self.isInterrupt(read) ? flush() : []
        return abandoned + feed(contentsOf: read)
      }
      bracketedPasteBuffer.reserveCapacity(
        bracketedPasteBuffer.count + bytes.underestimatedCount
      )
    }

    var events: [InputEvent] = []
    events.reserveCapacity(1)
    for byte in bytes {
      switch state {
      case .bracketedPaste(let matchedEndMarkerBytes):
        if let event = parseBracketedPaste(
          byte,
          matchedEndMarkerBytes: matchedEndMarkerBytes
        ) {
          events.append(event)
        }

      case .apc, .csi, .escape, .ground, .osc, .ss3, .utf8:
        events.append(contentsOf: feed(byte))
      }
    }
    return events
  }

  /// Flushes a pending bare Escape byte, or a pending Escape and `]` or `_`, if present.
  ///
  /// An Escape after a reply that was cut short is a key too. After a whole reply it may
  /// be half of the `ESC \` that ends it, so there the next byte decides.
  ///
  /// A paste goes on past idle input. After a second of it, Ctrl-C on its own in a read
  /// ends the paste, whose bytes are then unknown input.
  package mutating func flushPendingEscape() -> [InputEvent] {
    let ended: InputEvent
    let reply: [UInt8]
    switch state {
    case .bracketedPaste:
      pasteIdleFlushes += 1
      return []
    case .apc(let accumulated) where accumulated.last == 0x1B:
      reply = accumulated.dropLast()
      ended = decodeAPC(accumulated + [0x5C])
    case .osc(let accumulated) where accumulated.last == 0x1B:
      reply = accumulated.dropLast()
      ended = decodeOSC(accumulated + [0x5C])
    default:
      return isWaitingForEscape ? flush() : []
    }

    guard case .unknown = ended else {
      isReplyEscapeIdle = true
      return []
    }
    state = .ground
    return [.unknown(reply), .key(Key(code: .escape))]
  }

  /// Flushes any pending partial input.
  public mutating func flush() -> [InputEvent] {
    isReplyEscapeIdle = false
    pasteIdleFlushes = 0
    switch state {
    case .bracketedPaste(let matchedEndMarkerBytes):
      state = .ground
      let bytes =
        Self.bracketedPasteStartMarker + bracketedPasteBuffer
        + Self.bracketedPasteEndMarker.prefix(matchedEndMarkerBytes)
      bracketedPasteBuffer.removeAll(keepingCapacity: true)
      return [.unknown(Array(bytes))]
    case .apc(let accumulated):
      state = .ground
      guard accumulated == Self.apcIntroducer else {
        return [.unknown(accumulated)]
      }
      return [Self.altUnderscoreKey]

    case .csi:
      state = .ground
      return [.unknown(csiBuffer)]

    case .ss3(let accumulated):
      state = .ground
      return [.unknown(accumulated)]

    case .osc(let accumulated):
      state = .ground
      guard accumulated == Self.oscIntroducer else {
        return [.unknown(accumulated)]
      }
      return [Self.altRightBracketKey]

    case .escape:
      state = .ground
      return [.key(Key(code: .escape))]

    case .ground:
      return []

    case .utf8(_, let accumulated):
      state = .ground
      return [.unknown(accumulated)]
    }
  }

  private mutating func parseBracketedPaste(
    _ byte: UInt8,
    matchedEndMarkerBytes: Int
  ) -> InputEvent? {
    pasteIdleFlushes = 0
    let endMarker = Self.bracketedPasteEndMarker
    var matchedEndMarkerBytes = matchedEndMarkerBytes

    if byte == endMarker[matchedEndMarkerBytes] {
      matchedEndMarkerBytes += 1

      if matchedEndMarkerBytes == endMarker.count {
        state = .ground
        // swiftlint:disable:next optional_data_string_conversion
        let payload = String(decoding: bracketedPasteBuffer, as: UTF8.self)
        bracketedPasteBuffer.removeAll(keepingCapacity: true)
        return .paste(payload)
      }

      state = .bracketedPaste(matchedEndMarkerBytes: matchedEndMarkerBytes)
      return nil
    }

    if matchedEndMarkerBytes > 0 {
      bracketedPasteBuffer.append(contentsOf: endMarker.prefix(matchedEndMarkerBytes))
      matchedEndMarkerBytes = 0
    }

    if byte == endMarker[0] {
      state = .bracketedPaste(matchedEndMarkerBytes: 1)
      return nil
    }

    bracketedPasteBuffer.append(byte)
    state = .bracketedPaste(matchedEndMarkerBytes: 0)
    return nil
  }

  /// Collects a Kitty graphics response, `ESC _ G body` ended by `ESC \`.
  ///
  /// `ESC _` is also Alt+`_`, and a user's typing must not disappear into a response that
  /// never ends, so any first byte but `G` gives that key and is parsed again from ground.
  /// Within a response, CAN and SUB cancel it as `.unknown`. An ESC that ends nothing, or
  /// a control key other than BS, Tab, LF, VT, FF, and CR, abandons it as `.unknown` and
  /// is parsed again too; those six may stand inside a command string (ECMA-48) and stay
  /// part of the response.
  private mutating func parseAPC(_ byte: UInt8, accumulated: [UInt8]) -> [InputEvent] {
    if accumulated == Self.apcIntroducer {
      guard byte == 0x47 else {
        state = .ground
        return [Self.altUnderscoreKey] + feed(byte)
      }
    } else if accumulated.last == 0x1B {
      guard byte == 0x5C else {
        return cutReplyShort(at: byte, accumulated: accumulated)
      }
      state = .ground
      isReplyEscapeIdle = false
      return [decodeAPC(accumulated + [byte])]
    }

    switch byte {
    case 0x18, 0x1A:
      state = .ground
      return [.unknown(accumulated)]

    case 0x00...0x07, 0x0E...0x19, 0x1C...0x1F:
      return restart(at: byte, abandoning: accumulated)

    default:
      break
    }

    // An ESC is kept past the limit: it ends the response or starts a key.
    let sequence = accumulated + [byte]
    guard byte == 0x1B || sequence.count < Self.apcByteCap else {
      state = .ground
      return [.unknown(sequence)]
    }

    state = .apc(accumulated: sequence)
    return []
  }

  /// Gives up a reply whose last byte is an ESC that `byte` does not make the end of it.
  private mutating func cutReplyShort(
    at byte: UInt8, accumulated: [UInt8]
  ) -> [InputEvent] {
    let reply = Array(accumulated.dropLast())
    guard isReplyEscapeIdle else {
      return restart(at: 0x1B, abandoning: reply) + feed(byte)
    }
    isReplyEscapeIdle = false
    state = .ground
    return [.unknown(reply), .key(Key(code: .escape))] + feed(byte)
  }

  /// Decodes a terminated Kitty graphics response; `sequence` is the whole response,
  /// introducer, `G`, and terminator included.
  private func decodeAPC(_ sequence: [UInt8]) -> InputEvent {
    let body = sequence.dropFirst(3).dropLast(2)
    guard let response = KittyGraphicsResponse(decoding: body) else {
      return .unknown(sequence)
    }
    return .kittyGraphicsResponse(response)
  }

  /// Collects an OSC reply, `ESC ] body` ended by BEL or `ESC \`.
  ///
  /// `ESC ]` is also Alt+`]`, and a user's typing must not disappear into a reply that
  /// never ends, so the parser buffers only what a color reply can contain: a digit
  /// first, then digits, `;`, `:`, `/`, hex digits, and the letters of `rgb` and `rgba`.
  /// Any other byte abandons the reply as `.unknown` and is parsed again from ground.
  private mutating func parseOSC(_ byte: UInt8, accumulated: [UInt8]) -> [InputEvent] {
    if accumulated == Self.oscIntroducer {
      guard byte.isASCIIDigit else {
        state = .ground
        return [Self.altRightBracketKey] + feed(byte)
      }
    } else if accumulated.last == 0x1B {
      guard byte == 0x5C else {
        return cutReplyShort(at: byte, accumulated: accumulated)
      }
      state = .ground
      isReplyEscapeIdle = false
      return [decodeOSC(accumulated + [byte])]
    }

    switch byte {
    case 0x07:
      state = .ground
      return [decodeOSC(accumulated + [byte])]

    case 0x1B:
      state = .osc(accumulated: accumulated + [byte])
      return []

    case _ where byte.isOSCColorReplyByte:
      let sequence = accumulated + [byte]
      guard sequence.count < Self.oscByteCap else {
        state = .ground
        return [.unknown(sequence)]
      }
      state = .osc(accumulated: sequence)
      return []

    default:
      state = .ground
      return [.unknown(accumulated)] + feed(byte)
    }
  }

  /// Decodes a terminated OSC reply; `sequence` is the whole reply, introducer and
  /// terminator included.
  private func decodeOSC(_ sequence: [UInt8]) -> InputEvent {
    let terminatorLength = sequence.last == 0x07 ? 1 : 2
    let body = sequence.dropFirst(2).dropLast(terminatorLength)
    guard let reply = TerminalColorReply(oscBody: body) else {
      return .unknown(sequence)
    }
    return .colorReport(reply)
  }

  private func csiCode(finalByte: UInt8, params: String, parameterBytes: [UInt8]) -> Key?
  {
    switch finalByte {
    case 0x41:
      return modifiedCSIKey(defaultCode: .up, parameterBytes: parameterBytes)
    case 0x42:
      return modifiedCSIKey(defaultCode: .down, parameterBytes: parameterBytes)
    case 0x43:
      return modifiedCSIKey(defaultCode: .right, parameterBytes: parameterBytes)
    case 0x44:
      return modifiedCSIKey(defaultCode: .left, parameterBytes: parameterBytes)
    case 0x45:
      return modifiedCSIKey(defaultCode: .keypad(.begin), parameterBytes: parameterBytes)
    case 0x46:
      return modifiedCSIKey(defaultCode: .end, parameterBytes: parameterBytes)
    case 0x48:
      return modifiedCSIKey(defaultCode: .home, parameterBytes: parameterBytes)
    case 0x50:
      return modifiedCSIKey(defaultCode: .function(1), parameterBytes: parameterBytes)
    case 0x51:
      return modifiedCSIKey(defaultCode: .function(2), parameterBytes: parameterBytes)
    case 0x53:
      return modifiedCSIKey(defaultCode: .function(4), parameterBytes: parameterBytes)
    case 0x5A where params.isEmpty:
      return Key(code: .tab, modifiers: .shift)
    case 0x75:
      guard let parameters = CSIParameters(rawBytes: parameterBytes) else {
        return nil
      }
      return kittyKey(parameters: parameters)
    case 0x7E:
      return tildeCSIKey(parameterBytes: parameterBytes)
    default:
      return nil
    }
  }

  // swiftlint:disable cyclomatic_complexity
  private func keyCode(forTildeParameter parameter: Int) -> KeyCode? {
    switch parameter {
    case 1, 7:
      return .home
    case 2:
      return .insert
    case 3:
      return .delete
    case 4, 8:
      return .end
    case 5:
      return .pageUp
    case 6:
      return .pageDown
    case 11:
      return .function(1)
    case 12:
      return .function(2)
    case 13:
      return .function(3)
    case 14:
      return .function(4)
    case 15:
      return .function(5)
    case 17:
      return .function(6)
    case 18:
      return .function(7)
    case 19:
      return .function(8)
    case 20:
      return .function(9)
    case 21:
      return .function(10)
    case 23:
      return .function(11)
    case 24:
      return .function(12)
    case 57_427:
      return .keypad(.begin)
    default:
      return nil
    }
  }
  // swiftlint:enable cyclomatic_complexity

  private func modifiedCSIKey(defaultCode: KeyCode, parameterBytes: [UInt8]) -> Key? {
    guard let parameters = CSIParameters(rawBytes: parameterBytes) else {
      return nil
    }

    if parameterBytes.isEmpty {
      return Key(code: defaultCode)
    }

    guard
      let primaryParameter = parameters.parameters.first,
      primaryParameter.count == 1,
      primaryParameter.first.flatMap(\.self) == 1
    else {
      return nil
    }

    var modifiers: Modifiers = []
    var kind: KeyEventKind = .press
    guard parseModifierAndKind(parameters: parameters, into: &modifiers, and: &kind)
    else {
      return nil
    }

    return Key(code: defaultCode, modifiers: modifiers, kind: kind)
  }

  private func parseModifierAndKind(
    parameters: CSIParameters,
    allowingOmittedModifiers: Bool = false,
    into modifiers: inout Modifiers,
    and kind: inout KeyEventKind
  ) -> Bool {
    guard parameters.parameters.count <= 3 else {
      return false
    }

    guard parameters.parameters.count >= 2 else {
      modifiers = []
      kind = .press
      return true
    }

    let modifierParameter = parameters.parameters[1]
    if let encodedModifiers = modifierParameter.first.flatMap(\.self) {
      guard encodedModifiers > 0 else {
        return false
      }
      let rawModifiers = encodedModifiers - 1
      guard rawModifiers >= 0, rawModifiers <= Int(UInt8.max) else {
        return false
      }
      modifiers = Modifiers(rawValue: UInt8(rawModifiers))
    } else {
      guard
        allowingOmittedModifiers,
        parameters.parameters.count == 3,
        modifierParameter == [nil]
      else {
        return false
      }
      modifiers = []
    }

    if modifierParameter.count > 1 {
      guard let encodedKind = modifierParameter[1], modifierParameter.count == 2 else {
        return false
      }
      guard let parsedKind = kittyEventKind(encodedKind) else {
        return false
      }
      kind = parsedKind
    } else {
      kind = .press
    }

    return true
  }

  private func modifiers(encodedAs value: Int) -> Modifiers? {
    guard value > 0 else {
      return nil
    }
    let rawModifiers = value - 1
    guard rawModifiers >= 0, rawModifiers <= Int(UInt8.max) else {
      return nil
    }
    return Modifiers(rawValue: UInt8(rawModifiers))
  }

  private mutating func parseCSI(_ byte: UInt8) -> [InputEvent] {
    switch byte {
    case 0x20...0x3F:
      csiBuffer.append(byte)
      guard csiBuffer.count < Self.csiByteCap else {
        state = .ground
        return [.unknown(csiBuffer)]
      }
      return []

    case 0x40...0x7E:
      state = .ground
      csiBuffer.append(byte)
      let sequence = csiBuffer
      let parameterBytes = Array(sequence.dropFirst(2).dropLast())
      guard let params = String(validating: parameterBytes, as: UTF8.self) else {
        return [.unknown(sequence)]
      }
      if byte == 0x7E, params == "200" {
        bracketedPasteBuffer.removeAll(keepingCapacity: true)
        state = .bracketedPaste(matchedEndMarkerBytes: 0)
        return []
      }
      if byte == 0x49, params.isEmpty {
        return [.focusGained]
      }
      if byte == 0x4F, params.isEmpty {
        return [.focusLost]
      }
      if byte == 0x4D || byte == 0x6D {
        guard let event = mouseEvent(finalByte: byte, params: params) else {
          return [.unknown(sequence)]
        }
        return [.mouse(event)]
      }
      if byte == 0x6E, let event = colorSchemeNotificationEvent(params) {
        return [event]
      }
      if byte == 0x63, let event = primaryDeviceAttributesEvent(params) {
        return [event]
      }
      if byte == 0x75, let event = kittyKeyboardEnhancementFlagsEvent(params) {
        return [event]
      }
      if byte == 0x79, let event = privateModeStatusEvent(params) {
        return [event]
      }
      guard
        let code = csiCode(
          finalByte: byte, params: params, parameterBytes: parameterBytes)
      else {
        return [.unknown(sequence)]
      }
      return [.key(code)]

    case 0x7F:
      state = .ground
      csiBuffer.append(byte)
      return [.unknown(csiBuffer)]

    default:
      return restart(at: byte, abandoning: csiBuffer)
    }
  }

  /// Gives up the unfinished sequence that `byte` is no part of, and reads the byte as the
  /// start of what comes next: a control key, a character, or an ESC.
  private mutating func restart(
    at byte: UInt8, abandoning sequence: [UInt8]
  ) -> [InputEvent] {
    state = .ground
    return [.unknown(sequence)] + parseGround(byte)
  }

  private mutating func parseEscape(_ byte: UInt8) -> [InputEvent] {
    switch byte {
    case 0x1B:
      // The pending ESC was the key, and this one waits in its place.
      return [.key(Key(code: .escape))]
    case 0x5B:
      csiBuffer.removeAll(keepingCapacity: true)
      csiBuffer.append(0x1B)
      csiBuffer.append(byte)
      state = .csi
      return []

    case 0x4F:
      state = .ss3(accumulated: [0x1B, byte])
      return []

    case 0x5D:
      state = .osc(accumulated: Self.oscIntroducer)
      return []

    case 0x5F:
      state = .apc(accumulated: Self.apcIntroducer)
      return []

    case 0x0D:
      state = .ground
      return [.key(Key(code: .enter, modifiers: .alt))]

    case _ where byte.isControlKey:
      // The pending ESC was the key: a control key pressed right after it is not lost to it.
      state = .ground
      return [.key(Key(code: .escape))] + parseGround(byte)

    case 0x20...0x7E:
      state = .ground
      guard let scalar = Unicode.Scalar(UInt32(byte)) else {
        return [.unknown([0x1B, byte])]
      }
      return [.key(Key(code: .character(Character(scalar)), modifiers: .alt))]

    case 0x7F:
      state = .ground
      return [.key(Key(code: .backspace, modifiers: .alt))]

    case _ where byte.utf8SequenceLength > 1:
      state = .utf8(
        expectedCount: 1 + byte.utf8SequenceLength, accumulated: [0x1B, byte])
      return []

    default:
      state = .ground
      return [.unknown([0x1B, byte])]
    }
  }

  // swiftlint:disable cyclomatic_complexity
  private mutating func parseGround(_ byte: UInt8) -> [InputEvent] {
    switch byte {
    case 0x00:
      return [.key(Key(code: .character(" "), modifiers: .control))]

    // A line feed is Ctrl-J: in raw mode the terminal device leaves Enter's carriage return
    // as it is.
    case 0x01...0x1A where byte != 0x09 && byte != 0x0D:
      // The byte says nothing of the letter's case: it is the small one, as the kitty
      // encoding reports it and as a key pattern names it.
      let letter = Character(Unicode.Scalar(byte + 0x60))
      return [.key(Key(code: .character(letter), modifiers: .control))]

    // Ctrl with `\`, `]`, `^` and `_`. A terminal also sends 0x1F for Ctrl-minus, and
    // some for Ctrl-/; the byte does not say which.
    case 0x1C...0x1F:
      let punctuation = Character(Unicode.Scalar(byte + 0x40))
      return [.key(Key(code: .character(punctuation), modifiers: .control))]

    case 0x09:
      return [.key(Key(code: .tab))]

    case 0x0D:
      return [.key(Key(code: .enter))]

    case 0x1B:
      state = .escape
      return []

    case 0x20...0x7E:
      guard let scalar = Unicode.Scalar(UInt32(byte)) else {
        return [.unknown([byte])]
      }
      return [.key(Key(code: .character(Character(scalar))))]

    case 0x7F:
      return [.key(Key(code: .backspace))]

    case _ where byte.utf8SequenceLength > 1:
      state = .utf8(expectedCount: byte.utf8SequenceLength, accumulated: [byte])
      return []

    default:
      return [.unknown([byte])]
    }
  }
  // swiftlint:enable cyclomatic_complexity

  private mutating func parseSS3(_ byte: UInt8, accumulated: [UInt8]) -> [InputEvent] {
    guard (0x20...0x7F).contains(byte) else {
      return restart(at: byte, abandoning: accumulated)
    }
    state = .ground
    let sequence = accumulated + [byte]

    switch byte {
    case 0x41:
      return [.key(Key(code: .up))]
    case 0x42:
      return [.key(Key(code: .down))]
    case 0x43:
      return [.key(Key(code: .right))]
    case 0x44:
      return [.key(Key(code: .left))]
    case 0x50:
      return [.key(Key(code: .function(1)))]
    case 0x51:
      return [.key(Key(code: .function(2)))]
    case 0x52:
      return [.key(Key(code: .function(3)))]
    case 0x53:
      return [.key(Key(code: .function(4)))]
    default:
      return [.unknown(sequence)]
    }
  }

  private func kittyKey(parameters: CSIParameters) -> Key? {
    guard
      let primaryParameter = parameters.parameters.first,
      let primary = primaryParameter.first.flatMap(\.self)
    else {
      return nil
    }

    let associatedText = associatedText(parameters: parameters)
    guard associatedText != .invalid else {
      return nil
    }

    guard
      let code = kittyKeyCode(
        primary,
        allowUnidentifiedZero: associatedText.value != nil
      )
    else {
      return nil
    }

    let shiftedCode: KeyCode?
    if primaryParameter.count > 1, let shifted = primaryParameter[1] {
      guard let code = kittyKeyCode(shifted) else {
        return nil
      }
      shiftedCode = code
    } else {
      shiftedCode = nil
    }

    let baseLayoutCode: KeyCode?
    if primaryParameter.count > 2, let baseLayout = primaryParameter[2] {
      guard let code = kittyKeyCode(baseLayout) else {
        return nil
      }
      baseLayoutCode = code
    } else {
      baseLayoutCode = nil
    }

    guard primaryParameter.count <= 3 else {
      return nil
    }

    var modifiers: Modifiers = []
    var kind: KeyEventKind = .press
    guard
      parseModifierAndKind(
        parameters: parameters,
        allowingOmittedModifiers: true,
        into: &modifiers,
        and: &kind
      )
    else {
      return nil
    }

    return Key(
      code: code,
      modifiers: modifiers,
      kind: kind,
      shiftedCode: shiftedCode,
      baseLayoutCode: baseLayoutCode,
      associatedText: associatedText.value
    )
  }

  private func associatedText(parameters: CSIParameters) -> AssociatedTextResult {
    guard parameters.parameters.count > 2 else {
      return .valid(nil)
    }
    guard parameters.parameters.count == 3 else {
      return .invalid
    }

    let textParameter = parameters.parameters[2]
    if textParameter == [nil] {
      // A present-but-empty text field is zero code points, not a malformed one.
      return .valid("")
    }

    var scalars = String.UnicodeScalarView()
    for value in textParameter {
      guard
        let value,
        let scalar = Unicode.Scalar(value),
        !isControlAssociatedTextScalar(value)
      else {
        return .invalid
      }
      scalars.append(scalar)
    }
    return .valid(String(scalars))
  }

  private func isControlAssociatedTextScalar(_ value: Int) -> Bool {
    (0x00...0x1F).contains(value) || (0x7F...0x9F).contains(value)
  }

  private func kittyEventKind(_ value: Int) -> KeyEventKind? {
    switch value {
    case 1:
      return .press
    case 2:
      return .repeat
    case 3:
      return .release
    default:
      return nil
    }
  }

  // swiftlint:disable cyclomatic_complexity function_body_length
  private func kittyKeyCode(
    _ value: Int,
    allowUnidentifiedZero: Bool = false
  ) -> KeyCode? {
    switch value {
    case 0 where allowUnidentifiedZero:
      return .unidentified(0)
    case 0:
      return nil
    case 9:
      return .tab
    case 13:
      return .enter
    case 27:
      return .escape
    case 127:
      return .backspace
    case 57_358:
      return .capsLock
    case 57_359:
      return .scrollLock
    case 57_360:
      return .numLock
    case 57_361:
      return .printScreen
    case 57_362:
      return .pause
    case 57_363:
      return .menu
    case 57_376...57_398:
      return .function(value - 57_363)
    case 57_399...57_408:
      let keypads: [KeyCode.Keypad] = [
        .zero, .one, .two, .three, .four, .five, .six, .seven, .eight, .nine,
      ]
      return .keypad(keypads[value - 57_399])
    case 57_409...57_416:
      let keypads: [KeyCode.Keypad] = [
        .decimal, .divide, .multiply, .subtract, .add, .enter, .equal, .separator,
      ]
      return .keypad(keypads[value - 57_409])
    case 57_417...57_427:
      let keypads: [KeyCode.Keypad] = [
        .left, .right, .up, .down, .pageUp, .pageDown, .home, .end, .insert,
        .delete, .begin,
      ]
      return .keypad(keypads[value - 57_417])
    case 57_428...57_437:
      let media: [KeyCode.Media] = [
        .play, .pause, .playPause, .reverse, .stop, .fastForward, .rewind,
        .trackNext, .trackPrevious, .record,
      ]
      return .media(media[value - 57_428])
    case 57_438:
      return .media(.lowerVolume)
    case 57_439:
      return .media(.raiseVolume)
    case 57_440:
      return .media(.muteVolume)
    case 57_441...57_446:
      let modifiers: [KeyCode.Modifier] = [
        .leftShift, .leftControl, .leftAlt, .leftSuper, .leftHyper, .leftMeta,
      ]
      return .modifier(modifiers[value - 57_441])
    case 57_447...57_452:
      let modifiers: [KeyCode.Modifier] = [
        .rightShift, .rightControl, .rightAlt, .rightSuper, .rightHyper,
        .rightMeta,
      ]
      return .modifier(modifiers[value - 57_447])
    case 57_453:
      return .modifier(.isoLevel3Shift)
    case 57_454:
      return .modifier(.isoLevel5Shift)
    case 57_344...63_743:
      return .unidentified(value)
    default:
      guard let scalar = Unicode.Scalar(value) else {
        return nil
      }
      return .character(Character(scalar))
    }
  }
  // swiftlint:enable cyclomatic_complexity function_body_length

  private func mouseButton(_ code: Int) -> MouseButton? {
    switch code {
    case 0:
      return .left
    case 1:
      return .middle
    case 2:
      return .right
    default:
      return nil
    }
  }

  private func mouseEvent(finalByte: UInt8, params: String) -> MouseEvent? {
    guard params.first == "<" else {
      return nil
    }

    let values = mouseParameterValues(String(params.dropFirst()))
    guard
      values.count == 3,
      let buttonParameter = values.first,
      buttonParameter >= 0,
      buttonParameter <= 127,
      values[1] > 0,
      values[2] > 0
    else {
      return nil
    }

    let finalIsRelease = finalByte == 0x6D
    let hasMotionBit = buttonParameter & 32 != 0
    let hasWheelBit = buttonParameter & 64 != 0
    let lowButtonCode = buttonParameter & 3
    let position = TerminalPosition(column: values[1] - 1, row: values[2] - 1)
    let modifiers = mouseModifiers(encodedAs: buttonParameter)

    if finalIsRelease {
      guard !hasMotionBit, !hasWheelBit else {
        return nil
      }
      return MouseEvent(
        kind: .release(mouseButton(lowButtonCode)),
        position: position,
        modifiers: modifiers
      )
    }

    if hasWheelBit {
      guard !hasMotionBit else {
        return nil
      }
      let direction: MouseScrollDirection
      switch lowButtonCode {
      case 0:
        direction = .up
      case 1:
        direction = .down
      case 2:
        direction = .left
      case 3:
        direction = .right
      default:
        return nil
      }
      return MouseEvent(
        kind: .scroll(direction), position: position, modifiers: modifiers)
    }

    if hasMotionBit {
      guard let button = mouseButton(lowButtonCode) else {
        return MouseEvent(kind: .move, position: position, modifiers: modifiers)
      }
      return MouseEvent(kind: .drag(button), position: position, modifiers: modifiers)
    }

    guard let button = mouseButton(lowButtonCode) else {
      return nil
    }
    return MouseEvent(kind: .press(button), position: position, modifiers: modifiers)
  }

  private func mouseModifiers(encodedAs value: Int) -> Modifiers {
    var modifiers: Modifiers = []
    if value & 4 != 0 {
      modifiers.insert(.shift)
    }
    if value & 8 != 0 {
      modifiers.insert(.alt)
    }
    if value & 16 != 0 {
      modifiers.insert(.control)
    }
    return modifiers
  }

  private func tildeCSIKey(parameterBytes: [UInt8]) -> Key? {
    guard let parameters = CSIParameters(rawBytes: parameterBytes) else {
      return nil
    }
    guard
      let firstParameter = parameters.parameters.first,
      firstParameter.count == 1,
      let first = firstParameter.first.flatMap(\.self),
      let code = keyCode(forTildeParameter: first)
    else {
      return nil
    }

    var modifiers: Modifiers = []
    var kind: KeyEventKind = .press
    guard parseModifierAndKind(parameters: parameters, into: &modifiers, and: &kind)
    else {
      return nil
    }

    return Key(code: code, modifiers: modifiers, kind: kind)
  }
}

extension KittyGraphicsResponse {
  fileprivate init?(decoding payload: ArraySlice<UInt8>) {
    guard let text = String(validating: Array(payload), as: UTF8.self),
      let semicolon = text.firstIndex(of: ";")
    else {
      return nil
    }

    var id: KittyImageID?
    var placement: KittyPlacementID?
    for pair in text[..<semicolon].split(separator: ",") {
      let parts = pair.split(separator: "=", maxSplits: 1)
      guard parts.count == 2 else {
        return nil
      }
      switch parts[0] {
      case "i":
        guard let value = UInt32(parts[1]) else {
          return nil
        }
        id = KittyImageID(rawValue: value)
      case "p":
        guard let value = UInt32(parts[1]) else {
          return nil
        }
        placement = KittyPlacementID(rawValue: value)
      default:
        break
      }
    }

    self.init(
      id: id,
      placement: placement,
      message: String(text[text.index(after: semicolon)...])
    )
  }
}

extension TerminalColorReply {
  /// Decodes an OSC 10, OSC 11, or OSC 4 reply body: `10;SPEC`, `11;SPEC`, or `4;N;SPEC`.
  fileprivate init?(oscBody body: ArraySlice<UInt8>) {
    let fields = body.split(
      separator: 0x3B, maxSplits: 2, omittingEmptySubsequences: false)
    guard let command = fields.first.flatMap(Self.decimal) else {
      return nil
    }

    switch (command, fields.count) {
    case (10, 2), (11, 2):
      guard let color = TerminalRGBColor(oscColorSpec: fields[1]) else {
        return nil
      }
      self.init(role: command == 10 ? .foreground : .background, color: color)

    case (4, 3):
      guard let slot = Self.decimal(fields[1]), (0...15).contains(slot),
        let color = TerminalRGBColor(oscColorSpec: fields[2])
      else {
        return nil
      }
      self.init(role: .slot(slot), color: color)

    default:
      return nil
    }
  }

  private static func decimal(_ field: ArraySlice<UInt8>) -> Int? {
    guard (1...4).contains(field.count), field.allSatisfy(\.isASCIIDigit) else {
      return nil
    }
    return field.reduce(0) { $0 * 10 + Int($1 - 0x30) }
  }
}

extension TerminalRGBColor {
  /// Decodes `rgb:R/G/B` or `rgba:R/G/B/A`, each channel 1 to 4 hex digits, scaling the
  /// color channels to 8 bits as `round(v * 255 / (16^d - 1))` for `d` digits. The alpha
  /// channel is validated and ignored.
  fileprivate init?(oscColorSpec spec: ArraySlice<UInt8>) {
    let channelFields: ArraySlice<UInt8>
    let expectedChannelCount: Int
    if spec.starts(with: "rgb:".utf8) {
      channelFields = spec.dropFirst(4)
      expectedChannelCount = 3
    } else if spec.starts(with: "rgba:".utf8) {
      channelFields = spec.dropFirst(5)
      expectedChannelCount = 4
    } else {
      return nil
    }

    let channels = channelFields.split(separator: 0x2F, omittingEmptySubsequences: false)
    guard channels.count == expectedChannelCount else {
      return nil
    }
    var scaled: [UInt8] = []
    for channel in channels {
      guard let value = Self.scaledChannel(channel) else {
        return nil
      }
      scaled.append(value)
    }
    self.init(red: scaled[0], green: scaled[1], blue: scaled[2])
  }

  private static func scaledChannel(_ digits: ArraySlice<UInt8>) -> UInt8? {
    guard (1...4).contains(digits.count) else {
      return nil
    }
    var value = 0
    for digit in digits {
      guard let nibble = digit.hexValue else {
        return nil
      }
      value = value << 4 | nibble
    }
    let maximum = (1 << (4 * digits.count)) - 1
    return UInt8((2 * value * 255 + maximum) / (2 * maximum))
  }
}

private func colorSchemeNotificationEvent(_ params: String) -> InputEvent? {
  switch params {
  case "?997;1":
    .colorSchemeChanged(.dark)
  case "?997;2":
    .colorSchemeChanged(.light)
  default:
    nil
  }
}

extension UInt8 {
  fileprivate var isUTF8Continuation: Bool {
    (0x80...0xBF).contains(self)
  }

  /// Whether the byte is one that Ctrl with a letter, Space, `\`, `]`, `^` or `_` sends,
  /// Tab and Enter among them. ESC, 0x1B, is none of them: it starts a sequence.
  fileprivate var isControlKey: Bool {
    self <= 0x1F && self != 0x1B
  }

  /// How many bytes the UTF-8 character that starts with this byte has, or 0 when none does.
  fileprivate var utf8SequenceLength: Int {
    switch self {
    case 0x00...0x7F: 1
    case 0xC2...0xDF: 2
    case 0xE0...0xEF: 3
    case 0xF0...0xF4: 4
    default: 0
    }
  }

  fileprivate var isASCIIDigit: Bool {
    (0x30...0x39).contains(self)
  }

  /// Whether this byte can appear in an OSC color reply body.
  fileprivate var isOSCColorReplyByte: Bool {
    switch self {
    case 0x30...0x39, 0x3A, 0x3B, 0x2F, 0x41...0x46, 0x61...0x66, 0x67, 0x72:
      true
    default:
      false
    }
  }

  /// The value of this byte as a hexadecimal digit, or nil when it is not one.
  fileprivate var hexValue: Int? {
    switch self {
    case 0x30...0x39:
      Int(self - 0x30)
    case 0x41...0x46:
      Int(self - 0x41 + 10)
    case 0x61...0x66:
      Int(self - 0x61 + 10)
    default:
      nil
    }
  }
}

private func primaryDeviceAttributesEvent(_ params: String) -> InputEvent? {
  guard params.first == "?" else {
    return nil
  }
  let fields = params.dropFirst().split(separator: ";", omittingEmptySubsequences: false)
  var values: [Int] = []
  values.reserveCapacity(fields.count)
  for field in fields {
    guard let value = Int(field) else {
      return nil
    }
    values.append(value)
  }
  return .primaryDeviceAttributes(values)
}

private func kittyKeyboardEnhancementFlagsEvent(_ params: String) -> InputEvent? {
  guard params.first == "?" else {
    return nil
  }
  let flagsText = params.dropFirst()
  guard !flagsText.isEmpty, let flags = Int(flagsText), flags >= 0 else {
    return nil
  }
  return .kittyKeyboardEnhancementFlags(flags)
}

private func privateModeStatusEvent(_ params: String) -> InputEvent? {
  guard params.first == "?", params.last == "$" else {
    return nil
  }
  let body = params.dropFirst().dropLast()
  let fields = body.split(separator: ";", omittingEmptySubsequences: false)
  guard
    fields.count == 2,
    let mode = Int(fields[0]),
    let rawState = Int(fields[1]),
    let state = PrivateModeState(rawValue: rawState)
  else {
    return nil
  }
  return .privateModeStatus(PrivateModeStatus(mode: mode, state: state))
}

extension PrivateModeState {
  fileprivate init?(rawValue: Int) {
    switch rawValue {
    case 0:
      self = .notRecognized
    case 1:
      self = .set
    case 2:
      self = .reset
    case 3:
      self = .permanentlySet
    case 4:
      self = .permanentlyReset
    default:
      return nil
    }
  }
}

private func csiParameterValues(_ params: String) -> [Int] {
  params.split(separator: ";").compactMap { Int($0) }
}

private func mouseParameterValues(_ params: String) -> [Int] {
  let fields = params.split(separator: ";", omittingEmptySubsequences: false)
  var values: [Int] = []
  values.reserveCapacity(fields.count)
  for field in fields {
    guard let value = Int(field) else {
      return []
    }
    values.append(value)
  }
  return values
}
