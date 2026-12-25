import ReplayBench
import TernWire
import Tessera

/// A program's side of a TSP conversation as its terminal holds it: the surfaces its
/// messages build, and what the terminal answers.
///
/// The session does no input or output. ``read(_:)`` takes what the program wrote and gives
/// the bytes to write back, in the order the program asked; the other methods give the bytes
/// of what the user did. A program learns that its terminal draws surfaces by writing a
/// `hello` query, and takes an answer to the device attributes request behind it as a no.
struct ProgramSession: ~Copyable {
  /// The features the host has, besides drawing kinds: a closed surface can be adopted, and
  /// the dock stays at the bottom.
  private static let features: [TerminalFeature] = [.adopt, .dock]
  /// How many lines of plain output the log keeps.
  private static let logLimit = 1_000
  /// How many bytes of a line the log keeps, the last ones.
  private static let lineLimit = 4_096

  /// The surfaces the program has open and those it left behind.
  private(set) var table = SurfaceTable()
  /// How often what the session shows has changed.
  private(set) var revision = 0

  private let kindNames: [String]
  private var columns: Int
  private var excess = MessageExcess()
  private var decoder = ProgramStreamDecoder()
  private var scanner = OutputScanner()
  /// The chunks read when a chunk last came, and when that was.
  private var lastChunk: (count: Int, time: Duration)?
  private var logLines: [String] = []
  private var logLine: [UInt8] = []
  private var logLineRestarts = false

  /// The end of the line being written, from the start of a character.
  private var lineText: String {
    let end = logLine.suffix(Self.lineLimit)
    let isCut = end.count < logLine.count
    // swiftlint:disable:next optional_data_string_conversion
    return String(
      decoding: isCut ? end.drop { $0 & 0xC0 == 0x80 } : end, as: UTF8.self)
  }

  /// The surface to show: the last open one that takes the screen, else the last open one,
  /// else the last one the program left behind.
  var shown: Surface? {
    let open = table.surfaces.filter(\.isOpen)
    return open.last { $0.mode == .screen } ?? open.last ?? table.surfaces.last
  }

  /// Whether the program draws its screen itself, in cells, which the host does not show.
  var drawsCells: Bool {
    scanner.isAlternateScreen && !table.surfaces.contains(where: \.isOpen)
  }

  private var reply: HelloReply {
    HelloReply(
      version: TSPProtocol.version, terminal: "tessera",
      kinds: kindNames.map(Kind.init(rawValue:)), features: Self.features,
      bodyLimit: TSPProtocol.defaultBodyLimit, credits: TSPProtocol.defaultCredits,
      columns: columns)
  }

  /// A session in a pane `columns` wide, of a host that draws `kindNames`.
  init(columns: Int, kindNames: some Collection<String>) {
    self.columns = columns
    self.kindNames = kindNames.sorted()
  }

  /// The last `count` lines of the plain text the program wrote. A carriage return starts its
  /// line over.
  func log(last count: Int) -> [String] {
    guard count > 0 else {
      return []
    }
    if logLine.isEmpty {
      return Array(logLines.suffix(count))
    }
    return logLines.suffix(count - 1) + [lineText]
  }

  // MARK: What the program writes

  /// Reads the next piece of the program's output and gives what to write back.
  mutating func read(_ bytes: [UInt8]) -> [UInt8] {
    var answer: [UInt8] = []
    for item in decoder.feed(excess.removed(from: bytes)) {
      switch item {
      case .bytes(let bytes):
        for found in scanner.scan(bytes) { answer += self.answer(to: found) }
      case .failure(let failure):
        answer += reject(ErrorEvent(message: failure.description))
      case .message(let message):
        answer += self.answer(to: message)
      }
    }
    return answer
  }

  /// Drops a message in chunks that no chunk has come for in time, as the protocol asks;
  /// `now` is the time of a clock that only goes forward.
  mutating func expireChunks(at now: Duration) -> [UInt8] {
    guard decoder.isJoiningChunks else {
      lastChunk = nil
      return []
    }
    guard let last = lastChunk, last.count == decoder.chunksRead else {
      lastChunk = (decoder.chunksRead, now)
      return []
    }
    guard now - last.time >= TSPProtocol.chunkTimeout else {
      return []
    }
    lastChunk = nil
    return decoder.timeOut().map { reject(ErrorEvent(message: $0.description)) } ?? []
  }

  private mutating func answer(to message: ProgramMessage) -> [UInt8] {
    switch message {
    case .query(.hello(let hello)):
      // A program that speaks no version the host does is left to ask for something else.
      return hello.versions.contains(TSPProtocol.version)
        ? encoded(.reply(.hello(reply))) : []
    case .query(.blobs):
      return encoded(.reply(.blobs(BlobsReply(have: []))))
    case .open(let open):
      table.open(open)
      revision += 1
      return encoded(.event(.resize(ResizeEvent(surface: open.id, columns: columns))))
    case .close(let close):
      let isScreen = table.surfaces.contains { $0.id == close.id && $0.mode == .screen }
      if table.close(close.id, keeping: close.keep != false && !isScreen) {
        revision += 1
      }
      return []
    case .frame(let frame):
      return apply(frame)
    case .blob, .other, .query, .stylesheet:
      return []
    }
  }

  private mutating func apply(_ frame: TernWire.Frame) -> [UInt8] {
    guard table.surfaces.contains(where: { $0.id == frame.surface && $0.isOpen }),
      let faults = try? table.apply(frame)
    else {
      // A program reopens its surface on this message, so its wording is the protocol's.
      return reject(
        ErrorEvent(
          surface: frame.surface, sequence: frame.sequence,
          message: "unknown surface \(frame.surface)"))
    }
    revision += 1
    var answer: [UInt8] = []
    for (index, fault) in faults {
      answer += reject(
        ErrorEvent(
          surface: frame.surface, sequence: frame.sequence, operation: index,
          message: fault.description))
    }
    return answer
      + encoded(.event(.ack(AckEvent(surface: frame.surface, sequence: frame.sequence))))
  }

  private mutating func answer(to found: OutputScanner.Found) -> [UInt8] {
    switch found {
    case .deviceAttributesRequest:
      return Array("\u{1B}[?62;c".utf8)
    case .keyboardFlagsRequest(let flags):
      return Array("\u{1B}[?\(flags.rawValue)u".utf8)
    case .reset:
      dropSurfaces { _ in true }
      logLines = []
      logLine = []
    case .screen(let isAlternate):
      if !isAlternate { dropSurfaces { $0.mode == .screen } }
    case .text(let bytes):
      guard !scanner.isAlternateScreen else {
        return []
      }
      write(bytes)
    }
    revision += 1
    return []
  }

  private mutating func dropSurfaces(where isDropped: (Surface) -> Bool) {
    for surface in table.surfaces where isDropped(surface) {
      _ = table.close(surface.id, keeping: false)
    }
  }

  private mutating func write(_ bytes: [UInt8]) {
    for byte in bytes {
      switch byte {
      case 0x0A:
        logLines.append(lineText)
        logLine = []
        logLineRestarts = false
      case 0x0D:
        logLineRestarts = true
      default:
        if logLineRestarts {
          logLine = []
          logLineRestarts = false
        }
        // One byte more than the line keeps stays, which says that the line is cut.
        if logLine.count > 2 * Self.lineLimit { logLine.removeFirst(Self.lineLimit) }
        // A tab is one space: the log has no columns to line up.
        logLine.append(byte == 0x09 ? 0x20 : byte)
      }
    }
    if logLines.count > Self.logLimit {
      logLines.removeFirst(logLines.count - Self.logLimit)
    }
  }

  private func reject(_ error: ErrorEvent) -> [UInt8] {
    encoded(.event(.error(error)))
  }

  private func encoded(_ message: TerminalMessage) -> [UInt8] {
    message.encoded()
  }

  // MARK: What the user does

  /// Takes the pane's new width, giving the events that tell each open surface.
  mutating func resize(columns: Int) -> [UInt8] {
    guard columns != self.columns else {
      return []
    }
    self.columns = columns
    return table.surfaces.filter(\.isOpen).flatMap {
      encoded(.event(.resize(ResizeEvent(surface: $0.id, columns: columns))))
    }
  }

  /// The bytes of a key.
  func press(_ key: Key) -> [UInt8] {
    InputEncoder.bytes(for: key, flags: scanner.keyboardFlags)
  }

  /// The bytes of a paste.
  func paste(_ text: String) -> [UInt8] {
    InputEncoder.paste(text, bracketed: scanner.isBracketedPaste)
  }

  /// A click on the node `id` of the shown surface: the event of the nearest node around it
  /// that answers clicks, and nothing when there is none or the surface is closed.
  mutating func click(_ id: String, modifiers: Modifiers = []) -> [UInt8] {
    guard let surface = shown, surface.isOpen,
      let answer = ClickAnswer(to: id, in: surface.document)
    else {
      return []
    }
    switch answer {
    case .action(let id, let act):
      let names: [(Modifiers, String)] = [
        (.shift, "shift"), (.alt, "alt"), (.control, "ctrl"), (.super, "cmd"),
      ]
      return encoded(
        .event(
          .action(
            ActionEvent(
              surface: surface.id, id: id, act: act,
              modifiers: names.filter { modifiers.contains($0.0) }.map(\.1)))))
    case .toggle(let id, let collapsed):
      // The terminal turns the disclosure itself, and tells the program that it did.
      _ = try? table.apply(
        TernWire.Frame(
          surface: surface.id, sequence: 0,
          operations: [.set(id: id, props: ["collapsed": .bool(collapsed)])]))
      revision += 1
      return encoded(
        .event(.toggle(ToggleEvent(surface: surface.id, id: id, collapsed: collapsed))))
    }
  }
}
