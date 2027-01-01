import InlineSnapshotTesting
import TesseraCore
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@testable import TesseraLayout

// MARK: Fixtures

/// A box with a title of plain text rows, as this module has no `Text`.
extension Box where Title == TextRows {
  init(
    title: String, border: BorderStyle = .rounded, @ViewBuilder content: () -> Content
  ) {
    self.init(border: border, content: content(), titleView: TextRows(title))
  }
}

/// A fixed-size block of one character.
private struct Block: LeafView, Equatable {
  let columns: Int
  let rows: Int
  let mark: Character

  init(_ columns: Int, _ rows: Int, _ mark: Character) {
    self.columns = columns
    self.rows = rows
    self.mark = mark
  }

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: columns, rows: rows)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    for row in 0..<min(rows, region.bounds.size.rows) {
      region.write(
        String(repeating: mark, count: min(columns, region.bounds.size.columns)),
        at: TerminalPosition(column: 0, row: row)
      )
    }
  }
}

/// A fixed-size view that draws one character at its top-leading cell and nothing else.
private struct Pip: LeafView, Equatable {
  let columns: Int
  let rows: Int
  let mark: Character

  init(_ columns: Int, _ rows: Int, _ mark: Character) {
    self.columns = columns
    self.rows = rows
    self.mark = mark
  }

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: columns, rows: rows)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    region.write(String(mark), at: TerminalPosition(column: 0, row: 0))
  }
}

/// A text on one row that reports and draws its own width.
private struct Label: LeafView, Equatable {
  let text: String

  init(_ text: String) {
    self.text = text
  }

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: text.count, rows: 1)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    region.write(text, at: TerminalPosition(column: 0, row: 0))
  }
}

/// A run of characters that wraps at the proposed width, so its height follows its width.
private struct Run: LeafView, Equatable {
  let count: Int

  init(_ count: Int) {
    self.count = count
  }

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    let width = max(min(count, proposal.width ?? count), 1)
    return TerminalSize(columns: width, rows: (count + width - 1) / width)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    let width = max(region.bounds.size.columns, 1)
    for row in 0..<((count + width - 1) / width) {
      region.write(
        String(repeating: "w", count: min(width, count - row * width)),
        at: TerminalPosition(column: 0, row: row)
      )
    }
  }
}

/// Records the proposals it is placed under.
private final class Proposals {
  var placed: [ProposedSize] = []
}

private struct Recorded: LeafView, Equatable {
  let proposals: Proposals
  let text: String

  static func == (lhs: Self, rhs: Self) -> Bool { lhs.text == rhs.text }

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    proposals.placed.append(proposal)
    return TerminalSize(columns: text.count, rows: 1)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    region.write(text, at: TerminalPosition(column: 0, row: 0))
  }
}

/// Proposes `proposal` to its one child, reports the child's answer, and keeps it.
private final class Answer {
  var size: TerminalSize?
}

private struct Probe: Layout {
  let proposal: ProposedSize
  let answer: Answer

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let size =
      subviews.first?.sizeThatFits(self.proposal) ?? TerminalSize(columns: 0, rows: 0)
    answer.size = size
    return size
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews.first?.place(at: bounds.origin, proposal: self.proposal)
  }
}

private func cells(_ columns: Int, _ rows: Int) -> TerminalSize {
  TerminalSize(columns: columns, rows: rows)
}

/// The size `view` reports when its parent proposes `width` by `height`.
@MainActor
private func size<Content: View>(
  _ view: Content,
  _ width: Int?,
  _ height: Int?
) -> TerminalSize? {
  let answer = Answer()
  let probe = Probe(proposal: ProposedSize(width: width, height: height), answer: answer)
  let graph = ViewGraph(root: { probe { view } }, size: cells(80, 24))
  graph.layoutIfNeeded()
  return answer.size
}

@MainActor
private func buffer<Content: View>(
  _ view: Content,
  _ size: TerminalSize,
  charset: Charset = .unicode
) -> Buffer {
  var environment = EnvironmentValues()
  environment.charset = charset
  let graph = ViewGraph(root: { view }, size: size, environment: environment)
  graph.layoutIfNeeded()
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return buffer
}

/// The characters `view` draws at `size`, a `·` for each cell it leaves blank.
@MainActor
private func drawn<Content: View>(
  _ view: Content,
  _ columns: Int,
  _ rows: Int,
  charset: Charset = .unicode
) -> String {
  let grid = buffer(view, cells(columns, rows), charset: charset)
  return (0..<rows)
    .map { row in
      (0..<columns)
        .map { column -> String in
          if case .grapheme(let grapheme) = grid[row, column].content {
            return grapheme
          }
          return "·"
        }
        .joined()
    }
    .joined(separator: "\n")
}

private var environment: EnvironmentValues { EnvironmentValues() }

// MARK: Border

@Suite
@MainActor
struct BorderTests {
  private var child: some View { Block(10, 2, "c") }

  @Test
  func `single border renders the light glyph set around the interior`() {
    assertInlineSnapshot(of: drawn(child.border(), 12, 4), as: .lines) {
      """
      ┌──────────┐
      │cccccccccc│
      │cccccccccc│
      └──────────┘
      """
    }
  }

  @Test
  func `rounded heavy and double borders render their token corner glyphs`() {
    assertInlineSnapshot(of: drawn(child.border(.rounded), 12, 4), as: .lines) {
      """
      ╭──────────╮
      │cccccccccc│
      │cccccccccc│
      ╰──────────╯
      """
    }
    assertInlineSnapshot(of: drawn(child.border(.heavy), 12, 4), as: .lines) {
      """
      ┏━━━━━━━━━━┓
      ┃cccccccccc┃
      ┃cccccccccc┃
      ┗━━━━━━━━━━┛
      """
    }
    assertInlineSnapshot(of: drawn(child.border(.double), 12, 4), as: .lines) {
      """
      ╔══════════╗
      ║cccccccccc║
      ║cccccccccc║
      ╚══════════╝
      """
    }
  }

  @Test
  func `dashed borders draw their dashes across, down, and at the corners`() {
    assertInlineSnapshot(of: drawn(child.border(.dashed), 12, 4), as: .lines) {
      """
      ╌╌╌╌╌╌╌╌╌╌╌╌
      ╎cccccccccc╎
      ╎cccccccccc╎
      ╌╌╌╌╌╌╌╌╌╌╌╌
      """
    }
    assertInlineSnapshot(of: drawn(child.border(.heavyDashed), 12, 4), as: .lines) {
      """
      ╍╍╍╍╍╍╍╍╍╍╍╍
      ╏cccccccccc╏
      ╏cccccccccc╏
      ╍╍╍╍╍╍╍╍╍╍╍╍
      """
    }
  }

  @Test
  func `custom border glyphs render the supplied set at the same geometry`() {
    let glyphs = BorderGlyphs(corner: "*", horizontal: "=", vertical: ":")
    let style = BorderStyle.custom(glyphs)

    assertInlineSnapshot(of: drawn(child.border(style), 12, 4), as: .lines) {
      """
      *==========*
      :cccccccccc:
      :cccccccccc:
      *==========*
      """
    }
    #expect(
      drawn(child.border(style), 12, 4, charset: .ascii)
        == drawn(child.border(style), 12, 4))
  }

  @Test
  func `ascii charset substitutes the ascii border set for every family`() {
    let plain = drawn(child.border(.ascii), 12, 4)
    assertInlineSnapshot(of: plain, as: .lines) {
      """
      +----------+
      |cccccccccc|
      |cccccccccc|
      +----------+
      """
    }
    for style in [BorderStyle.single, .rounded, .heavy, .double] {
      #expect(drawn(child.border(style), 12, 4, charset: .ascii) == plain)
    }
    assertInlineSnapshot(
      of: drawn(child.border(.dashed), 12, 4, charset: .ascii), as: .lines
    ) {
      """
      +----------+
      :cccccccccc:
      :cccccccccc:
      +----------+
      """
    }
    #expect(
      drawn(child.border(.heavyDashed), 12, 4, charset: .ascii)
        == drawn(child.border(.dashed), 12, 4, charset: .ascii)
    )
  }

  @Test
  func `empty line style draws the ring in the border role`() {
    let grid = buffer(child.border(), cells(12, 4))
    let expected = environment.defaultStyle.merging(environment.styleRoles[.border])

    for position in [(0, 0), (0, 5), (1, 0), (3, 11)] {
      #expect(grid[position.0, position.1].style == expected)
    }
    #expect(grid[1, 1].style == environment.defaultStyle)
  }

  @Test
  func `explicit line style is the ring's complete style`() {
    let line = Style(foreground: .rgb(255, 0, 0), attributes: .bold)
    let grid = buffer(child.border(.single, line), cells(12, 4))

    #expect(grid[0, 0].style == environment.defaultStyle.merging(line))
    #expect(grid[2, 11].style == environment.defaultStyle.merging(line))
    #expect(
      grid[0, 0].style
        != environment.defaultStyle.merging(environment.styleRoles[.border]))
  }

  @Test
  func `a focused ring is heavy in the focus role, and a heavy ring changes colour only`()
  {
    let single = buffer(child.border(.single, isFocused: true), cells(12, 4))
    #expect(single[0, 0].content == .grapheme("┏"))
    #expect(single[1, 0].content == .grapheme("┃"))
    #expect(
      single[0, 0].style
        == environment.defaultStyle.merging(environment.styleRoles[.focus]))
    let line = Style(foreground: .rgb(255, 0, 0))
    #expect(
      buffer(child.border(.rounded, line, isFocused: true), cells(12, 4))[0, 0].style
        == single[0, 0].style
    )
    #expect(
      drawn(child.border(.heavy, isFocused: true), 12, 4)
        == drawn(child.border(.heavy), 12, 4))
    #expect(
      drawn(child.border(.double, isFocused: true), 12, 4)
        == drawn(child.border(.double), 12, 4)
    )
    #expect(
      buffer(child.border(.heavy, isFocused: true), cells(12, 4))[0, 0].style
        != buffer(child.border(.heavy), cells(12, 4))[0, 0].style
    )
  }

  @Test
  func `a focused ring in the ascii charset keeps the ascii set and shows focus in bold`()
  {
    let grid = buffer(
      child.border(.single, isFocused: true), cells(12, 4), charset: .ascii)
    #expect(grid[0, 0].content == .grapheme("+"))
    #expect(grid[0, 0].style.attributes.contains(.bold))
    #expect(
      drawn(child.border(.single, isFocused: true), 12, 4, charset: .ascii)
        == drawn(child.border(.single), 12, 4, charset: .ascii)
    )
  }

  @Test
  func `border reports child size plus one cell on every edge`() {
    #expect(size(child.border(), nil, nil) == cells(12, 4))
    #expect(size(child.border(), 12, 4) == cells(12, 4))
    #expect(size(child.border(), 40, 20) == cells(12, 4))
  }

  @Test
  func `child content wraps at the interior width and the ring reserves its cells`() {
    #expect(size(Run(12).border(), 6, nil) == cells(6, 5))
    assertInlineSnapshot(of: drawn(Run(12).border(), 6, 5), as: .lines) {
      """
      ┌────┐
      │wwww│
      │wwww│
      │wwww│
      └────┘
      """
    }
  }

  @Test
  func `border clips non text geometry to the interior`() {
    assertInlineSnapshot(of: drawn(Block(10, 6, "c").border(), 6, 4), as: .lines) {
      """
      ┌────┐
      │cccc│
      │cccc│
      └────┘
      """
    }
  }

  @Test
  func `one by one frame paints only the top left corner`() {
    #expect(size(child.border(), 1, 1) == cells(3, 1))
    #expect(drawn(child.border(), 1, 1) == "┌")
    #expect(drawn(child.border(.rounded), 1, 1) == "╭")
    assertInlineSnapshot(of: drawn(child.border(), 3, 3), as: .lines) {
      """
      ┌─┐
      │c│
      └─┘
      """
    }
  }

  @Test
  func `zero area frame paints nothing`() {
    assertInlineSnapshot(
      of: drawn(child.border().frame(width: 0, height: 0), 3, 2), as: .lines
    ) {
      """
      ···
      ···
      """
    }
    #expect(size(child.border(), 0, 0) == cells(12, 0))
  }

  @Test
  func `custom glyph wider than one cell fails a precondition`() async {
    await #expect(processExitsWith: .failure) {
      _ = BorderGlyphs(corner: "✅", horizontal: "-", vertical: "|")
    }
    await #expect(processExitsWith: .failure) {
      _ = BorderGlyphs(corner: "+", horizontal: "-", vertical: "\u{200B}")
    }
  }
}

// MARK: Box

@Suite
@MainActor
struct BoxTests {
  private var content: some View { Block(8, 2, "c") }

  @Test
  func `untitled box insets its child by the ring and one padding column on each side`() {
    assertInlineSnapshot(of: drawn(Box { content }, 12, 4), as: .lines) {
      """
      ╭──────────╮
      │·cccccccc·│
      │·cccccccc·│
      ╰──────────╯
      """
    }
    #expect(size(Box { content }, nil, nil) == cells(12, 4))
    #expect(size(Box { content }, 12, 4) == cells(12, 4))
  }

  @Test
  func `untitled box draws an unbroken top border`() {
    #expect(drawn(Box { content }, 12, 4).split(separator: "\n")[0] == "╭──────────╮")
  }

  @Test
  func `title interrupts the top border without adding a row`() {
    assertInlineSnapshot(
      of: drawn(Box(title: "Title") { Label("Content") }, 14, 3), as: .lines
    ) {
      """
      ╭─ Title ────╮
      │·Content····│
      ╰────────────╯
      """
    }
    #expect(size(Box(title: "Title") { Label("Content") }, 14, 3) == cells(11, 3))
    #expect(size(Box(title: "Title") { Label("Content") }, nil, nil) == cells(11, 3))
  }

  @Test
  func
    `title view is proposed the top border width less six cells and clipped to one row`()
  {
    let proposals = Proposals()
    _ = drawn(
      Box(border: .rounded) {
        Label("Content")
      } title: {
        Recorded(proposals: proposals, text: "Title")
      },
      14, 3
    )
    #expect(proposals.placed.contains { $0.width == 8 })

    #expect(
      drawn(
        Box {
          Label("Content")
        } title: {
          Block(3, 3, "t")
        },
        14, 4
      ) == "╭─ ttt ──────╮\n│·Content····│\n│············│\n╰────────────╯"
    )
  }

  @Test
  func `string title renders the same cells as a text title view`() {
    let string = drawn(Box(title: "Title") { Label("Content") }, 14, 3)
    let view = drawn(
      Box {
        Label("Content")
      } title: {
        TextRows("Title")
      },
      14, 3
    )
    #expect(string == view)
  }

  @Test
  func `title draws over a bold primary base that its own styling overrides`() {
    let plain = buffer(Box(title: "Title") { Label("Content") }, cells(14, 3))
    #expect(plain[0, 3].style.attributes.contains(.bold))
    #expect(plain[0, 3].style.foreground == environment.styleRoles[.primary].foreground)

    let own = buffer(
      Box {
        Label("Content")
      } title: {
        TextRows("Title").bold(false)
      },
      cells(14, 3)
    )
    #expect(!own[0, 3].style.attributes.contains(.bold))
  }

  @Test
  func `titled box ideal width fits the whole title`() {
    let long = Box(title: "Seventeen cells!!") { content }
    #expect(size(long, nil, nil) == cells(23, 4))
    #expect(size(Box(title: "Hi") { content }, nil, nil) == cells(12, 4))
  }

  @Test
  func `overlong title truncates with the mark before the corner`() {
    assertInlineSnapshot(
      of: drawn(Box(title: "Long title that overflows") { Label("") }, 16, 3), as: .lines
    ) {
      """
      ╭─ Long titl… ─╮
      │··············│
      ╰──────────────╯
      """
    }
  }

  @Test
  func `ascii degradation truncates the title with the ascii mark`() {
    assertInlineSnapshot(
      of: drawn(
        Box(title: "Long title that overflows") { Label("") }, 16, 3, charset: .ascii),
      as: .lines
    ) {
      """
      +- Long titl~ -+
      |··············|
      +--------------+
      """
    }
  }

  @Test
  func `title stays on one row and never wraps, whatever the height proposal`() {
    let box = Box(title: "Long title that overflows") { Label("body") }
    let tall = drawn(box, 16, 6).split(separator: "\n").map(String.init)

    #expect(tall[0] == "╭─ Long titl… ─╮")
    #expect(tall[1...].allSatisfy { !$0.contains("Long") && !$0.contains("…") })
    #expect(size(box, 16, nil)?.columns == 16)
  }

  @Test
  func `box forwards the border style to the border contract`() {
    assertInlineSnapshot(
      of: drawn(Box(title: "T", border: .heavy) { Label("c") }, 9, 3), as: .lines
    ) {
      """
      ┏━ T ━━━┓
      ┃·c·····┃
      ┗━━━━━━━┛
      """
    }
    assertInlineSnapshot(
      of: drawn(Box(border: .double) { Label("c") }, 5, 3), as: .lines
    ) {
      """
      ╔═══╗
      ║·c·║
      ╚═══╝
      """
    }
  }

  @Test
  func `child content stays inside the ring and padding and wraps at the interior width`()
  {
    #expect(size(Box { Run(12) }, 8, nil) == cells(8, 5))
    assertInlineSnapshot(of: drawn(Box { Run(12) }, 8, 5), as: .lines) {
      """
      ╭──────╮
      │·wwww·│
      │·wwww·│
      │·wwww·│
      ╰──────╯
      """
    }
    assertInlineSnapshot(of: drawn(Box { Block(20, 4, "c") }, 8, 4), as: .lines) {
      """
      ╭──────╮
      │·cccc·│
      │·cccc·│
      ╰──────╯
      """
    }
  }

  @Test
  func `one by one box paints only the corner and drops the title`() {
    #expect(drawn(Box(title: "Title") { content }, 1, 1) == "╭")
    #expect(size(Box(title: "Title") { content }, 1, 1) == cells(1, 1))
    #expect(!drawn(Box(title: "Title") { content }, 6, 3).contains("T"))
  }

  @Test
  func `a box never measures past the size it is offered, but for no width`() {
    func check<Subject: View>(_ name: String, _ box: Subject) {
      for width in 1...4 {
        for height in 0...4 {
          let measured = size(box, width, height)
          #expect(
            measured.map { $0.columns <= width && $0.rows <= height } ?? false,
            "\(name) measured \(String(describing: measured)) where \(width)x\(height) was offered"
          )
        }
      }
    }
    check("bare", Box { content })
    check("titled", Box(title: "Title") { content })
    check(
      "both titles", Box(title: "Title") { content }.trailingTitle { TextRows("More") })
    check("unpadded", Box { content }.unpadded())
  }

  @Test
  func `zero area box paints nothing`() {
    assertInlineSnapshot(
      of: drawn(Box(title: "Title") { content }.frame(width: 0, height: 0), 4, 2),
      as: .lines
    ) {
      """
      ····
      ····
      """
    }
  }

  @Test
  func `a title too narrow for a character and the mark is dropped at every width`() {
    let tops = (0...16).map { width in
      let box = Box(title: "Deployments") { Label("") }
      let top = drawn(box, width, 3).split(
        separator: "\n", omittingEmptySubsequences: false)
      return "\(width): \(top[0])"
    }
    assertInlineSnapshot(of: tops.joined(separator: "\n"), as: .lines) {
      """
      0: 
      1: ╭
      2: ╭╮
      3: ╭─╮
      4: ╭──╮
      5: ╭───╮
      6: ╭────╮
      7: ╭─────╮
      8: ╭─ D… ─╮
      9: ╭─ De… ─╮
      10: ╭─ Dep… ─╮
      11: ╭─ Depl… ─╮
      12: ╭─ Deplo… ─╮
      13: ╭─ Deploy… ─╮
      14: ╭─ Deploym… ─╮
      15: ╭─ Deployme… ─╮
      16: ╭─ Deploymen… ─╮
      """
    }
  }

  @Test
  func `a one cell title that fits whole is kept at the narrowest width`() {
    assertInlineSnapshot(
      of: drawn(Box(title: "A") { Label("") }, 7, 3), as: .lines
    ) {
      """
      ╭─ A ─╮
      │·····│
      ╰─────╯
      """
    }
  }

  @Test
  func `a trailing title docks at the corner end of the top edge`() {
    assertInlineSnapshot(
      of: drawn(
        Box(title: "Services") { Label("body") }.trailingTitle { TextRows("Refresh") },
        32, 3),
      as: .lines
    ) {
      """
      ╭─ Services ───────── Refresh ─╮
      │·body·························│
      ╰──────────────────────────────╯
      """
    }
  }

  @Test
  func `a trailing title is dropped first when the top edge is narrow`() {
    let tops = (0...20).map { width in
      let box = Box(title: "Deploy") { Label("") }.trailingTitle { TextRows("r") }
      let top = drawn(box, width, 3).split(
        separator: "\n", omittingEmptySubsequences: false)
      return "\(width) |\(top.first ?? "")|"
    }
    assertInlineSnapshot(of: tops.joined(separator: "\n"), as: .lines) {
      """
      0 ||
      1 |╭|
      2 |╭╮|
      3 |╭─╮|
      4 |╭──╮|
      5 |╭───╮|
      6 |╭────╮|
      7 |╭─────╮|
      8 |╭─ D… ─╮|
      9 |╭─ De… ─╮|
      10 |╭─ Dep… ─╮|
      11 |╭─ Depl… ─╮|
      12 |╭─ Deploy ─╮|
      13 |╭─ Deploy ──╮|
      14 |╭─ Deploy ───╮|
      15 |╭─ Deploy ────╮|
      16 |╭─ Deploy ─ r ─╮|
      17 |╭─ Deploy ── r ─╮|
      18 |╭─ Deploy ─── r ─╮|
      19 |╭─ Deploy ──── r ─╮|
      20 |╭─ Deploy ───── r ─╮|
      """
    }
  }

  @Test
  func `a trailing title alone keeps the ring unbroken at its leading end`() {
    assertInlineSnapshot(
      of: drawn(Box { Label("") }.trailingTitle { TextRows("More") }, 14, 3), as: .lines
    ) {
      """
      ╭───── More ─╮
      │············│
      ╰────────────╯
      """
    }
  }

  @Test
  func `a box grows to fit both titles and the rule cell between them`() {
    let box = Box(title: "Deploys") { Label("") }.trailingTitle { TextRows("More") }
    #expect(size(box, nil, nil) == cells(20, 3))
    #expect(size(box, 18, nil) == cells(13, 3))
  }

  @Test
  func `a trailing title keeps the surrounding style where the leading title is bold`() {
    let grid = buffer(
      Box(title: "Lead") { Label("") }.trailingTitle { TextRows("End") }, cells(20, 3))
    #expect(grid[0, 3].style.attributes.contains(.bold))
    #expect(!grid[0, 14].style.attributes.contains(.bold))
  }

  @Test
  func `an unpadded box starts its content beside the ring and keeps its title`() {
    assertInlineSnapshot(
      of: drawn(Box(title: "Inset") { Label("flush body") }.unpadded(), 14, 3),
      as: .lines
    ) {
      """
      ╭─ Inset ────╮
      │flush body··│
      ╰────────────╯
      """
    }
    #expect(
      size(Box(title: "I") { Label("flush body") }.unpadded(), nil, nil) == cells(12, 3))
  }

  @Test
  func `a focused box draws a heavy ring in the focus role`() {
    let grid = buffer(Box(title: "Card") { Label("x") }.focused(), cells(12, 3))
    #expect(grid[0, 0].content == .grapheme("┏"))
    #expect(grid[1, 0].content == .grapheme("┃"))
    #expect(
      grid[0, 0].style == environment.defaultStyle.merging(environment.styleRoles[.focus])
    )
    #expect(
      grid[0, 0].style
        != buffer(Box(title: "Card") { Label("x") }, cells(12, 3))[0, 0].style)
  }

  @Test
  func `a box ring takes the style it is given, and a focused ring keeps the focus role`()
  {
    let accent = environment.styleRoles[.accent]
    let styled = buffer(Box(title: "Card") { Label("x") }.ringStyle(accent), cells(12, 3))
    #expect(styled[0, 0].style == environment.defaultStyle.merging(accent))
    #expect(
      styled[0, 0].style
        != buffer(Box(title: "Card") { Label("x") }, cells(12, 3))[0, 0].style)
    let focused = buffer(
      Box(title: "Card") { Label("x") }.ringStyle(accent).focused(), cells(12, 3))
    #expect(
      focused[0, 0].style
        == environment.defaultStyle.merging(environment.styleRoles[.focus]))
  }

  @Test
  func `a focused heavy box keeps its set and takes the focus role`() {
    let grid = buffer(Box(border: .double) { Label("x") }.focused(), cells(12, 3))
    #expect(grid[0, 0].content == .grapheme("╔"))
    #expect(
      grid[0, 0].style == environment.defaultStyle.merging(environment.styleRoles[.focus])
    )
  }

  @Test
  func `ascii charset renders the ascii ring`() {
    assertInlineSnapshot(
      of: drawn(Box(title: "Title") { Label("Content") }, 14, 3, charset: .ascii),
      as: .lines
    ) {
      """
      +- Title ----+
      |·Content····|
      +------------+
      """
    }
  }
}

// MARK: Background

@Suite
@MainActor
struct BackgroundTests {
  private var primary: some View { Pip(4, 2, "p") }

  @Test
  func `background reports the primary child ideal and never grows with its layer`() {
    let view = primary.background { Block(9, 4, "b") }

    #expect(size(view, nil, nil) == cells(4, 2))
    #expect(size(view, 4, 2) == cells(4, 2))
    #expect(size(view, 2, 1) == cells(4, 2))
    #expect(size(view, 8, 6) == cells(4, 2))
  }

  @Test
  func `background proposes the parent's proposal to the primary child alone`() {
    #expect(size(Run(12).background { Block(9, 9, "b") }, 6, nil) == cells(6, 2))
    #expect(size(Run(12).background { Block(9, 9, "b") }, 4, nil) == cells(4, 3))
  }

  @Test
  func `background stacks several primary children and sizes by the stack`() {
    let view = Background {
      Block(6, 3, "b")
    } content: {
      Pip(1, 1, "A")
      Pip(4, 1, "B")
    }
    #expect(size(view, nil, nil) == cells(4, 2))
    assertInlineSnapshot(of: drawn(view, 6, 3), as: .lines) {
      """
      Abbb··
      Bbbb··
      ······
      """
    }
  }

  @Test
  func `background clips an oversized layer to the primary's final bounds`() {
    assertInlineSnapshot(
      of: drawn(primary.background { Block(9, 4, "b") }.frame(width: 7, height: 3), 7, 3),
      as: .lines
    ) {
      """
      pbbb···
      bbbb···
      ·······
      """
    }
  }

  @Test
  func `background paints before the primary and leaves sparse cells untouched`() {
    assertInlineSnapshot(
      of: drawn(Pip(4, 2, "p").background { Pip(4, 2, "b") }, 4, 2), as: .lines
    ) {
      """
      p···
      ····
      """
    }
    assertInlineSnapshot(
      of: drawn(Pip(4, 2, "p").background { Block(4, 2, "b") }, 4, 2), as: .lines
    ) {
      """
      pbbb
      bbbb
      """
    }
  }

  @Test
  func `background aligns its layer in the primary bounds without moving the primary`() {
    assertInlineSnapshot(
      of: drawn(
        Pip(4, 2, "p").background(alignment: .bottomTrailing) { Block(2, 1, "b") }, 4, 2),
      as: .lines
    ) {
      """
      p···
      ··bb
      """
    }
  }

  @Test
  func `background paints the primary over the background in one by one bounds`() {
    assertInlineSnapshot(
      of: drawn(Pip(1, 1, "p").background { Block(1, 1, "b") }, 1, 1), as: .lines
    ) {
      """
      p
      """
    }
  }

  @Test
  func `background paints nothing when the primary has zero area`() {
    assertInlineSnapshot(
      of: drawn(Pip(0, 0, "p").background { Block(3, 2, "b") }, 3, 2), as: .lines
    ) {
      """
      ···
      ···
      """
    }
    #expect(size(Pip(0, 0, "p").background { Block(3, 2, "b") }, nil, nil) == cells(0, 0))
  }

  @Test
  func `a background color fills the padding and leaves the cells around the view`() {
    let view = TextRows("hi").padding(1).background(.ansi(.blue))
    let grid = buffer(view, cells(5, 4))

    #expect(size(view, nil, nil) == cells(4, 3))
    for row in 0..<4 {
      for column in 0..<5 {
        let isInside = row < 3 && column < 4
        let fill = isInside ? Color.ansi(.blue) : .default
        #expect(grid[row, column].style.background == fill)
      }
    }
    #expect(grid[1, 1].content == .grapheme("h"))
  }

  @Test
  func `the background color nearest to a view wins`() {
    let grid = buffer(
      TextRows("hi").background(.ansi(.red)).padding(1).background(.ansi(.blue)),
      cells(4, 3))

    #expect(grid[1, 1].style.background == .ansi(.red))
    #expect(grid[0, 0].style.background == .ansi(.blue))
  }

  @Test
  func `a role fill paints its region and the text over it inherits the fill`() {
    let fill = RoleFill.faint(.error)
    let style = environment.defaultStyle.merging(fill.style(in: environment.styleRoles))
    let grid = buffer(
      TextRows("hi").frame(width: 4, height: 2).background(fill), cells(5, 3))

    for row in 0..<2 {
      for column in 0..<4 {
        #expect(grid[row, column].style == style)
      }
    }
    #expect(grid[0, 4].style == Style())
    #expect(grid[2, 0].style == Style())
    #expect(grid[0, 0].content == .grapheme("h"))
  }

  @Test
  func `a role fill resolves per colour tier from the environment roles`() {
    var monochrome = EnvironmentValues()
    monochrome.styleRoles = StyleRoles(TerminalColorInputs(depth: .noColor))
    let graph = ViewGraph(
      root: {
        TextRows("hi").frame(width: 4, height: 1).background(RoleFill.solid(.accent))
      },
      size: cells(4, 1),
      environment: monochrome
    )
    graph.layoutIfNeeded()
    var grid = Buffer(size: cells(4, 1))
    var cursor: TerminalPosition?
    withUnsafeMutablePointer(to: &grid) { storage in
      withUnsafeMutablePointer(to: &cursor) { cursorStorage in
        graph.render(into: Frame(buffer: storage, cursorPosition: cursorStorage))
      }
    }

    #expect(grid[0, 0].style.attributes.contains(.reverse))
    #expect(grid[0, 1].style.attributes.contains(.reverse))
    #expect(grid[0, 3].style.attributes.contains(.reverse))
  }
}

// MARK: Overlay

@Suite
@MainActor
struct OverlayTests {
  private var primary: some View { Label("BASE") }

  @Test
  func `overlay reports the primary child size at every proposal`() {
    let view = primary.overlay { Label("BADGE") }

    #expect(size(view, nil, nil) == cells(4, 1))
    #expect(size(view, 4, 1) == cells(4, 1))
    #expect(size(view, 2, 1) == cells(4, 1))
    #expect(size(view, 80, 24) == cells(4, 1))
  }

  @Test
  func `overlay proposes the parent's proposal to the primary child alone`() {
    #expect(size(Run(12).overlay { Block(9, 9, "o") }, 6, nil) == cells(6, 2))
    #expect(size(Run(12).overlay { Block(9, 9, "o") }, 4, nil) == cells(4, 3))
  }

  @Test
  func `overlay defaults its layer to the top leading primary region`() {
    assertInlineSnapshot(of: drawn(primary.overlay { Label("##") }, 4, 1), as: .lines) {
      """
      ##SE
      """
    }
  }

  @Test
  func `overlay applies explicit top trailing alignment without resizing`() {
    assertInlineSnapshot(
      of: drawn(primary.overlay(alignment: .topTrailing) { Label("##") }, 4, 1),
      as: .lines
    ) {
      """
      BA##
      """
    }
    #expect(
      size(primary.overlay(alignment: .topTrailing) { Label("##") }, nil, nil)
        == cells(4, 1))
  }

  @Test
  func `overlay clips an oversized layer to the primary bounds`() {
    assertInlineSnapshot(
      of: drawn(primary.overlay { Label("BADGE!") }.frame(width: 8, height: 1), 8, 1),
      as: .lines
    ) {
      """
      BADG····
      """
    }
  }

  @Test
  func `overlay paints after the primary and leaves revealed cells as they were`() {
    assertInlineSnapshot(
      of: drawn(
        Block(4, 2, "p").overlay(alignment: .topTrailing) { Pip(2, 1, "o") }, 4, 2),
      as: .lines
    ) {
      """
      ppop
      pppp
      """
    }
  }

  @Test
  func `overlay paints nothing when its primary bounds have zero area`() {
    assertInlineSnapshot(
      of: drawn(Pip(0, 0, "p").overlay { Block(3, 2, "o") }, 3, 2), as: .lines
    ) {
      """
      ···
      ···
      """
    }
  }
}

private struct DisjointClipLayout: Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 1, rows: proposal.height ?? 1)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews.first?.place(
      at: bounds.origin,
      proposal: ProposedSize(width: 1, height: 1),
      clip: Rect(
        column: bounds.origin.column + bounds.size.columns + 1,
        row: bounds.origin.row,
        columns: 1,
        rows: 1
      )
    )
  }
}

@Test
func `explicit child clip disjoint from its parent produces an empty clip`() throws {
  let graph = ViewGraph(
    root: {
      DisjointClipLayout {
        TextRows("X")
      }
    },
    size: TerminalSize(columns: 1, rows: 1))
  graph.layoutIfNeeded()

  let child = graph.diagnostics.nodes.first {
    $0.viewType == String(reflecting: TextRows.self)
  }
  #expect(try #require(child).clip.isEmpty)
}
