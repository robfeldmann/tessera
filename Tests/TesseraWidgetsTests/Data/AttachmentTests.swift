@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalRendering
import TesseraTerminalSnapshotSupport
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// The view, not the test library's file attachment.
private typealias Attachment = TesseraWidgets.Attachment

/// The acts attachments sent the program, in order.
@MainActor
private final class Actions {
  var names: [String] = []
}

/// The picture of the page's tiles, one row of cells to each row of this art: `█` is two
/// pixels, `▀` the upper and `▄` the lower one.
private let tileArt = [
  "  █▄        ▄   ",
  "  ██ ▄█▄ ▄▄ ██▄ ",
  "▄███▄██████▄▀██▀",
  "▀█████▀█▀█▀▄▄ ▄ ",
]

/// ``tileArt`` as a picture of 16 by 8 pixels in the colour a styled grid names `accent`.
private func tilePicture() -> [String: Picture] {
  let colour = ProbePalette.color(of: .accent)
  var rgba: [UInt8] = []
  for line in tileArt {
    for half in 0..<2 {
      for cell in line {
        let isOpaque = cell == "█" || cell == (half == 0 ? "▀" : "▄")
        rgba += isOpaque ? [colour.red, colour.green, colour.blue, 0xFF] : [0, 0, 0, 0]
      }
    }
  }
  return Picture(width: 16, height: 8, rgba: rgba).map { ["harbour": $0] } ?? [:]
}

/// The screen `root` draws at `columns` by `rows` once the host has had `input`.
@MainActor
private func screen<Root: View>(
  columns: Int = 40, rows: Int = 8, profile: TerminalProfile = listProbe,
  input: [InputEvent] = [], _ root: @escaping @MainActor () -> Root
) async throws -> ScreenGrid {
  try await listScreen(
    of: { ListViewApp(root) }, columns: columns, rows: rows, profile: profile,
    keys: input)
}

/// The rows `screen` shows, without the blanks that end them or the empty rows at the end.
private func lines(of screen: ScreenGrid) -> [String] {
  var lines = screen.rows.map { row in
    var line = String(row.filter { !$0.isContinuation }.map(\.cell.character))
    while line.last == " " {
      line.removeLast()
    }
    return line
  }
  while lines.last?.isEmpty == true {
    lines.removeLast()
  }
  return lines
}

private func mouse(_ kind: MouseEventKind, _ column: Int, _ row: Int) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}

private func press(_ column: Int, _ row: Int) -> InputEvent {
  mouse(.press(.left), column, row)
}

private func release(_ column: Int, _ row: Int) -> InputEvent {
  mouse(.release(.left), column, row)
}

/// A terminal that draws pictures, and the bytes it is sent for a view.
@MainActor
private func kitty<Content: View>(
  _ content: Content
) -> (bytes: String, placed: [PlacedImage], columns: [Int], rows: [Int]) {
  let size = TerminalSize(columns: 40, rows: 8)
  let terminal = VirtualTerminal.ghosttyOrUnavailable(cols: 40, rows: 8)
  var renderer = Renderer()
  var environment = EnvironmentValues()
  environment.drawsPictures = true
  let graph = ViewGraph(root: { content }, size: size, environment: environment)
  var next = Buffer(size: size)
  var cursor: TerminalPosition?
  withUnsafeMutablePointer(to: &next) { next in
    withUnsafeMutablePointer(to: &cursor) { cursor in
      graph.render(into: Frame(buffer: next, cursorPosition: cursor))
    }
  }
  var bytes: [UInt8] = []
  renderer.encodeFrame(
    previous: Buffer(size: size), current: next, wrapInSynchronizedOutput: false,
    colorCapability: .truecolor, into: &bytes)
  terminal.feed(bytes)
  let placements = terminal.kittyPlacements()
  return (
    String(bytes: bytes, encoding: .utf8) ?? "not UTF-8", next.placedImages,
    placements.map(\.columns), placements.map(\.rows)
  )
}

/// The column of `word` in `row`, a row of narrow characters.
private func columnOf(_ word: String, in row: String) -> Int? {
  row.range(of: word).map { row.distance(from: row.startIndex, to: $0.lowerBound) }
}

/// A failed file with a button, Retry and a ×, each telling `acts` when it runs.
@MainActor
private func handled(_ acts: Actions) -> Attachment {
  Attachment("a.py")
    .state(.failed("No"))
    .actions { Button("Open") { acts.names.append("open") }.keyboardShortcut("o") }
    .onRetry { acts.names.append("retry") }
    .onRemove { acts.names.append("remove") }
}

/// A failed file with an action of its own and a ×: ` PY    a.py  ✘ No  ▐↗▌  ▐Retry▌  ×`.
@MainActor
private func failedFile(_ acts: Actions) -> Attachment {
  Attachment("a.py")
    .state(.failed("No"))
    .removable()
    .actions([IconAct("open", icon: .open)])
    .onAction { acts.names.append($0.name) }
}

@MainActor
struct AttachmentTests {
  @Test(arguments: [
    (nil, "draw.py", nil, "PY"), (".tsx", "draw.py", nil, "TSX"),
    (nil, "harbour.parquet", nil, "PARQ"), (nil, "notes", "text/markdown", "MD"),
    (nil, ".env", "image/svg+xml", "SVG"), (nil, "a.d/notes", "audio/x-wav", "WAV"),
    (nil, "notes", nil, nil),
  ])
  func `the type comes from the extension, then the name, then the media type`(
    ext: String?, name: String, mime: String?, type: String?
  ) {
    #expect(AttachmentFigures.type(ext: ext, name: name, mime: mime) == type)
  }

  @Test(arguments: [
    (0, "0 B"), (999, "999 B"), (1_000, "1 kB"), (1_250, "1.2 kB"), (9_999, "9.9 kB"),
    (212_000, "212 kB"), (999_999, "999 kB"), (2_400_000, "2.4 MB"),
  ])
  func `a size is written in the unit that keeps it under a thousand`(
    bytes: Int, written: String
  ) {
    #expect(Wording().attachment.size(bytes) == written)
  }

  @Test
  func `a button runs its act when the pointer is let go on it`() async throws {
    let acts = Actions()
    let attachment: @MainActor () -> Attachment = {
      Attachment("a.py")
        .state(.failed("No"))
        .removable()
        .actions([IconAct("open", icon: .open)])
        .onAction { acts.names.append($0.name) }
    }
    // ` PY    a.py  ✘ No  ▐↗▌  ▐Retry▌  ×`
    let row = try lines(of: await screen(rows: 1, attachment))
    #expect(row == [" PY    a.py  ✘ No  ▐↗▌  ▐Retry▌  ×"])

    _ = try await screen(
      rows: 1,
      input: [
        press(20, 0), release(20, 0), press(26, 0), release(26, 0), press(33, 0),
        release(33, 0),
      ], attachment)

    #expect(acts.names == ["open", "retry", "remove"])
  }

  @Test
  func `a line break in the words of a file leaves its button beside them`() async throws
  {
    let shown = try await screen(columns: 40, rows: 8) {
      ScrollView(.horizontal) {
        Attachment("a.py").state(.failed("Line one\nLine two")).removable()
      }
    }
    let text = lines(of: shown).joined(separator: "\n")

    #expect(text.contains("×"), "\(text)")
  }

  @Test
  func `two files with line breaks sit in a row with their buttons`() async throws {
    let shown = try await screen(columns: 80, rows: 8) {
      HStack(spacing: .sm) {
        Attachment("a.py").state(.failed("Line one\nLine two")).removable()
        Attachment("b.py").detail("Line one\nLine two").removable()
      }
    }
    let text = lines(of: shown).joined(separator: "\n")

    #expect(text.filter { $0 == "×" }.count == 2, "\(text)")
    #expect(text.contains("Line two"), "\(text)")
  }

  @Test
  func `an upload short of done leaves its bar short of full`() async throws {
    let shown = try await screen(columns: 60, rows: 1) {
      Attachment("a.py").state(.uploading(0.96))
    }

    #expect(lines(of: shown).joined().contains("░"))
  }

  @Test(arguments: ["a.py", "ab", "港湾燈塔.png"])
  func `a chip drawn at the width it measured is the one that was measured`(name: String)
  {
    let remove = AttachmentButton(action: "remove", title: "Remove", isRemove: true)
    let open = AttachmentButton(action: "open", title: "Open", icon: .open)
    var differs: [String] = []
    for state in [AttachmentPhase.idle, .error] {
      for buttons in [[], [remove], [open, remove]] {
        let figures = AttachmentFigures(
          variant: .chip, name: name, type: "PY", state: state, meta: "4 kB",
          error: "Too large", buttons: buttons, wording: Wording())
        for width in 7...60 {
          let measured = figures.plan(width: width, charset: .unicode, isFilled: true)
          if figures.plan(width: measured.columns, charset: .unicode, isFilled: true)
            != measured
          {
            differs.append("\(state) with \(buttons.count) at \(width)")
          }
        }
      }
    }

    #expect(differs.isEmpty, "\(differs)")
  }

  @Test(arguments: [
    (AttachmentStyle.chip, listProbe), (.chip, listAscii), (.pill, listProbe),
    (.pill, listAscii),
  ])
  func `a failed file shows its reason and buttons from seven columns up`(
    style: AttachmentStyle, profile: TerminalProfile
  ) async throws {
    var cut: [Int] = []
    for columns in 7...24 {
      let shown = try await screen(columns: columns, rows: 40, profile: profile) {
        Attachment("notes.csv")
          .state(.failed("Too large")).removable().onAction { _ in }
          .attachmentStyle(style)
      }
      let text = lines(of: shown).joined().filter { !$0.isWhitespace }
      if !(text.contains("Toolarge") && text.contains("Retry")
        && (text.contains("×") || text.contains("x")))
      {
        cut.append(columns)
      }
    }

    #expect(cut.isEmpty, "cut off at \(cut) columns")
  }

  @Test
  func `the arrows move over the buttons, and Enter and Space press them`() async throws {
    let acts = Actions()

    // The cursor starts on Retry, and a press of the × leaves it on the name.
    _ = try await screen(
      rows: 1,
      input: [
        listKey(.enter), listKey(.left), listKey(" "), listKey(.right), listKey("l"),
        listKey(.enter), listKey(.enter), listKey("l"), listKey(.enter), listKey("l"),
        listKey("h"), listKey(.enter),
      ]
    ) { failedFile(acts) }

    #expect(acts.names == ["retry", "open", "remove", "open", "open"])
  }

  @Test
  func `the legend names what Enter does, and Delete shares the word of the ×`()
    async throws
  {
    func legend(after input: [InputEvent]) async throws -> String {
      let shown = try await screen(rows: 3, input: input) {
        VStack(alignment: .leading) {
          failedFile(Actions())
          KeyLegend()
        }
      }
      return lines(of: shown).last ?? ""
    }

    #expect(try await legend(after: []) == "← action · ⏎ retry · ⌦ remove")
    #expect(try await legend(after: [listKey(.left)]) == "→ action · ⏎ open · ⌦ remove")
    #expect(
      try await legend(after: [listKey(.right)]) == "← action · ⏎/⌦ remove")
  }

  @Test(arguments: [(40, 7, 0), (33, 6, 0), (31, 4, 0), (30, 12, 1)])
  func `a bar gives way to keep the × on its row`(columns: Int, cells: Int, under: Int)
    async throws
  {
    let shown = try await screen(columns: columns, rows: 4) {
      Attachment("a.py").state(.uploading(0.5)).removable()
        .onAction { _ in }
    }

    let rows = lines(of: shown)
    let bar = try #require(rows.firstIndex { $0.contains("░") })
    #expect(rows[bar].count { $0 == "█" || $0 == "░" } == cells)
    #expect(rows.firstIndex { $0.contains("×") } == bar + under)
  }
  @Test
  func `with nothing to press after it a bar keeps its cells`() async throws {
    let shown = try await screen(columns: 33, rows: 3) {
      Attachment("a.py").state(.uploading(0.5))
    }

    #expect(lines(of: shown).last?.count { $0 == "█" || $0 == "░" } == 12)
  }

  @Test(arguments: [KeyCode.delete, .backspace])
  func `Delete and Backspace remove a removable attachment`(code: KeyCode) async throws {
    let acts = Actions()

    _ = try await screen(rows: 1, input: [listKey(code)]) { failedFile(acts) }
    _ = try await screen(rows: 1, input: [listKey(code)]) {
      Attachment("a.py").state(.failed).onAction { acts.names.append($0.name) }
    }

    #expect(acts.names == ["remove"])
  }

  @Test(arguments: [
    (AttachmentState.idle, true, true, "open" as String?), (.failed, true, true, "retry"),
    (.idle, false, true, nil as String?), (.failed, false, true, "retry"),
  ])
  func `the cursor starts on Retry, else on the first action, and never on the ×`(
    state: AttachmentState, hasAction: Bool, removable: Bool, pressed: String?
  ) async throws {
    let acts = Actions()

    _ = try await screen(rows: 1, input: [listKey(.enter)]) {
      Attachment("a.py")
        .state(state)
        .removable(removable)
        .actions(hasAction ? [IconAct("open", icon: .open)] : [])
        .onAction { acts.names.append($0.name) }
    }

    #expect(acts.names == [pressed].compactMap(\.self))
  }

  @Test
  func `an arrow with nowhere to go belongs to the view around the attachment`()
    async throws
  {
    let acts = Actions()

    _ = try await screen(
      rows: 2,
      input: [listKey(.right), listKey(.right), listKey(.left), listKey(.left)]
    ) {
      VStack {
        Attachment("a.py")
          .removable()
          .actions([IconAct("open", icon: .open)])
          .onAction { acts.names.append($0.name) }
      }
      .keyBinding("left", label: "before") { acts.names.append("before") }
      .keyBinding("right", label: "after") { acts.names.append("after") }
    }

    #expect(acts.names == ["after", "before"])
  }

  @Test
  func `only an attachment with something to press is a Tab stop`() async throws {
    let acts = Actions()

    _ = try await screen(
      rows: 4, input: [listKey(.delete), listKey(.tab), listKey(.delete)]
    ) {
      VStack(alignment: .leading) {
        Attachment("deaf.py").removable()
        Attachment("bare.py").onAction { _ in acts.names.append("bare") }
        Attachment("a.py").removable().onAction { _ in acts.names.append("a") }
        Attachment("b.py").removable().onAction { _ in acts.names.append("b") }
      }
    }

    #expect(acts.names == ["a", "b"])
  }

  @Test
  func `the cursor stays on a button that stays, and goes to the name when its own goes`()
    async throws
  {
    let acts = Actions()

    // On open while failed, which stays when Retry goes; then on Retry, which the upload
    // takes away.
    _ = try await listScreen(
      of: { ChangingUpload(acts: acts) }, columns: 40, rows: 1,
      keys: [
        listKey(.left), listKey("u"), listKey(.enter), listKey("f"), listKey(.right),
        listKey(.enter), listKey("u"), listKey(.enter), listKey(.right), listKey(.enter),
      ])

    #expect(acts.names == ["open", "retry", "open"])
  }

  @Test(arguments: [AttachmentStyle.chip, .tile, .pill])
  func `Return twice on Retry retries and removes nothing`(
    style: AttachmentStyle
  ) async throws {
    let acts = Actions()

    _ = try await listScreen(
      of: { RetriedUpload(style: style, acts: acts) }, columns: 60, rows: 8,
      keys: [listKey(.enter), listKey(.enter), listKey(" ")])

    #expect(acts.names == ["retry", "submit", "submit"])
  }

  @Test(arguments: [AttachmentStyle.chip, .tile, .pill])
  func `a lone × is pressed by Return only once an arrow has put the cursor there`(
    style: AttachmentStyle
  ) async throws {
    let acts = Actions()

    _ = try await screen(
      columns: 60, rows: 8,
      input: [
        listKey(.enter), listKey(" "), listKey(.left), listKey(.right), listKey(.enter),
        // The press has put the cursor back on the name.
        listKey(.enter), listKey(.right), listKey(.left), listKey(.enter),
        // Past either end the arrow is the view's around this one.
        listKey(.left), listKey(.right), listKey(.right),
      ]
    ) {
      VStack {
        Attachment("a.py").removable().onAction { acts.names.append($0.name) }
          .attachmentStyle(style)
      }
      .keyBinding("enter", label: "submit") { acts.names.append("submit") }
      .keyBinding("space", label: "space") { acts.names.append("space") }
      .keyBinding("left", label: "before") { acts.names.append("before") }
      .keyBinding("right", label: "after") { acts.names.append("after") }
    }

    #expect(
      acts.names == [
        "submit", "space", "before", "remove", "submit", "submit", "before", "after",
      ])
  }

  @Test(arguments: [
    [listKey(.right), listKey(.tab), listKey(.right), listKey(.enter)],
    [listKey(.right), listKey(.tab), listKey(.delete)],
  ])
  func `a file that lost the focus on its × keeps it when Return comes back`(
    keys: [InputEvent]
  ) async throws {
    let acts = Actions()

    _ = try await listScreen(
      of: { TwoFiles(acts: acts) }, columns: 40, rows: 2,
      keys: keys + [listKey(.enter)])

    #expect(acts.names == ["b.py remove"])
  }

  @Test func `a retried file left on its × is not removed when it comes back`()
    async throws
  {
    let acts = Actions()

    _ = try await listScreen(
      of: { TwoFiles(acts: acts, isSecondFailed: true) }, columns: 40, rows: 2,
      keys: [listKey(.right), listKey(.tab), listKey(.enter), listKey(.enter)])

    #expect(acts.names == ["b.py retry"])
  }

  @Test func `a view reused for the next file does not stay on the ×`() async throws {
    let acts = Actions()

    _ = try await listScreen(
      of: { TwoFiles(acts: acts, isByIndex: true) }, columns: 40, rows: 2,
      keys: [listKey(.right), listKey(.delete), listKey(.enter)])

    #expect(acts.names == ["a.py remove"])
  }

  @Test func `Return after a click on the × removes nothing more`() async throws {
    let acts = Actions()

    _ = try await screen(
      rows: 2, input: [press(13, 0), release(13, 0), listKey(.enter)]
    ) {
      Attachment("a.py").removable().onAction { acts.names.append($0.name) }
    }

    #expect(acts.names == ["remove"])
  }

  @Test func `a Delete the program refuses leaves the cursor where it was`() async throws
  {
    let acts = Actions()

    _ = try await screen(rows: 1, input: [listKey(.delete), listKey(.enter)]) {
      Attachment("a.py").removable().actions([IconAct("open", icon: .open)])
        .onAction { acts.names.append($0.name) }
    }

    #expect(acts.names == ["remove", "open"])
  }

  @Test
  func `a program's handlers run once each, by click and by key`() async throws {
    let acts = Actions()
    let attachment: @MainActor () -> Attachment = { handled(acts) }
    let row = try lines(of: await screen(rows: 1, attachment))[0]
    var clicks: [InputEvent] = []
    for word in ["Open", "Retry", "×"] {
      let column = try #require(columnOf(word, in: row))
      clicks += [press(column, 0), release(column, 0)]
    }

    _ = try await screen(rows: 1, input: clicks, attachment)
    #expect(acts.names == ["open", "retry", "remove"])

    // The cursor starts on Retry.
    acts.names = []
    _ = try await screen(
      rows: 1,
      input: [
        listKey(.enter), listKey(.left), listKey(" "), listKey("o"), listKey(.delete),
      ], attachment)
    #expect(acts.names == ["retry", "open", "open", "remove"])
  }

  @Test(arguments: [
    (KeyCode.enter, "retry"), (.character(" "), "retry"), (.character("o"), "open"),
    (.delete, "remove"), (.backspace, "remove"),
  ])
  func `a key held down acts once`(code: KeyCode, act: String) async throws {
    let acts = Actions()
    let held = [
      listKey(code), .key(Key(code: code, kind: .repeat)),
      .key(Key(code: code, kind: .repeat)),
    ]

    _ = try await screen(rows: 1, input: held) { handled(acts) }

    #expect(acts.names == [act])
  }

  @Test(arguments: [KeyCode.delete, .backspace])
  func `a held key removes one file and leaves the next`(code: KeyCode) async throws {
    let acts = Actions()

    _ = try await listScreen(
      of: { RemovedFiles(acts: acts) }, columns: 40, rows: 3,
      keys: [
        listKey(code), .key(Key(code: code, kind: .repeat)),
        .key(Key(code: code, kind: .repeat)),
      ])

    #expect(acts.names == ["a.py"])
  }

  @Test
  func `a disabled button and a busy one take neither a click nor their key`()
    async throws
  {
    let acts = Actions()
    let attachment: @MainActor () -> Attachment = {
      Attachment("a.py").actions {
        Button("Open") { acts.names.append("open") }.keyboardShortcut("o").disabled()
        Button("Send") { acts.names.append("send") }.keyboardShortcut("s").busy()
      }
    }
    let row = try lines(of: await screen(rows: 1, attachment))[0]
    var input: [InputEvent] = [listKey("o"), listKey("s")]
    for word in ["Open", "Send"] {
      let column = try #require(columnOf(word, in: row))
      input += [press(column, 0), release(column, 0)]
    }

    _ = try await screen(rows: 1, input: input, attachment)

    #expect(acts.names.isEmpty)
  }

  @Test
  func `the cursor passes over a disabled button`() async throws {
    let acts = Actions()

    _ = try await screen(
      rows: 1, input: [listKey(.enter), listKey(.left), listKey(.enter)]
    ) {
      Attachment("a.py").actions {
        Button("Open") { acts.names.append("open") }.disabled()
        Button("Copy") { acts.names.append("copy") }
      }
    }

    // There is nothing left of Copy to move to.
    #expect(acts.names == ["copy", "copy"])
  }

  @Test
  func `a focused button that disappears leaves the cursor on the name`() async throws {
    let acts = Actions()

    _ = try await listScreen(
      of: { DroppedButton(acts: acts) }, columns: 40, rows: 1,
      keys: [listKey("u"), listKey(.enter), listKey(.right), listKey(.enter)])

    #expect(acts.names == ["copy"])
  }

  @Test
  func `a disabled button is dimmed in a pill`() async throws {
    func style(disabled: Bool) async throws -> RenderedCell {
      let shown = try await screen(rows: 1) {
        Attachment("a.py")
          .actions {
            // The cursor starts here, so that Open is never drawn as focused.
            Button("Copy") {}
            Button("Open") {}.disabled(disabled)
          }
          .attachmentStyle(.pill)
      }
      let column = try #require(columnOf("Open", in: lines(of: shown)[0]))
      return shown.rows[0][column].cell
    }

    #expect(try await style(disabled: true) != style(disabled: false))
  }

  @Test
  func `a host is not sent a disabled button`() throws {
    let description = try #require(
      describedRoot(
        Attachment("a.py").actions {
          Button("Open") {}.disabled()
          Button("Copy") {}
        }
      ).viewDescription)
    let sent = String(describing: description.props["actions"])

    #expect(sent.contains("Copy"))
    #expect(!sent.contains("Open"))
  }

  @Test
  func `a key that does not fit its button is left out, not the words`() async throws {
    let shown = try await screen(rows: 8) {
      Attachment("a.py")
        .actions { Button("Open the maps") {}.keyboardShortcut("o") }
        .attachmentStyle(.tile)
    }

    let row = try #require(lines(of: shown).last)
    #expect(row.contains("Open the maps"))
    #expect(!row.contains("maps o"))
  }

  @Test
  func `an icon-only button goes by its help, and with none by the word for a press`()
    async throws
  {
    let wording = Wording()
    let named = Attachment("a.py").actions {
      Button(icon: .open) {}.help("Open it").keyboardShortcut("o")
    }
    let blank = Attachment("a.py").actions {
      Button("", icon: .open) {}.help("Open it").keyboardShortcut("o")
    }
    let unnamed = Attachment("a.py").actions { Button(icon: .open) {} }
    let size = TerminalSize(columns: 40, rows: 1)
    func legend(_ attachment: Attachment, input: [InputEvent] = []) async throws -> String
    {
      let shown = try await screen(columns: 80, rows: 3, input: input) {
        VStack(alignment: .leading) {
          attachment
          KeyLegend()
        }
      }
      return lines(of: shown).last ?? ""
    }

    #expect(
      named.describedParts(in: size, charset: .unicode).map(\.label) == ["Open it"])
    #expect(
      unnamed.describedParts(in: size, charset: .unicode).map(\.label)
        == [wording.legend.press])
    let help = wording.legend.buttonTitle("Open it")
    // The button's key and Enter share an entry.
    #expect(try await legend(named) == "o/⏎ \(help)")
    #expect(try await legend(blank) == "o/⏎ \(help)")
    #expect(try await legend(unnamed) == "⏎ \(wording.legend.press)")
  }

  @Test(arguments: [(-1.0, "0%"), (2.0, "100%")])
  func `a share out of range is drawn as the nearest end`(share: Double, text: String)
    async throws
  {
    let shown = try lines(
      of: await screen { Attachment("a.py").state(.uploading(share)) })

    #expect(shown.joined().contains("· \(text)"))
  }

  @Test
  func `a share that is no number is left unsaid`() async throws {
    let shown = try lines(
      of: await screen { Attachment("a.py").state(.uploading(.nan)) }
    ).joined()

    #expect(shown.contains("Uploading"))
    #expect(!shown.contains("%"))
  }

  @Test
  func `a tile's bar stands a cell from its share at the end`() async throws {
    let shown = try await screen(rows: 8) {
      Attachment("a.py").state(.uploading(1)).attachmentStyle(.tile)
    }

    #expect(lines(of: shown).contains("███████████ 100%"))
  }

  @Test
  func `a failed file with no handler for it shows no Retry`() async throws {
    let row = try lines(
      of: await screen(rows: 1) {
        Attachment("a.py").state(.failed("No")).onRemove {}
      })[0]

    #expect(row.contains("No"))
    #expect(!row.contains("Retry"))
  }

  @Test(arguments: [
    (AttachmentStyle.chip, listProbe), (.chip, listNoColour), (.tile, listProbeASCII),
    (.pill, listProbe), (.pill, listNoColour),
  ])
  func `with only a × to press, focus is drawn on the name and moves no cell`(
    style: AttachmentStyle, profile: TerminalProfile
  ) async throws {
    func shown(focused: Bool) async throws -> ScreenGrid {
      try await screen(columns: 60, rows: 8, profile: profile) {
        let file = Attachment("a.py").removable()
        return (focused ? file.onAction { _ in } : file).attachmentStyle(style)
      }
    }
    let rest = try await shown(focused: false)
    let focused = try await shown(focused: true)

    #expect(lines(of: focused) == lines(of: rest))
    let cells = zip(focused.rows.joined(), rest.rows.joined())
    let changed = cells.filter { $0.0.cell != $0.1.cell }.map(\.0.cell.character)
    #expect(String(changed) == "a.py")
  }

  @Test(arguments: [
    (AttachmentStyle.chip, listProbe, "▐Retry▌"),
    (.chip, listNoColour, "[Retry]"), (.chip, listAscii, "[Retry]"),
    (.tile, listNoColour, "[Retry]"), (.tile, listProbeASCII, "[Retry]"),
    (.pill, listProbe, "Retry"), (.pill, listNoColour, "Retry"),
    (.pill, listAscii, "Retry"),
  ])
  func `the button under the cursor is a chip that moves no cell`(
    style: AttachmentStyle, profile: TerminalProfile, chip: String
  ) async throws {
    // At rest the file above, a chip of one row, holds the focus.
    func shown(_ input: [InputEvent]) async throws -> ScreenGrid {
      try await screen(columns: 60, rows: 9, profile: profile, input: input) {
        VStack(alignment: .leading) {
          Attachment("b.py").removable().onAction { _ in }.attachmentStyle(.chip)
          Attachment("a.py").state(.failed("No")).removable().onAction { _ in }
            .attachmentStyle(style)
        }
      }
    }
    let focused = try await shown([listKey(.tab)])
    let rest = try await shown([])

    #expect(lines(of: focused) == lines(of: rest))
    // Each screen numbers its styles by itself, so the styles are compared by what they are.
    let cells = zip(focused.rows.dropFirst().joined(), rest.rows.dropFirst().joined())
    let changed = cells.filter {
      ScreenGrid.style(of: $0.0.cell, palette: focused.palette)
        != ScreenGrid.style(of: $0.1.cell, palette: rest.palette)
    }.map(\.0.cell.character)
    #expect(String(changed) == chip)
  }

  @Test
  func `a button let go somewhere else runs nothing`() async throws {
    let acts = Actions()

    _ = try await screen(
      rows: 2,
      input: [
        press(13, 0), release(13, 1), press(5, 0), release(13, 0), press(13, 0),
        release(3, 0),
      ]
    ) {
      Attachment("a.py").removable().onAction { acts.names.append($0.name) }
    }

    #expect(acts.names.isEmpty)
  }

  @Test
  func `a button that moved under the pointer runs nothing`() async throws {
    let acts = Actions()

    // Retry stands where the × was once the upload has failed.
    _ = try await listScreen(
      of: { FailingUpload(acts: acts) }, columns: 40, rows: 1,
      keys: [press(22, 0), listKey("f"), release(22, 0)])

    #expect(acts.names.isEmpty)
  }

  @Test
  func `only an attachment that can run acts offers its buttons to a tool`() {
    let size = TerminalSize(columns: 40, rows: 1)
    let drawn = Attachment("a.py").removable()

    #expect(drawn.describedParts(in: size, charset: .unicode).isEmpty)
    #expect(drawn.pointerEvents.isEmpty)

    let parts = drawn.onAction { _ in }.describedParts(in: size, charset: .unicode)
    #expect(parts.map(\.label) == ["Remove"])
    #expect(parts.map(\.rect) == [Rect(column: 13, row: 0, columns: 1, rows: 1)])
  }

  @Test
  func `a tile places its picture on a terminal that draws them`() {
    let drawn = kitty(
      Attachment("harbour.png").blob("harbour").attachmentStyle(.tile)
        .pictures(tilePicture()))

    #expect(drawn.columns == [16])
    #expect(drawn.rows == [4])
    #expect(!drawn.bytes.contains("▀"))
    #expect(!drawn.bytes.contains("PNG"))
  }

  @Test(arguments: [listNoColour, listAscii])
  func `a tile without colour shows its type and no picture`(
    profile: TerminalProfile
  ) async throws {
    let shown = try await screen(profile: profile) {
      Attachment("harbour.png").blob("harbour").attachmentStyle(.tile)
        .pictures(tilePicture())
    }

    #expect(lines(of: shown).dropFirst().first?.contains("PNG") == true)
    #expect(!lines(of: shown).joined().contains { "▀▄█░▒▓@%".contains($0) })
  }

  @Test
  func `a tile whose picture the program has no pixels for shows its type`() async throws
  {
    let shown = try await screen {
      Attachment("harbour.png").blob("not-sent").attachmentStyle(.tile)
        .pictures(tilePicture())
    }

    #expect(lines(of: shown).dropFirst().first == "      PNG")
  }

  @Test
  func `a chip and a pill draw no picture`() {
    let chip = kitty(
      Attachment("harbour.png").blob("harbour").pictures(tilePicture()))
    let pill = kitty(
      Attachment("harbour.png").blob("harbour").attachmentStyle(.pill)
        .pictures(tilePicture()))

    #expect(chip.placed.isEmpty)
    #expect(pill.placed.isEmpty)
  }
}

/// An upload that fails when `f` is typed.
@MainActor
private final class FailingUpload: @MainActor Application {
  private let acts: Actions
  private var failed = false

  var body: some View {
    Attachment("a.py")
      .state(failed ? .failed("No") : .idle)
      .detail("1234567")
      .removable()
      .onAction { self.acts.names.append($0.name) }
      .keyBinding("f", label: "fail") { self.failed = true }
  }

  init(acts: Actions) {
    self.acts = acts
  }

  func apply(_ event: InputEvent) {}
}

/// Two files in a column, dropped on `remove`. A second one that is sent again cannot be
/// removed until it has arrived, which here it never does.
@MainActor
private final class TwoFiles: @MainActor Application {
  private let acts: Actions
  private var failed: String?
  private var files = ["a.py", "b.py"]
  private let isByIndex: Bool
  private var sending: String?

  var body: some View {
    VStack {
      if isByIndex {
        ForEach(Array(files.indices), id: \.self) { self.file(self.files[$0]) }
      } else {
        ForEach(files, id: \.self) { self.file($0) }
      }
    }
  }

  init(acts: Actions, isByIndex: Bool = false, isSecondFailed: Bool = false) {
    self.acts = acts
    self.failed = isSecondFailed ? "b.py" : nil
    self.isByIndex = isByIndex
  }

  private func file(_ name: String) -> some View {
    Attachment(name).state(name == failed ? .failed : .idle)
      .removable(name != sending)
      .onAction { action in
        self.acts.names.append("\(name) \(action.name)")
        if action.name == "remove" {
          self.files.removeAll { $0 == name }
        } else {
          self.failed = nil
          self.sending = name
        }
      }
  }

  func apply(_ event: InputEvent) {}
}

/// A failed upload that Retry sends on its way, in a view that submits on Return.
@MainActor
private final class RetriedUpload: @MainActor Application {
  private let acts: Actions
  private var failed = true
  private let style: AttachmentStyle

  var body: some View {
    VStack {
      Attachment("a.py").state(failed ? .failed : .uploading).removable()
        .onAction {
          self.acts.names.append($0.name)
          self.failed = false
        }
        .attachmentStyle(style)
    }
    .keyBinding("enter", label: "submit") { self.acts.names.append("submit") }
    .keyBinding("space", label: "space") { self.acts.names.append("submit") }
  }

  init(style: AttachmentStyle, acts: Actions) {
    self.acts = acts
    self.style = style
  }

  func apply(_ event: InputEvent) {}
}

/// An upload that `u` sends on its way and `f` fails.
@MainActor
private final class ChangingUpload: @MainActor Application {
  private let acts: Actions
  private var failed = true

  var body: some View {
    Attachment("a.py")
      .state(failed ? .failed : .uploading)
      .removable()
      .actions([IconAct("open", icon: .open)])
      .onAction { self.acts.names.append($0.name) }
      .keyBinding("u", label: "upload") { self.failed = false }
      .keyBinding("f", label: "fail") { self.failed = true }
  }

  init(acts: Actions) {
    self.acts = acts
  }

  func apply(_ event: InputEvent) {}
}

/// Files whose × takes them out of the list.
@MainActor
private final class RemovedFiles: @MainActor Application {
  private let acts: Actions
  private var files = ["a.py", "b.py", "c.py"]

  var body: some View {
    VStack {
      ForEach(files, id: \.self) { name in
        Attachment(name).onRemove {
          self.acts.names.append(name)
          self.files.removeAll { $0 == name }
        }
      }
    }
  }

  init(acts: Actions) {
    self.acts = acts
  }

  func apply(_ event: InputEvent) {}
}

/// An attachment whose first button `u` takes away.
@MainActor
private final class DroppedButton: @MainActor Application {
  private let acts: Actions
  private var canOpen = true

  var body: some View {
    Attachment("a.py")
      .actions {
        if canOpen {
          Button("Open") { self.acts.names.append("open") }
        }
        Button("Copy") { self.acts.names.append("copy") }
      }
      .keyBinding("u", label: "drop") { self.canOpen = false }
  }

  init(acts: Actions) {
    self.acts = acts
  }

  func apply(_ event: InputEvent) {}
}
