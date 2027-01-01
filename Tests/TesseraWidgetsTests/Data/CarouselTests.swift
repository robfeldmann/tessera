import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// The slides each move of a carousel told the program.
@MainActor
private final class Moves {
  var slides: [Int] = []
}

/// Slides named `Slide 1` to `Slide count`, each a line that says so.
@MainActor
private func numbered(_ count: Int) -> some View {
  ForEach(Array(1...count), id: \.self) { number in
    Text("Slide \(number)").help("Slide \(number)")
  }
}

/// `carousel` as it is once the graph has reconciled it with `state`.
@MainActor
private func reconciled<Content: View>(
  _ carousel: CarouselControl<Content>, _ state: inout CarouselState
) -> CarouselControl<Content> {
  carousel.reconcile(&state, isFocused: false)
  var carousel = carousel
  carousel.viewState = state
  return carousel
}

/// A slide that is the app's own view, a card.
private struct NotesSlide: View {
  var body: some View {
    Card("Own view") { Text("notes") }
  }
}

/// A picture of the shape of a slide, the lower half of each cell it fills opaque, so it
/// draws as `▄` where it shows and leaves the shade to be told from it.
private let halves: [String: Picture] = {
  let rgba = (0..<10).flatMap { row -> [UInt8] in
    let pixel: [UInt8] = row.isMultiple(of: 2) ? [0, 0, 0, 0] : [0x20, 0x8C, 0xA0, 0xFF]
    return Array([[UInt8]](repeating: pixel, count: 34).joined())
  }
  return Picture(width: 34, height: 10, rgba: rgba).map { ["halves": $0] } ?? [:]
}()

/// A carousel of two pictures, the second peeking in.
@MainActor
private func twoPictures() -> some View {
  CarouselControl {
    Image(blob: "halves", alt: "one")
    Image(blob: "halves", alt: "two")
  }
  .slideHeight(.lines(5))
  .onChange { _ in }
  .pictures(halves)
}

/// A carousel of three pictures on the second, the others peeking in.
@MainActor
private func threePictures() -> some View {
  CarouselControl(index: 1) {
    Image(blob: "halves", alt: "one")
    Image(blob: "halves", alt: "two")
    Image(blob: "halves", alt: "three")
  }
  .slideHeight(.lines(5))
  .onChange { _ in }
  .pictures(halves)
}

/// A turn of the wheel `step` slides on, at `milliseconds`.
private func swipe(_ step: Int, at milliseconds: Int) -> DescribedEvent {
  DescribedEvent(name: "swipe", value: .list([.integer(step), .integer(milliseconds)]))
}

/// The rows `screen` shows, without the blanks that end them.
private func lines(of screen: ScreenGrid) -> String {
  screen.rows.map { row in
    var line = String(row.filter { !$0.isContinuation }.map(\.cell.character))
    while line.last == " " {
      line.removeLast()
    }
    return line
  }.joined(separator: "\n")
}

/// What `root` draws at `columns` by `rows`.
@MainActor
private func drawn<Root: View>(
  columns: Int, rows: Int, _ root: @escaping @MainActor () -> Root
) async throws -> String {
  try await lines(
    of: listScreen(of: { ListViewApp(root) }, columns: columns, rows: rows))
}

/// A carousel of each look over three slides of release notes, on the second.
@MainActor
private func threeLooks() -> some View {
  VStack(alignment: .leading, spacing: 1) {
    ForEach(Array([CarouselStyle.peek, .arrows, .strip].enumerated()), id: \.offset) {
      CarouselControl(index: 1) {
        ForEach(Array(1...3), id: \.self) { number in
          VStack(alignment: .leading, spacing: 0) {
            Text("Slide \(number)").bold().underline()
            Text("")
            Text("Some release notes.")
          }
        }
      }
      .slideHeight(.pixels(120))
      .onChange { _ in }
      .carouselStyle($0.element)
    }
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Carousel kind` {
  @Test
  func `each carousel with focus shows it where the page draws it`() async throws {
    let wireframe = try Wireframe.fence("docs/design/kinds/carousel.md", "focused-40")
    // The page draws the three focused together and a screen focuses one, so each
    // carousel's rows come from a screen where it has the focus: the first from launch,
    // and each Tab the next.
    let rows = [0..<9, 9..<18, 18..<26]
    var composed: ScreenGrid?
    for (index, range) in rows.enumerated() {
      let screen = try await listScreen(
        of: { ListViewApp { threeLooks() } }, columns: 40, rows: wireframe.rowCount,
        keys: Array(repeating: listKey(.tab), count: index))
      if composed == nil {
        composed = screen
      } else {
        composed?.rows.replaceSubrange(range, with: screen.rows[range])
      }
    }
    let difference = wireframe.difference(
      from: try #require(composed), column: 0, row: 0, isWholeScreen: true)

    #expect(difference == nil, "\(String(describing: difference))")
  }

  @Test
  func `one swipe of many turns moves one slide until a quiet or a turn back`() {
    let moves = Moves()
    let carousel = CarouselControl { numbered(5) }.onChange { moves.slides.append($0) }
    var state = CarouselState()
    let shown = reconciled(carousel, &state)

    let turns = [
      // One swipe: each turn within 150 ms of the one before.
      (1, 0), (1, 100), (1, 200), (1, 349),
      // 150 ms of quiet begins another.
      (1, 499),
      // A turn back begins another at once.
      (-1, 500), (-1, 510),
    ]
    let handled = turns.map { shown.receive(swipe($0.0, at: $0.1), state: &state) }

    #expect(moves.slides == [1, 2, 1])
    #expect(handled == Array(repeating: .handled, count: turns.count))
  }

  @Test
  func `a swipe at an end goes to the page, and loop takes it round`() {
    let moves = Moves()
    let ended = CarouselControl { numbered(3) }.onChange { moves.slides.append($0) }
    var state = CarouselState()

    #expect(
      reconciled(ended, &state).receive(swipe(-1, at: 0), state: &state) == .ignored)
    #expect(moves.slides.isEmpty)

    let looping = ended.loop()

    #expect(
      reconciled(looping, &state).receive(swipe(-1, at: 0), state: &state) == .handled)
    #expect(moves.slides == [2])
  }

  @Test
  func `a change of index replaces the slide the user moved to`() {
    var state = CarouselState()
    let carousel = CarouselControl(index: 1) { numbered(4) }.onChange { _ in }
    let change = DescribedEvent(name: "change", value: .integer(3))

    var positions: [Int] = []
    let first = reconciled(carousel, &state)
    positions.append(state.position)
    _ = first.receive(change, state: &state)
    positions.append(state.position)
    // The same index keeps the place the user moved to.
    _ = reconciled(carousel, &state)
    positions.append(state.position)
    _ = reconciled(CarouselControl(index: 2) { numbered(4) }, &state)
    positions.append(state.position)
    // Past the last slide shows the last, and so does fewer slides than the place.
    _ = reconciled(CarouselControl(index: 9) { numbered(4) }, &state)
    positions.append(state.position)
    _ = reconciled(CarouselControl(index: 9) { numbered(2) }, &state)
    positions.append(state.position)

    #expect(positions == [1, 3, 3, 2, 3, 1])
  }

  @Test
  func `a change to the slide shown or to one that is not there moves nothing`() {
    let moves = Moves()
    let carousel = CarouselControl { numbered(3) }.onChange { moves.slides.append($0) }
    var state = CarouselState()
    let shown = reconciled(carousel, &state)

    let handled = [0, -1, 3].map {
      shown.receive(DescribedEvent(name: "change", value: .integer($0)), state: &state)
    }

    #expect(handled == [.ignored, .ignored, .ignored])
    #expect(moves.slides.isEmpty)
  }

  @Test
  func `without an index the carousel stays with its slide as others come and go`() {
    func named(_ names: [String]) -> some View {
      ForEach(names, id: \.self) { Text($0).help($0) }
    }
    var state = CarouselState()
    let first = reconciled(
      CarouselControl { named(["a", "b", "c"]) }.onChange { _ in }, &state)
    var shown: [String] = []
    func record() {
      shown.append(state.names[state.position] ?? "")
    }
    record()
    _ = reconciled(CarouselControl { named(["z", "a", "b", "c"]) }, &state)
    record()
    _ = first.receive(DescribedEvent(name: "change", value: .integer(2)), state: &state)
    record()
    _ = reconciled(CarouselControl { named(["b", "c"]) }, &state)
    record()
    // A slide that left hands its place to the one that took it.
    _ = reconciled(CarouselControl { named(["c", "d"]) }, &state)
    record()

    #expect(shown == ["a", "a", "b", "b", "c"])
  }

  @Test
  func `a hidden view is no slide and each element of a list is one`() {
    var state = CarouselState()
    _ = reconciled(
      CarouselControl {
        Button("Run") {}
        Text("secret").hidden()
        ForEach(["a", "b"], id: \.self) { Text($0).help($0) }
      }, &state)

    #expect(state.names == ["Run", "a", "b"])
  }

  @Test
  func
    `a carousel nobody listens to takes no focus, keys, or pointer and draws no arrows`()
    async throws
  {
    var state = CarouselState()
    let carousel = reconciled(CarouselControl { numbered(3) }, &state)

    #expect(!carousel.takesFocus)
    #expect(carousel.keyBindings.isEmpty)
    #expect(carousel.pointerEvents.isEmpty)
    let size = TerminalSize(columns: 30, rows: 6)
    #expect(carousel.describedParts(in: size, charset: .unicode).isEmpty)

    let screen = try await drawn(columns: 30, rows: 6) {
      CarouselControl { numbered(3) }.slideHeight(.lines(5)).carouselStyle(.arrows)
    }

    assertInlineSnapshot(of: screen, as: .lines) {
      """
        ╭────────────────────────╮
        │ Slide 1                │
        │                        │
        │                        │
        ╰────────────────────────╯
                  ● ○ ○
      """
    }
  }

  @Test
  func `no slides take no rows, and one slide has no count or arrows`() async throws {
    let screen = try await drawn(columns: 30, rows: 8) {
      VStack(alignment: .leading, spacing: 0) {
        CarouselControl {}.onChange { _ in }
        Text("after none")
        CarouselControl { numbered(1) }.slideHeight(.lines(3)).onChange { _ in }
        CarouselControl { numbered(1) }.slideHeight(.lines(3))
          .onChange { _ in }
          .carouselStyle(.arrows)
      }
    }

    assertInlineSnapshot(of: screen, as: .lines) {
      """
      after none
      ╭────────────────────────────╮
      │ Slide 1                    │
      ╰────────────────────────────╯
      Slide 1
      ╭────────────────────────────╮
      │ Slide 1                    │
      ╰────────────────────────────╯
      """
    }
  }

  @Test
  func `under twelve columns the count goes and then the name, and the arrows stay`()
    async throws
  {
    let screen = try await drawn(columns: 11, rows: 4) {
      CarouselControl { numbered(3) }.slideHeight(.lines(3)).onChange { _ in }
    }

    assertInlineSnapshot(of: screen, as: .lines) {
      """
      ╭─────────╮
      │ Slide 1 │
      ╰─────────╯
      Slide…  ‹ ›
      """
    }
  }

  @Test
  func `tiles that do not fit show numbers around the slide shown`() async throws {
    let screen = try await drawn(columns: 30, rows: 12) {
      VStack(alignment: .leading, spacing: 0) {
        ForEach([0, 16, 39], id: \.self) { index in
          CarouselControl(index: index) { numbered(40) }
            .slideHeight(.lines(3)).onChange { _ in }.carouselStyle(.strip)
        }
      }
    }

    assertInlineSnapshot(of: screen, as: .lines) {
      """
      ╭────────────────────────────╮
      │ Slide 1                    │
      ╰────────────────────────────╯
      ▐1 ▌  2    3    4    5       …
      ╭────────────────────────────╮
      │ Slide 17                   │
      ╰────────────────────────────╯
      …  15   16  ▐17▌  18   19    …
      ╭────────────────────────────╮
      │ Slide 40                   │
      ╰────────────────────────────╯
      …  36   37   38   39  ▐40▌
      """
    }
  }

  @Test
  func `dots that do not fit give way to the count`() async throws {
    let screen = try await drawn(columns: 30, rows: 4) {
      CarouselControl(index: 16) { numbered(40) }
        .slideHeight(.lines(3)).onChange { _ in }.carouselStyle(.arrows)
    }

    assertInlineSnapshot(of: screen, as: .lines) {
      """
        ╭────────────────────────╮
      ‹ │ Slide 17               │ ›
        ╰────────────────────────╯
                 17 / 40
      """
    }
  }

  @Test
  func `each look describes what a press moves it with`() {
    let size = TerminalSize(columns: 40, rows: 6)
    let styles = [("peek", CarouselStyle.peek), ("arrows", .arrows), ("strip", .strip)]
    let parts = styles.map { name, style in
      var state = CarouselState()
      let carousel = reconciled(
        CarouselControl(index: 2) { numbered(3) }
          .slideHeight(.lines(5)).onChange { _ in }.holding(\.carouselStyle, style),
        &state)
      return carousel.describedParts(in: size, charset: .unicode).map { part in
        let rect = part.rect
        let props = part.props.sorted { $0.key < $1.key }
          .map { "\($0.key)=\($0.value)" }.joined(separator: " ")
        return "\(name) \(part.role) \(part.label) "
          + "\(rect.origin.column),\(rect.origin.row),"
          + "\(rect.size.columns)x\(rect.size.rows) \(props)"
      }.joined(separator: "\n")
    }.joined(separator: "\n")

    assertInlineSnapshot(of: parts, as: .lines) {
      """
      peek slidePeek Slide 2, Slide 2 0,0,5x5 current=bool(false)
      peek slideArrow previous 36,5,2x1 disabled=bool(false)
      peek slideArrow next 38,5,2x1 disabled=bool(true)
      arrows slideArrow previous 0,0,2x5 disabled=bool(false)
      arrows slideDot Slide 1, Slide 1 17,5,2x1 current=bool(false)
      arrows slideDot Slide 2, Slide 2 19,5,2x1 current=bool(false)
      arrows slideDot Slide 3, Slide 3 21,5,2x1 current=bool(true)
      strip slideTile Slide 1, Slide 1 0,5,9x1 current=bool(false)
      strip slideTile Slide 2, Slide 2 10,5,9x1 current=bool(false)
      strip slideTile Slide 3, Slide 3 20,5,9x1 current=bool(true)
      """
    }
  }

  @Test
  func `a card or picture inside another view keeps its own edge`() async throws {
    let screen = try await drawn(columns: 30, rows: 24) {
      VStack(alignment: .leading, spacing: 0) {
        CarouselControl { Card("Framed") { Text("a") }.frame(width: 20) }.slideHeight(
          .lines(3))
        CarouselControl { AnyView(Card("Erased") { Text("b") }) }.slideHeight(.lines(3))
        CarouselControl { Card("Set") { Text("c") }.disabled(false) }
          .slideHeight(.lines(3))
        CarouselControl { NotesSlide() }.slideHeight(.lines(3))
        CarouselControl { NotesSlide().help("Named") }.slideHeight(.lines(3))
        CarouselControl { AnyView(Image(builtin: .omp, alt: "Logo")) }.slideHeight(
          .lines(3))
      }
    }
    assertInlineSnapshot(of: screen, as: .lines) {
      """
      ╭─ Framed ─────────╮
      │ a                │
      ╰──────────────────╯
      Framed
      ╭─ Erased ───────────────────╮
      │ b                          │
      ╰────────────────────────────╯
      Erased
      ╭─ Set ──────────────────────╮
      │ c                          │
      ╰────────────────────────────╯
      Set
      ╭─ Own view ─────────────────╮
      │ notes                      │
      ╰────────────────────────────╯
      ╭─ Own view ─────────────────╮
      │ notes                      │
      ╰────────────────────────────╯
      Named
      ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
      ░░░░░░░░░░░░░Logo░░░░░░░░░░░░░
      ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
      Logo

      """
    }
  }

  @Test
  func `a column that grows in a slide shares out the slide's height`() async throws {
    let carousel = CarouselControl {
      VStack {
        VStack { Text("a") }.border().grow()
        Text("q")
      }
    }.slideHeight(.lines(7))
    let screen = try await drawn(columns: 12, rows: 8) { carousel }
    let framed = try await drawn(columns: 12, rows: 8) {
      carousel.frame(minHeight: .fraction(1))
    }
    assertInlineSnapshot(of: screen, as: .lines) {
      """
      ╭──────────╮
      │ ┌─┐      │
      │ │a│      │
      │ │ │      │
      │ └─┘      │
      │ q        │
      ╰──────────╯

      """
    }
    #expect(framed == screen)
  }

  @Test
  func `a count too wide for its row is left out rather than cut`() async throws {
    let screen = try await drawn(columns: 12, rows: 8) {
      VStack(alignment: .leading, spacing: 0) {
        CarouselControl(index: 99) { numbered(100) }
          .slideHeight(.lines(3))
          .onChange { _ in }
        CarouselControl(index: 99) { numbered(100) }.slideHeight(.lines(3))
          .frame(width: 8)
          .carouselStyle(.arrows)
      }
    }
    assertInlineSnapshot(of: screen, as: .lines) {
      """
      ╭──────────╮
      │ Slide…   │
      ╰──────────╯
      Slide …  ‹ ›
        ╭──╮
        │  │
        ╰──╯

      """
    }
  }

  @Test
  func `an index past the slides there so far shows once they arrive`() {
    var state = CarouselState()
    var positions: [Int] = []
    _ = reconciled(CarouselControl(index: 2) { numbered(1) }, &state)
    positions.append(state.position)
    let all = reconciled(
      CarouselControl(index: 2) { numbered(4) }.onChange { _ in }, &state)
    positions.append(state.position)
    // A place the user moved to stays, within the slides there are.
    _ = all.receive(
      DescribedEvent(name: "change", value: .integer(3)), state: &state)
    _ = reconciled(CarouselControl(index: 2) { numbered(2) }, &state)
    positions.append(state.position)
    _ = reconciled(CarouselControl(index: 2) { numbered(4) }, &state)
    positions.append(state.position)
    #expect(positions == [0, 2, 1, 1])
  }

  @Test
  func `a swipe that reaches the last slide does not run on into the page`() {
    let moves = Moves()
    let carousel = CarouselControl { numbered(2) }.onChange { moves.slides.append($0) }
    var state = CarouselState()
    let shown = reconciled(carousel, &state)
    let handled = [0, 50, 100].map { shown.receive(swipe(1, at: $0), state: &state) }
    #expect(moves.slides == [1])
    #expect(handled == [.handled, .handled, .handled])
  }

  @Test
  func `each peek of a middle slide moves to its own slide`() async throws {
    let moves = Moves()
    // At 40 columns the slide leaves a blank and two cells of a peek on each side.
    let press = { (column: Int) in
      InputEvent.mouse(
        MouseEvent(
          kind: .press(.left), position: TerminalPosition(column: column, row: 1)))
    }
    _ = try await listScreen(
      of: {
        ListViewApp {
          CarouselControl(index: 1) { numbered(4) }.slideHeight(.lines(5))
            .onChange { moves.slides.append($0) }
        }
      }, columns: 40, rows: 6,
      // On to the third slide and back to the second; then the blank and the edge of the
      // slide shown on each side, which move nothing; then the first slide.
      keys: [38, 0, 2, 3, 36, 37, 1].map(press))
    #expect(moves.slides == [2, 1, 0])
  }

  @Test
  func `a slide is as wide in the middle as at either end`() async throws {
    let screen = try await drawn(columns: 40, rows: 12) {
      VStack(alignment: .leading, spacing: 0) {
        ForEach([0, 1, 2], id: \.self) { index in
          CarouselControl(index: index) { numbered(3) }.slideHeight(.lines(3))
            .onChange { _ in }
        }
      }
    }
    assertInlineSnapshot(of: screen, as: .lines) {
      """
      ╭────────────────────────────────╮ ╭────
      │ Slide 1                        │ │ Sli
      ╰────────────────────────────────╯ ╰────
      Slide 1                       1 / 3  ‹ ›
      ─╮ ╭────────────────────────────────╮ ╭─
       │ │ Slide 2                        │ │
      ─╯ ╰────────────────────────────────╯ ╰─
      Slide 2                       2 / 3  ‹ ›
      ────╮ ╭────────────────────────────────╮
          │ │ Slide 3                        │
      ────╯ ╰────────────────────────────────╯
      Slide 3                       3 / 3  ‹ ›
      """
    }
  }

  @Test
  func `each peek wraps from the first and the last slide of a looping carousel`()
    async throws
  {
    let moves = Moves()
    // Every slide of a loop stands in the middle, two cells of a peek on each side.
    let press = { (column: Int) in
      InputEvent.mouse(
        MouseEvent(
          kind: .press(.left), position: TerminalPosition(column: column, row: 1)))
    }
    _ = try await listScreen(
      of: {
        ListViewApp {
          CarouselControl { numbered(3) }.loop().slideHeight(.lines(5))
            .onChange { moves.slides.append($0) }
        }
      }, columns: 40, rows: 6,
      // Before the first and, from there, after the last; then after the first, the one
      // after that, and before the last.
      keys: [0, 38, 38, 38, 0].map(press))
    #expect(moves.slides == [2, 0, 1, 2, 1])
  }

  @Test
  func `a press on a button in a peek moves to its slide and leaves the button alone`()
    async throws
  {
    let moves = Moves()
    var pressed = 0
    let position = TerminalPosition(column: 38, row: 1)
    _ = try await listScreen(
      of: {
        ListViewApp {
          CarouselControl {
            ForEach([0, 1], id: \.self) { _ in
              VStack { Button("Go") { pressed += 1 } }
            }
          }
          .slideHeight(.lines(3))
          .onChange { moves.slides.append($0) }
        }
      }, columns: 40, rows: 6,
      keys: [
        .mouse(MouseEvent(kind: .press(.left), position: position)),
        .mouse(MouseEvent(kind: .release(.left), position: position)),
      ])
    #expect(moves.slides == [1])
    #expect(pressed == 0)
  }

  @Test
  func `two looping slides peek as two that do not`() async throws {
    let screen = try await drawn(columns: 40, rows: 8) {
      VStack(alignment: .leading, spacing: 0) {
        ForEach([0, 1], id: \.self) { index in
          CarouselControl(index: index) { numbered(2) }.loop().slideHeight(.lines(3))
            .onChange { _ in }
        }
      }
    }
    assertInlineSnapshot(of: screen, as: .lines) {
      """
      ╭────────────────────────────────╮ ╭────
      │ Slide 1                        │ │ Sli
      ╰────────────────────────────────╯ ╰────
      Slide 1                       1 / 2  ‹ ›
      ────╮ ╭────────────────────────────────╮
          │ │ Slide 2                        │
      ────╯ ╰────────────────────────────────╯
      Slide 2                       2 / 2  ‹ ›
      """
    }
  }

  @Test
  func `a slide of two that loop keeps its state on moving away and back`() async throws {
    let wheel = InputEvent.mouse(
      MouseEvent(kind: .scroll(.down), position: TerminalPosition(column: 4, row: 2)))
    let next = InputEvent.mouse(
      MouseEvent(kind: .press(.left), position: TerminalPosition(column: 38, row: 5)))
    let screen = try await listScreen(
      of: {
        ListViewApp {
          CarouselControl {
            ScrollView { ForEach(1...9, id: \.self) { Text("line \($0)") } }
            Text("other")
          }
          .loop().slideHeight(.lines(5)).onChange { _ in }
        }
      }, columns: 40, rows: 6, keys: [wheel, next, next])
    assertInlineSnapshot(of: lines(of: screen), as: .lines) {
      """
      ╭────────────────────────────────╮ ╭────
      │ line 2                       █ │ │ oth
      │ line 3                       │ │ │
      │ line 4                       │ │ │
      ╰────────────────────────────────╯ ╰────
                                    1 / 2  ‹ ›
      """
    }
  }

  @Test
  func `a press and the wheel reach what is in a ringed slide`() async throws {
    let moves = Moves()
    let at = { (kind: MouseEventKind, row: Int) in
      InputEvent.mouse(
        MouseEvent(kind: kind, position: TerminalPosition(column: 3, row: row)))
    }
    let screen = try await listScreen(
      of: {
        ListViewApp {
          CarouselControl {
            VStack(alignment: .leading, spacing: 0) {
              Button("Go") { moves.slides.append(0) }
              ScrollView { ForEach(1...9, id: \.self) { Text("line \($0)") } }
            }
          }
          .slideHeight(.lines(5)).onChange { _ in }
        }
      }, columns: 30, rows: 5,
      keys: [at(.press(.left), 1), at(.release(.left), 1), at(.scroll(.down), 2)])
    #expect(moves.slides == [0])
    assertInlineSnapshot(of: lines(of: screen), as: .lines) {
      """
      ╭────────────────────────────╮
      │ ▐Go▌                       │
      │ line 2                   █ │
      │ line 3                   │ │
      ╰────────────────────────────╯
      """
    }
  }

  @Test
  func `under twenty four columns nothing peeks`() async throws {
    let screen = try await drawn(columns: 24, rows: 8) {
      VStack(alignment: .leading, spacing: 0) {
        ForEach([24, 23], id: \.self) { columns in
          CarouselControl(index: 1) { numbered(3) }.slideHeight(.lines(3))
            .onChange { _ in }
            .frame(width: columns)
        }
      }
    }
    assertInlineSnapshot(of: screen, as: .lines) {
      """
      ─╮ ╭────────────────╮ ╭─
       │ │ Slide 2        │ │
      ─╯ ╰────────────────╯ ╰─
      Slide 2       2 / 3  ‹ ›
      ╭─────────────────────╮
      │ Slide 2             │
      ╰─────────────────────╯
      Slide 2      2 / 3  ‹ ›
      """
    }
  }

  @Test
  func `only the peek under the pointer shows itself`() async throws {
    let over = InputEvent.mouse(
      MouseEvent(kind: .move, position: TerminalPosition(column: 0, row: 1)))
    let screen = try await listScreen(
      of: { ListViewApp { threePictures() } }, columns: 40, rows: 6, keys: [over])
    assertInlineSnapshot(of: lines(of: screen), as: .lines) {
      """
      ▄▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ ░░
      ▄▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ ░░
      ▄▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ ░░
      ▄▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ ░░
      ▄▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ ░░
      two                           2 / 3  ‹ ›
      """
    }
  }

  @Test
  func `a peeking picture shows itself under the pointer`() async throws {
    let over = InputEvent.mouse(
      MouseEvent(kind: .move, position: TerminalPosition(column: 38, row: 1)))
    let resting = try await listScreen(
      of: { ListViewApp { twoPictures() } }, columns: 40, rows: 6)
    let hovered = try await listScreen(
      of: { ListViewApp { twoPictures() } }, columns: 40, rows: 6, keys: [over])
    assertInlineSnapshot(of: lines(of: resting), as: .lines) {
      """
      ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ ░░░░░
      ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ ░░░░░
      ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ ░░░░░
      ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ ░░░░░
      ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ ░░░░░
      one                           1 / 2  ‹ ›
      """
    }
    assertInlineSnapshot(of: lines(of: hovered), as: .lines) {
      """
      ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ ▄▄▄▄▄
      ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ ▄▄▄▄▄
      ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ ▄▄▄▄▄
      ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ ▄▄▄▄▄
      ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ ▄▄▄▄▄
      one                           1 / 2  ‹ ›
      """
    }
  }
}

@MainActor
private final class BoundSlidesApp: @MainActor Application {
  var slide = 0
  var isConstant = false
  /// The last slide the program lets a person reach.
  var limit = 2
  var heard: [Int] = []

  var body: some View {
    Carousel(
      index: isConstant
        ? .constant(slide)
        : Binding(
          get: { self.slide }, set: { self.slide = min($0, self.limit) })
    ) {
      Text("one").help("One")
      Text("two").help("Two")
      Text("three").help("Three")
    }
    .slideHeight(lines: 3)
    .onChange { self.heard.append($0) }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
@Suite
struct `A bound carousel` {
  private func graph(for app: BoundSlidesApp) -> ViewGraph {
    let graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: 40, rows: 4))
    graph.layoutIfNeeded()
    return graph
  }

  private func press(_ code: KeyCode, in app: BoundSlidesApp, graph: ViewGraph) {
    Step.run(
      app, graph: graph, event: .key(Key(code: code)), isolation: MainActor.shared)
    graph.update()
    graph.layoutIfNeeded()
  }

  @Test
  func `a move writes the slide to the binding, then reports it`() {
    let app = BoundSlidesApp()
    let graph = graph(for: app)

    press(.tab, in: app, graph: graph)
    press(.right, in: app, graph: graph)
    press(.right, in: app, graph: graph)
    press(.left, in: app, graph: graph)

    #expect(app.slide == 1)
    #expect(app.heard == [1, 2, 1])
  }

  @Test
  func `the slide shown is the binding's, though it takes another than asked`() {
    let app = BoundSlidesApp()
    app.limit = 0
    let graph = graph(for: app)

    press(.tab, in: app, graph: graph)
    press(.end, in: app, graph: graph)

    #expect(app.slide == 0)
    #expect(drawnText(of: graph, columns: 40, rows: 4).contains("one"))
  }

  @Test
  func `a constant binding is read only, whatever hears it`() {
    let app = BoundSlidesApp()
    app.isConstant = true
    let graph = graph(for: app)

    press(.tab, in: app, graph: graph)
    press(.right, in: app, graph: graph)

    #expect(app.heard.isEmpty)
    #expect(drawnText(of: graph, columns: 40, rows: 4).contains("one"))
  }
}
