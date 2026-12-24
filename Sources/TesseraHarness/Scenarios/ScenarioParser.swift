import Foundation
import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// Parses the scenario grammar in `Examples/Scenarios/README.md`.
///
/// The parser is header-binding and fail-fast: `app`, `size`, and `term` must precede the
/// first body statement, and the first line it cannot accept ends the parse with a
/// ``ScenarioParseError``. An unknown statement is an error, so a scenario written for a
/// newer harness fails loudly on an older one instead of running with a statement ignored.
/// Lines end at `\n`, and a `\r` before it is whitespace, so a CRLF checkout parses as an LF
/// one does.
package enum ScenarioParser {
  package static func parse(
    _ source: String,
    file: String,
    knownApps: [String]
  ) throws -> Scenario {
    var parse = Parse(file: file, knownApps: knownApps, lines: sourceLines(of: source))
    return try parse.run()
  }

  /// The lines of `source`, split at `\n` alone: Swift reads `"\r\n"` as one character, so
  /// splitting on characters would not see a CRLF line end.
  static func sourceLines(of source: String) -> [String] {
    source.unicodeScalars.split(
      separator: "\n", omittingEmptySubsequences: false
    ).map { String($0) }
  }

  static func parseDimensions(_ token: String, allowingZero: Bool = false) -> (Int, Int)?
  {
    let parts = token.split(separator: "x", omittingEmptySubsequences: false)
    let minimum = allowingZero ? 0 : 1
    guard parts.count == 2, let columns = Int(parts[0]), let rows = Int(parts[1]),
      columns >= minimum, rows >= minimum
    else {
      return nil
    }
    return (columns, rows)
  }

  /// The viewport a `size` header or a command's size argument spells, or `nil`.
  static func viewport(spelled token: String) -> Viewport? {
    switch token {
    case "desktop": .desktop
    case "mobile": .mobile
    case "mobileScreen": .mobileScreen
    default:
      parseDimensions(token).map { .custom(TerminalSize(columns: $0.0, rows: $0.1)) }
    }
  }

  /// Accepts `X,Y,WxH` (one token) or `X,Y WxH` (two tokens).
  static func parseFrame(_ tokens: [String]) -> FrameExpectation? {
    let parts = tokens.joined(separator: ",").split(
      separator: ",", omittingEmptySubsequences: false)
    guard parts.count == 3,
      let column = Int(parts[0]), let row = Int(parts[1]),
      let size = parseDimensions(String(parts[2]), allowingZero: true)
    else {
      return nil
    }
    return FrameExpectation(column: column, row: row, columns: size.0, rows: size.1)
  }

  static func isShotName(_ name: String) -> Bool {
    !name.isEmpty
      && name.allSatisfy {
        $0.isASCII && ($0.isLetter || $0.isNumber || "._-".contains($0))
      }
  }
}

/// One parse in progress: the header as it binds, then the body.
private struct Parse {
  let file: String
  let knownApps: [String]
  let rawLines: [String]

  private var app: String?
  private var appLine: SourceLine?
  private var viewport = Viewport.desktop
  private var sizeLine: SourceLine?
  private var sawTerm = false
  private var profile = TerminalProfile()
  private var body: [ScenarioLine] = []
  private var shotNames: [String: (name: String, line: Int)] = [:]

  init(file: String, knownApps: [String], lines: [String]) {
    self.file = file
    self.knownApps = knownApps
    rawLines = lines
  }

  private static func value(of word: Tokenizer.Word) -> DescriptionValue {
    if !word.isQuoted {
      if word.text == "true" {
        return .bool(true)
      }
      if word.text == "false" {
        return .bool(false)
      }
      if let integer = wholeNumber(word.text) {
        return .integer(integer)
      }
      if let number = decimal(word.text) {
        return .number(number)
      }
    }
    return .string(word.text)
  }

  /// A run of digits with an optional leading minus that fits an `Int`.
  private static func wholeNumber(_ text: String) -> Int? {
    digits(text.hasPrefix("-") ? text.dropFirst() : text[...]) ? Int(text) : nil
  }

  /// Digits, a point, and digits, with an optional leading minus.
  private static func decimal(_ text: String) -> Double? {
    let unsigned = text.hasPrefix("-") ? text.dropFirst() : text[...]
    let parts = unsigned.split(separator: ".", omittingEmptySubsequences: false)
    guard parts.count == 2, digits(parts[0]), digits(parts[1]) else {
      return nil
    }
    return Double(text)
  }

  private static func digits(_ text: Substring) -> Bool {
    !text.isEmpty && text.allSatisfy { $0.isASCII && $0.isNumber }
  }

  mutating func run() throws -> Scenario {
    var offset = 0
    while offset < rawLines.count {
      offset += try parseLine(at: offset)
    }
    guard let app, let appLine else {
      throw ScenarioParseError(
        file: file, line: 1,
        message:
          "a scenario names its app with an `app NAME` header; accepted: "
          + knownApps.joined(separator: ", ")
      )
    }
    return Scenario(
      app: app, appLine: appLine, viewport: viewport, sizeLine: sizeLine,
      terminal: profile, lines: body)
  }

  /// Parses the statement at `offset` and returns how many lines it used.
  private mutating func parseLine(at offset: Int) throws -> Int {
    let number = offset + 1
    let raw = rawLines[offset]
    let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    let file = file
    func fail(_ message: String) -> ScenarioParseError {
      ScenarioParseError(file: file, line: number, source: text, message: message)
    }

    let words: [Tokenizer.Word]
    do {
      words = try Tokenizer.words(in: raw)
    } catch let error as Tokenizer.Failure {
      throw fail(error.message)
    }
    guard let verb = words.first?.text else {
      return 1
    }
    let arguments = words.dropFirst().map(\.text)
    let source = SourceLine(number: number, text: text)

    switch verb {
    case "app", "size", "term":
      try parseHeader(verb, arguments, source: source, fail: fail)
    case "expect" where arguments.first == "screen":
      return try parseExpectScreen(arguments, at: offset, fail: fail)
    case "expect" where arguments.first == "state":
      let statement = try parseExpectState(raw, fail: fail)
      body.append(ScenarioLine(number: number, source: text, statement: statement))
    case "event":
      let statement = try parseEvent(Array(words.dropFirst()), fail: fail)
      body.append(ScenarioLine(number: number, source: text, statement: statement))
    default:
      let statement = try parseBody(verb, arguments, line: number, fail: fail)
      body.append(ScenarioLine(number: number, source: text, statement: statement))
    }
    return 1
  }

  // MARK: Header

  private mutating func parseHeader(
    _ verb: String,
    _ arguments: [String],
    source: SourceLine,
    fail: (String) -> ScenarioParseError
  ) throws {
    guard body.isEmpty else {
      throw fail(
        verb == "size"
          ? "`size` is a header statement; use `resize WxH` after the first body statement"
          : "`\(verb)` is a header statement and must precede the first body statement")
    }
    switch verb {
    case "app":
      guard app == nil else { throw fail("duplicate `app` header") }
      guard arguments.count == 1 else { throw fail("usage: app NAME") }
      guard knownApps.contains(arguments[0]) else {
        throw fail(
          "unknown app `\(arguments[0])`; accepted: \(knownApps.joined(separator: ", "))")
      }
      app = arguments[0]
      appLine = source

    case "size":
      guard sizeLine == nil else { throw fail("duplicate `size` header") }
      guard arguments.count == 1 else {
        throw fail("usage: size WxH | desktop | mobile | mobileScreen")
      }
      guard let spelled = ScenarioParser.viewport(spelled: arguments[0]) else {
        throw fail(
          "bad size `\(arguments[0])`; expected WxH, desktop, mobile, or mobileScreen")
      }
      sizeLine = source
      viewport = spelled

    default:
      guard !sawTerm else { throw fail("duplicate `term` header") }
      sawTerm = true
      profile = try parseTerm(arguments, fail: fail)
    }
  }

  private func parseTerm(
    _ options: [String], fail: (String) -> ScenarioParseError
  ) throws -> TerminalProfile {
    var profile = TerminalProfile()
    var seen: Set<String> = []
    for option in options {
      guard let equals = option.firstIndex(of: "=") else {
        throw fail(
          "term option `\(option)` is not key=value; accepted keys: colors, glyphs, motion, theme"
        )
      }
      let key = String(option[..<equals])
      let value = String(option[option.index(after: equals)...])
      guard seen.insert(key).inserted else {
        throw fail("duplicate `term` option `\(key)`")
      }
      switch (key, value) {
      case ("colors", _):
        guard let colors = TerminalColors(rawValue: value) else {
          throw fail(
            "bad colors `\(value)`; expected \(TerminalColors.spellings.joined(separator: ", "))"
          )
        }
        profile.colors = colors
      case ("theme", _):
        guard let theme = TerminalTheme(rawValue: value) else {
          throw fail(
            "bad theme `\(value)`; expected \(TerminalTheme.spellings.joined(separator: ", "))"
          )
        }
        profile.theme = theme
      case ("glyphs", _):
        guard let glyphs = TerminalGlyphs(rawValue: value) else {
          throw fail(
            "bad glyphs `\(value)`; expected \(TerminalGlyphs.spellings.joined(separator: ", "))"
          )
        }
        profile.glyphs = glyphs
      case ("motion", "off"):
        profile.environment["TESSERA_REDUCE_MOTION"] = "1"
      case ("motion", "on"):
        break
      case ("motion", _):
        throw fail("bad motion `\(value)`; expected on, off")
      case ("keyboard", _):
        throw fail(ScenarioGrammar.refusal("term keyboard="))
      default:
        throw fail(
          "unknown term option `\(key)`; accepted keys: colors, glyphs, motion, theme")
      }
    }
    if profile.theme == .probe && profile.colors != .truecolor {
      throw fail("`theme=probe` needs `colors=true`: a role is told apart by its colour")
    }
    return profile
  }

  /// `event SEL NAME [VALUE]`: the locator terms, which all hold a `=`, then the event's name,
  /// then at most one value.
  ///
  /// An unquoted value is a flag for `true` and `false`, a whole number for digits with an
  /// optional minus that fit an `Int`, a number for digits, a point, and digits with an
  /// optional minus, and a string for anything else (`0x10`, `1e3`, `+4`, a whole number too
  /// large for an `Int`); a quoted value is always a string, so `"3"` is text and `3` is a
  /// number.
  private func parseEvent(
    _ words: [Tokenizer.Word],
    fail: (String) -> ScenarioParseError
  ) throws -> Statement {
    let usage = "usage: event SEL NAME [VALUE] (e.g. event role=list select b)"
    let selectorWords = words.prefix { $0.text.contains("=") }
    let rest = words.dropFirst(selectorWords.count)
    guard !selectorWords.isEmpty else {
      throw fail("event needs a locator (\(Locator.accepted)); \(usage)")
    }
    guard let name = rest.first, !name.isQuoted, !name.text.isEmpty, rest.count <= 2
    else {
      throw fail(usage)
    }
    let locator: Locator
    do {
      locator = try Locator.parse(selectorWords.map(\.text))
    } catch let error as Locator.Failure {
      throw fail(error.message)
    }
    let value = rest.dropFirst().first.map(Self.value(of:))
    return .event(locator, name: name.text, value: value)
  }

  // MARK: Body

  private mutating func parseBody(
    _ verb: String,
    _ arguments: [String],
    line number: Int,
    fail: (String) -> ScenarioParseError
  ) throws -> Statement {
    switch verb {
    case "resize":
      guard arguments.count == 1,
        let (columns, rows) = ScenarioParser.parseDimensions(arguments[0])
      else {
        throw fail("usage: resize WxH (both at least 1)")
      }
      return .resize(columns: columns, rows: rows)

    case "key":
      guard arguments.count == 1 else {
        throw fail("usage: key NAME (e.g. key Shift+Tab)")
      }
      do {
        return .key(try KeyName.parse(arguments[0]))
      } catch let error as KeyName.Failure {
        throw fail(error.message)
      }

    case "focus":
      guard !arguments.isEmpty else {
        throw fail("usage: focus SEL (e.g. focus role=field label=Name)")
      }
      return .focus(try parseLocator(arguments, fail: fail))

    case "click", "double-click", "wheel", "drag", "move":
      return try parsePointer(verb, arguments, fail: fail)

    case "type":
      guard arguments.count == 1 else { throw fail("usage: type \"text\"") }
      return .type(arguments[0])

    case "paste":
      guard arguments.count == 1 else { throw fail("usage: paste \"text\"") }
      return .paste(arguments[0])

    case "bytes":
      guard arguments.count == 1 else { throw fail(#"usage: bytes "\x1b[A""#) }
      return .bytes(Array(arguments[0].utf8))

    case "shot":
      guard arguments.count <= 1 else {
        throw fail(ScenarioGrammar.refusal("shot NAME SEL"))
      }
      guard arguments.count == 1, ScenarioParser.isShotName(arguments[0]) else {
        throw fail("usage: shot NAME (letters, digits, `.`, `_`, `-`)")
      }
      let name = arguments[0]
      if let first = shotNames[name.lowercased()] {
        throw fail(
          first.name == name
            ? "duplicate shot name `\(name)` (first used on line \(first.line))"
            : "shot name `\(name)` collides with `\(first.name)` on line \(first.line): "
              + "goldens are files, and the file systems CI runs on fold case")
      }
      shotNames[name.lowercased()] = (name, number)
      return .shot(name: name)

    case "tree":
      guard arguments.isEmpty else {
        throw fail(ScenarioGrammar.refusal("tree SEL"))
      }
      return .tree

    case "dump":
      guard arguments.isEmpty else {
        throw fail("usage: dump (the whole projection; it takes no argument)")
      }
      return .dump
    case "wait":
      guard arguments.count == 1 else {
        throw fail("usage: wait DURATION (e.g. wait 80ms or wait 2s)")
      }
      return .wait(try parseDuration(arguments[0], fail: fail))
    case "settle":
      guard arguments.isEmpty else {
        throw fail(
          "usage: settle (it takes no argument; `wait DURATION` waits a set time)")
      }
      return .settle
    case "check":
      return .check(rules: try parseCheckRules(arguments, fail: fail))

    case "expect":
      return try parseExpect(arguments, fail: fail)

    default:
      if ScenarioGrammar.notYetExpressible.contains(where: { $0.form == verb }) {
        throw fail(ScenarioGrammar.refusal(verb))
      }
      throw fail(
        "unknown statement `\(verb)`; accepted: \(ScenarioGrammar.acceptedStatements)")
    }
  }

  private func parseExpect(
    _ arguments: [String],
    fail: (String) -> ScenarioParseError
  ) throws -> Statement {
    guard let kind = arguments.first else {
      throw fail(
        "usage: expect text … | expect screen <<EOF | expect node SEL frame X,Y,WxH | "
          + "expect node SEL visible|clipped | "
          + "expect focused SEL|none | expect cost NAME<=N|NAME>=N… | expect cell ROW,COL SPEC… | "
          + "expect wireframe PATH REF [at SEL] | expect hit X,Y SEL | "
          + "expect state SEL KEY VALUE | expect mouse-tracking none|buttons|motion | "
          + "expect clipboard \"…\" | expect ticks none|every DURATION|at DURATION")
    }
    let rest = Array(arguments.dropFirst())
    switch kind {
    case "text":
      switch rest.count {
      case 1:
        return .expectText(row: nil, text: rest[0])
      case 2:
        guard let row = Int(rest[0]), row >= 0 else {
          throw fail("expect text ROW must be a non-negative integer, got `\(rest[0])`")
        }
        return .expectText(row: row, text: rest[1])
      default:
        throw fail("usage: expect text [ROW] \"…\"")
      }

    case "node":
      return try parseExpectNode(rest, fail: fail)

    case "focused":
      guard !rest.isEmpty else {
        throw fail("usage: expect focused SEL | expect focused none")
      }
      if rest == ["none"] {
        return .expectFocused(nil)
      }
      return .expectFocused(try parseLocator(rest, fail: fail))

    case "cost":
      return .expectCost(try parseCostBounds(rest, fail: fail))

    case "cell":
      return try parseExpectCell(rest, fail: fail)

    case "wireframe":
      return try parseExpectWireframe(rest, fail: fail)

    case "hit":
      return try parseExpectHit(rest, fail: fail)

    case "mouse-tracking":
      guard rest.count == 1,
        let tracking = PointerName.tracking[rest[0]]
      else {
        throw fail("usage: expect mouse-tracking none|buttons|motion")
      }
      return .expectMouseTracking(tracking)

    case "ticks":
      return try parseExpectTicks(rest, fail: fail)
    case "clipboard":
      guard rest.count == 1 else {
        throw fail("usage: expect clipboard \"…\"")
      }
      return .expectClipboard(rest[0])

    default:
      if ScenarioGrammar.notYetExpressible.contains(where: { $0.form == "expect \(kind)" }
      ) {
        throw fail(ScenarioGrammar.refusal("expect \(kind)"))
      }
      throw fail(
        "unknown expectation `\(kind)`; accepted: text, screen, node, focused, cost, cell, "
          + "wireframe, hit, state, mouse-tracking, clipboard, ticks")
    }
  }

  private func parseExpectTicks(
    _ arguments: [String], fail: (String) -> ScenarioParseError
  ) throws -> Statement {
    if arguments == ["none"] {
      return .expectTicks(.none)
    }
    guard arguments.count == 2, arguments[0] == "every" || arguments[0] == "at" else {
      throw fail(
        "usage: expect ticks none | expect ticks every DURATION | expect ticks at DURATION "
          + "(e.g. expect ticks every 80ms)")
    }
    let duration = try parseDuration(arguments[1], fail: fail)
    return .expectTicks(arguments[0] == "every" ? .every(duration) : .at(duration))
  }

  /// The `DURATION` of a statement that reads or moves the views' clock.
  private func parseDuration(
    _ word: String, fail: (String) -> ScenarioParseError
  ) throws -> Duration {
    if PointerName.isTooLong(word) {
      throw fail("a duration is at most 86400s (a day), got `\(word)`")
    }
    guard let duration = PointerName.duration(word) else {
      throw fail(
        "bad duration `\(word)`; expected a whole number of milliseconds or seconds, "
          + "such as 80ms or 2s")
    }
    guard duration > .zero else {
      throw fail("a duration is at least 1ms, got `\(word)`")
    }
    return duration
  }

  /// The click, double click, wheel turn, drag, or move `arguments` spell:
  /// `click [MODIFIERS+][BUTTON] TARGET`, `double-click [MODIFIERS+][BUTTON] TARGET`,
  /// `wheel [MODIFIERS+]DIRECTION [N] TARGET`,
  /// `drag [MODIFIERS+][BUTTON] TARGET to TARGET`, or `move [MODIFIERS] TARGET`, each with
  /// an optional trailing `at TIME`.
  private func parsePointer(
    _ verb: String,
    _ arguments: [String],
    fail: (String) -> ScenarioParseError
  ) throws -> Statement {
    let usage =
      switch verb {
      case "wheel": "usage: wheel [MODIFIERS+]up|down|left|right [N] TARGET [at TIME]"
      case "drag": "usage: drag [MODIFIERS+][BUTTON] TARGET to TARGET [at TIME]"
      case "move": "usage: move [MODIFIERS] TARGET [at TIME]"
      default: "usage: \(verb) [MODIFIERS+][BUTTON] TARGET [at TIME]"
      }
    let guide =
      usage + "; TARGET is X,Y (column, row) or a selector; "
      + (verb == "wheel" || verb == "move"
        ? "" : "BUTTON is \(PointerName.buttonWords); ")
      + "MODIFIERS are Ctrl, Alt, Meta, Shift, or Super joined with +; "
      + "TIME is 250ms or 2s, at most a day"

    var words = arguments
    var time: Duration?
    if let index = words.lastIndex(of: "at") {
      guard index == words.count - 2 else {
        throw fail(guide)
      }
      if PointerName.isTooLong(words[index + 1]) {
        throw fail("a time is at most 86400s (a day), got `\(words[index + 1])`")
      }
      guard let parsed = PointerName.duration(words[index + 1]) else {
        throw fail(guide)
      }
      time = parsed
      words.removeLast(2)
    }

    var button = MouseButton.left
    var modifiers: Modifiers = []
    if verb != "wheel", let first = words.first,
      let lead = PointerName.lead(first, names: PointerName.buttons)
    {
      if verb == "move", lead.name != nil {
        throw fail(guide)
      }
      button = lead.name ?? .left
      modifiers = lead.modifiers
      words.removeFirst()
    }

    switch verb {
    case "click":
      return .click(
        button: button, modifiers: modifiers,
        target: try parseTarget(words, guide: guide, fail: fail),
        time: time)
    case "double-click":
      return .clickTwice(
        button: button, modifiers: modifiers,
        target: try parseTarget(words, guide: guide, fail: fail),
        time: time)
    case "move":
      return .move(
        modifiers: modifiers, target: try parseTarget(words, guide: guide, fail: fail),
        time: time)
    case "drag":
      guard let split = words.firstIndex(of: "to"), words.lastIndex(of: "to") == split
      else {
        throw fail(guide)
      }
      return .drag(
        button: button, modifiers: modifiers,
        from: try parseTarget(Array(words[..<split]), guide: guide, fail: fail),
        to: try parseTarget(Array(words[(split + 1)...]), guide: guide, fail: fail),
        time: time)
    default:
      guard let first = words.first,
        let lead = PointerName.lead(first, names: PointerName.directions),
        let direction = lead.name
      else {
        throw fail(guide)
      }
      modifiers = lead.modifiers
      words.removeFirst()
      var count = 1
      if let first = words.first, !first.isEmpty,
        first.allSatisfy({ $0.isASCII && $0.isNumber })
      {
        guard let turns = Int(first), turns >= 1 else {
          throw fail("a wheel count is a whole number of at least 1, got `\(first)`")
        }
        count = turns
        words.removeFirst()
      }
      return .wheel(
        direction, modifiers: modifiers, count: count,
        target: try parseTarget(words, guide: guide, fail: fail),
        time: time)
    }
  }

  /// A pointer target: the cell `X,Y`, or the locator `words` spell.
  private func parseTarget(
    _ words: [String], guide: String, fail: (String) -> ScenarioParseError
  ) throws -> PointerTarget {
    guard !words.isEmpty else {
      throw fail(guide)
    }
    if words.count == 1, let cell = PointerName.cell(words[0]) {
      return .cell(column: cell.column, row: cell.row)
    }
    return .node(try parseLocator(words, fail: fail))
  }

  /// `expect hit X,Y SEL`.
  private func parseExpectHit(
    _ words: [String], fail: (String) -> ScenarioParseError
  ) throws -> Statement {
    guard words.count >= 2, let cell = PointerName.cell(words[0]) else {
      throw fail("usage: expect hit X,Y SEL (the cell is column, then row)")
    }
    return .expectHit(
      column: cell.column, row: cell.row,
      try parseLocator(Array(words.dropFirst()), fail: fail))
  }

  /// The locator `words` spell.
  private func parseLocator(
    _ words: [String],
    fail: (String) -> ScenarioParseError
  ) throws -> Locator {
    do {
      return try Locator.parse(words)
    } catch let error as Locator.Failure {
      throw fail(error.message)
    }
  }

  /// `expect state SEL KEY VALUE`: the selector is the leading `key=value` words, `KEY` the
  /// next word, and `VALUE` the rest of the line exactly as written, so `[a, b]`, `"a string"`
  /// and a value with spaces are written as `tree` and `dump` print them. A comment ends
  /// the value where it starts, as in every statement: a `#` that begins a word. A `#`
  /// inside a word, quotes, or a `[…]` is part of the value.
  private func parseExpectState(
    _ raw: String,
    fail: (String) -> ScenarioParseError
  ) throws -> Statement {
    let usage =
      "usage: expect state SEL KEY VALUE (VALUE is the rest of the line as `tree` prints "
      + "it: 2, true, [a, b], \"a string\")"
    let words: [(word: Tokenizer.Word, end: Int)]
    do {
      words = try Tokenizer.wordsWithEnds(in: raw, groupsBrackets: true)
    } catch let error as Tokenizer.Failure {
      throw fail(error.message)
    }
    let selector = words.dropFirst(2).prefix { $0.word.text.contains("=") }
    guard !selector.isEmpty else {
      throw fail("expect state needs a locator (\(Locator.accepted)); \(usage)")
    }
    guard words.count > 2 + selector.count else {
      throw fail("expect state needs the name of the state and its value; \(usage)")
    }
    let key = words[2 + selector.count]
    let last = words[words.count - 1].end
    let value = raw.dropFirst(key.end).prefix(last - key.end)
      .trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty else {
      throw fail("expect state needs a value after `\(key.word.text)`; \(usage)")
    }
    return .expectState(
      try parseLocator(selector.map(\.word.text), fail: fail), key: key.word.text,
      value: value)
  }

  private func parseExpectNode(
    _ rest: [String],
    fail: (String) -> ScenarioParseError
  ) throws -> Statement {
    guard let frameIndex = rest.firstIndex(of: "frame") else {
      if let last = rest.last, let shown = NodeShown(rawValue: last) {
        guard rest.count > 1 else {
          throw fail("expect node needs a locator (\(Locator.accepted))")
        }
        return .expectNodeShown(
          try parseLocator(Array(rest.dropLast()), fail: fail), shown)
      }
      if rest.contains("count") {
        throw fail(ScenarioGrammar.refusal("expect node SEL count N"))
      }
      throw fail("expect node needs `frame X,Y,WxH`, `visible`, or `clipped`")
    }
    let selectorTokens = Array(rest[..<frameIndex])
    let frameTokens = Array(rest[(frameIndex + 1)...])
    guard !selectorTokens.isEmpty else {
      throw fail("expect node needs a locator (\(Locator.accepted))")
    }
    let locator: Locator
    do {
      locator = try Locator.parse(selectorTokens)
    } catch let error as Locator.Failure {
      throw fail(error.message)
    }
    guard let frame = ScenarioParser.parseFrame(frameTokens) else {
      throw fail("bad frame; expected `X,Y,WxH` or `X,Y WxH`")
    }
    return .expectNode(locator, frame)
  }

  /// `expect cell ROW,COL SPEC…`: each SPEC is `fg=ROLE`, `bg=ROLE`, or an attribute.
  private func parseExpectCell(
    _ rest: [String],
    fail: (String) -> ScenarioParseError
  ) throws -> Statement {
    let usage =
      "usage: expect cell ROW,COL SPEC… (SPEC: fg=ROLE, bg=ROLE, "
      + "\(CellStyleSpec.attributes.joined(separator: ", ")), default)"
    guard let position = rest.first, rest.count >= 2 else {
      throw fail(usage)
    }
    let coordinates = position.split(separator: ",", omittingEmptySubsequences: false)
    guard coordinates.count == 2, let row = Int(coordinates[0]),
      let column = Int(coordinates[1]),
      row >= 0, column >= 0
    else {
      throw fail("bad cell position `\(position)`; expected ROW,COL (0-based)")
    }
    let specs = Array(rest.dropFirst())
    for spec in specs {
      if let message = CellStyleSpec.problem(with: spec, theme: profile.theme) {
        throw fail(message)
      }
    }
    return .expectCell(row: row, column: column, style: specs)
  }

  /// `expect wireframe PATH REF [at SEL]`.
  private func parseExpectWireframe(
    _ rest: [String],
    fail: (String) -> ScenarioParseError
  ) throws -> Statement {
    let usage =
      "usage: expect wireframe PATH REF [at SEL] (REF: a fence id or its 0-based position)"
    guard rest.count >= 2 else { throw fail(usage) }
    guard rest.count == 2 || (rest.count > 3 && rest[2] == "at") else {
      throw fail(usage)
    }
    guard rest.count == 2 else {
      do {
        let locator = try Locator.parse(Array(rest[3...]))
        return .expectWireframe(path: rest[0], ref: rest[1], locator: locator)
      } catch let error as Locator.Failure {
        throw fail(error.message)
      }
    }
    return .expectWireframe(path: rest[0], ref: rest[1], locator: nil)
  }

  /// `bodies<=5 bytes>=1`: one word for each bound, each a counter, `<=` or `>=`, and a whole
  /// number.
  private func parseCostBounds(
    _ words: [String],
    fail: (String) -> ScenarioParseError
  ) throws -> [CostBound] {
    let counters = StepCost.names.joined(separator: ", ")
    guard !words.isEmpty else {
      throw fail("usage: expect cost NAME<=N|NAME>=N… (counters: \(counters))")
    }
    var bounds: [CostBound] = []
    for word in words {
      let side: CostBound.Side = word.contains(">=") ? .minimum : .maximum
      guard let operatorRange = word.range(of: side.rawValue) else {
        throw fail(
          "cost bound `\(word)` is not NAME<=N or NAME>=N, written without spaces; no count "
            + "is compared exactly, because the counts are the library's work and change "
            + "with it (counters: \(counters))")
      }
      let counter = String(word[..<operatorRange.lowerBound])
      let value = String(word[operatorRange.upperBound...])
      guard StepCost.names.contains(counter) else {
        throw fail("unknown cost counter `\(counter)`; accepted: \(counters)")
      }
      guard let limit = Int(value), limit >= 0 else {
        throw fail(
          "cost bound `\(word)` needs a non-negative whole number after `\(side.rawValue)`"
        )
      }
      guard !bounds.contains(where: { $0.counter == counter && $0.side == side }) else {
        throw fail("cost counter `\(counter)` is bounded twice from one side")
      }
      bounds.append(CostBound(counter: counter, limit: limit, side: side))
    }
    return bounds
  }

  /// The rules a `check` statement names, or none for every rule.
  private func parseCheckRules(
    _ words: [String],
    fail: (String) -> ScenarioParseError
  ) throws -> [CheckRule] {
    var rules: [CheckRule] = []
    for word in words {
      guard let rule = CheckRule(rawValue: word) else {
        throw fail("unknown check rule `\(word)`; accepted: \(CheckRule.accepted)")
      }
      guard !rules.contains(rule) else {
        throw fail("check rule `\(word)` is named twice")
      }
      rules.append(rule)
    }
    return rules
  }

  /// `expect screen <<WORD`, the rows up to a line that is exactly `WORD`, and no more.
  private mutating func parseExpectScreen(
    _ arguments: [String],
    at offset: Int,
    fail: (String) -> ScenarioParseError
  ) throws -> Int {
    guard arguments.count == 2, arguments[1].hasPrefix("<<"), arguments[1].count > 2
    else {
      throw fail(
        "usage: expect screen <<EOF, then the rows, then a line holding only EOF")
    }
    let delimiter = String(arguments[1].dropFirst(2))
    guard
      delimiter.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") })
    else {
      throw fail(
        "the delimiter after `<<` is letters, digits, and `_`, got `\(delimiter)`")
    }
    var rows: [String] = []
    var cursor = offset + 1
    while cursor < rawLines.count {
      var row = rawLines[cursor]
      if row.hasSuffix("\r") {
        row.removeLast()
      }
      let closer = String(row.reversed().drop { $0 == " " || $0 == "\t" }.reversed())
      if closer == delimiter {
        let text = rawLines[offset].trimmingCharacters(in: .whitespacesAndNewlines)
        body.append(
          ScenarioLine(
            number: offset + 1, source: text, statement: .expectScreen(rows: rows)))
        return cursor - offset + 1
      }
      rows.append(row)
      cursor += 1
    }
    throw fail("`expect screen` is missing its closing `\(delimiter)` line")
  }
}
