import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// Objects and lists have a chevron, and a string longer than ten characters takes its key's
/// line and one line for every ten characters. Nothing else does.
private func fit(_ tree: JSONTree) -> JSONState.Fit {
  { value in
    switch tree.nodes[value].value {
    case .array, .object:
      1
    case .string(let string):
      string.count > 10 ? 1 + (string.count + 9) / 10 : nil
    case .bool, .null, .number:
      nil
    }
  }
}

/// A state, and the text it shows as its program holds it.
private struct Reader {
  var state = JSONState()
  var open: Int
  var height: Int?

  var tree: JSONTree { state.tree ?? JSONTree(.null) }
  var cursor: String { tree.path(of: state.cursor).description }

  /// One line of text for each line, with the cursor's mark.
  var drawn: String {
    let lines = state.lines
    return lines.indices.map { line in
      let index = lines[line]
      let node = tree.nodes[index]
      let indent = String(repeating: "  ", count: state.level(of: index))
      guard line == 0 || lines[line - 1] != index else {
        return "  \(indent)  ┊"
      }
      let key =
        switch node.key {
        case .index(let index): "\(index) "
        case .name(let name): "\(name) "
        case nil: ""
        }
      let (value, folds) =
        switch node.value {
        case .array: ("[\(node.childCount)]", node.childCount > 0)
        case .bool(let bool): ("\(bool)", false)
        case .null: ("null", false)
        case .number(let number): (number, false)
        case .object: ("{\(node.childCount)}", node.childCount > 0)
        case .string(let string): (JSONTree.quoted(string), string.count > 10)
        }
      let chevron = !folds ? " " : state.unfolded.contains(index) ? "▾" : "▸"
      return "\(index == state.cursor ? "▌" : " ") \(indent)\(chevron) \(key)\(value)"
    }
    .joined(separator: "\n")
  }

  init(_ text: String, open: Int = 0, height: Int? = nil) {
    self.open = open
    self.height = height
    read(text)
  }

  mutating func read(_ text: String) {
    let content = Result { () throws(JSONTree.Failure) in try JSONTree(text: text) }
    let tree = (try? content.get()) ?? self.tree
    state.update(content, open: open, width: 40, height: height) { fit(tree)($0) }
  }

  /// The value at `path`.
  func value(_ path: String) -> Int {
    tree.nodes.indices.first { tree.path(of: $0).description == path } ?? -1
  }

  mutating func down() -> Bool { state.moveDown() }
  mutating func up() -> Bool { state.moveUp() }
  mutating func right() -> Bool { state.right(fit: fit(tree)) }
  mutating func left() -> Bool { state.left(fit: fit(tree)) }
  mutating func toggle() -> Bool { state.toggle(fit: fit(tree)) }

  mutating func pressChevron(_ path: String) -> Bool {
    state.pressChevron(value(path), fit: fit(tree))
  }

  mutating func doublePress(_ path: String) -> Bool {
    state.doublePress(value(path), fit: fit(tree))
  }
}

private let voyage = """
  {"ship": "Petrel", "crew": [{"name": "Ada", "log": "calm all the way"}, {}], "lit": true}
  """

/// Ten numbers, one to a line.
private let ten = "[0, 1, 2, 3, 4, 5, 6, 7, 8, 9]"

/// A string of forty characters, five lines unfolded.
private let long = "\"0123456789012345678901234567890123456789\""

// MARK: - Rows

@Test func `the outermost value has no row and its entries start folded`() {
  let reader = Reader(voyage)

  #expect(
    reader.drawn == """
      ▌   ship "Petrel"
        ▸ crew [2]
          lit true
      """)
}

@Test func `open unfolds that many levels and no string`() {
  #expect(
    Reader(voyage, open: 1).drawn == """
      ▌   ship "Petrel"
        ▾ crew [2]
          ▸ 0 {2}
            1 {0}
          lit true
      """)
  #expect(
    Reader(voyage, open: 2).drawn == """
      ▌   ship "Petrel"
        ▾ crew [2]
          ▾ 0 {2}
              name "Ada"
            ▸ log "calm all the way"
            1 {0}
          lit true
      """)
}

@Test(arguments: ["{}", "[]"])
func `an empty outermost value is one row that takes the cursor and does not fold`(
  text: String
) {
  var reader = Reader(text, open: 2)

  #expect(reader.state.lines == [0])
  #expect(reader.cursor == ".")
  #expect(reader.toggle() == false)
  #expect(reader.right() == false)
  #expect(reader.left() == false)
  #expect(reader.down() == false)
  #expect(reader.state.copyText() == text)
}

@Test func `a lone scalar is one row without a key that no key moves`() {
  var reader = Reader("1.50")

  #expect(reader.drawn == "▌   1.50")
  let consumed = [
    reader.down(), reader.up(), reader.left(), reader.right(), reader.toggle(),
    reader.state.moveToFirst(), reader.state.moveToLast(), reader.state.pageDown(),
  ]
  #expect(!consumed.contains(true))
}

@Test func `both entries of a key written twice have rows and the cursor passes them`() {
  var reader = Reader(#"{"k": 1, "k": 2, "z": 3}"#)

  _ = reader.down()
  #expect(
    reader.drawn == """
          k 1
      ▌   k 2
          z 3
      """)
  _ = reader.down()
  #expect(reader.cursor == ".z")
}

// MARK: - Key table

@Test
func `down and up on a string taller than the view move the rows and not the cursor`() {
  var reader = Reader(#"{"a": 1, "log": \#(long), "z": 2}"#, height: 3)
  _ = reader.down()
  _ = reader.toggle()
  #expect(reader.state.lines.count == 7)
  #expect(reader.state.offset == 0)

  for offset in 1...3 {
    #expect(reader.down() == true)
    #expect(reader.state.offset == offset)
    #expect(reader.cursor == ".log")
  }
  #expect(reader.up() == true)
  #expect(reader.state.offset == 2)
  #expect(reader.cursor == ".log")

  _ = reader.down()
  #expect(reader.down() == true)
  #expect(reader.cursor == ".z")
  #expect(reader.state.offset == 4)
  // Back onto the string from below, it shows from its first line.
  #expect(reader.up() == true)
  #expect(reader.cursor == ".log")
  #expect(reader.state.offset == 1)
  #expect(reader.up() == true)
  #expect(reader.cursor == ".a")
}

@Test func `down at the end of a tall last string goes to the views around`() {
  var reader = Reader(#"{"log": \#(long)}"#, height: 3)
  _ = reader.toggle()
  _ = reader.down()
  _ = reader.down()
  #expect(reader.state.offset == 2)

  #expect(reader.down() == false)
  #expect(reader.state.offset == 2)
}

@Test func `down, up, Home and End move the cursor and bring it into view`() {
  var reader = Reader(ten, height: 4)

  #expect(reader.state.moveToLast() == true)
  #expect(reader.cursor == ".[9]")
  #expect(reader.state.offset == 6)
  #expect(reader.up() == true)
  #expect(reader.cursor == ".[8]")
  #expect(reader.state.moveToFirst() == true)
  #expect(reader.cursor == ".[0]")
  #expect(reader.state.offset == 0)
  #expect(reader.down() == true)
  #expect(reader.cursor == ".[1]")
}

@Test func `a key with no value that way is not consumed`() {
  var reader = Reader(ten, height: 4)

  #expect(reader.up() == false)
  #expect(reader.state.moveToFirst() == false)
  _ = reader.state.moveToLast()
  #expect(reader.down() == false)
  #expect(reader.state.moveToLast() == false)
}

@Test func `a key with no value that way brings back a cursor the wheel left`() {
  var reader = Reader(ten, height: 4)

  _ = reader.state.wheel(isDown: true)
  #expect(reader.up() == true)
  #expect(reader.state.offset == 0)
  _ = reader.state.moveToLast()
  _ = reader.state.wheel(isDown: false)
  #expect(reader.state.moveToLast() == true)
  #expect(reader.state.offset == 6)
  _ = reader.state.wheel(isDown: false)
  #expect(reader.down() == true)
  #expect(reader.state.offset == 6)
}

@Test func `a page moves the cursor a view of rows less one and the rows as many`() {
  var reader = Reader(ten, height: 4)

  #expect(reader.state.pageDown() == true)
  #expect(reader.cursor == ".[3]")
  #expect(reader.state.offset == 3)
  _ = reader.state.pageDown()
  #expect(reader.state.pageDown() == true)
  #expect(reader.cursor == ".[9]")
  #expect(reader.state.offset == 6)
  #expect(reader.state.pageDown() == false)
  #expect(reader.state.pageUp() == true)
  #expect(reader.cursor == ".[6]")
  #expect(reader.state.offset == 3)
}

@Test func `a page is not consumed while every row is in sight`() {
  var reader = Reader(ten, height: 10)

  #expect(reader.state.pageDown() == false)
  #expect(reader.state.pageUp() == false)
  #expect(reader.cursor == ".[0]")
}

@Test func `a page reads through a string taller than the view before leaving it`() {
  var reader = Reader(
    #"{"log": "01234567890123456789012345678901234567890123456789", "z": 2}"#, height: 3)
  _ = reader.toggle()

  #expect(reader.state.pageDown() == true)
  #expect(reader.state.offset == 2)
  #expect(reader.cursor == ".log")
  #expect(reader.state.pageDown() == true)
  #expect(reader.state.pageDown() == true)
  #expect(reader.cursor == ".z")
}

@Test func `right unfolds a folded value, then goes to its first entry`() {
  var reader = Reader(voyage)
  _ = reader.down()

  #expect(reader.right() == true)
  #expect(reader.cursor == ".crew")
  #expect(reader.state.lines.count == 5)
  #expect(reader.right() == true)
  #expect(reader.cursor == ".crew[0]")
}

@Test func `right does nothing on an unfolded string or a value with no chevron`() {
  var reader = Reader(voyage)
  #expect(reader.right() == false)

  reader = Reader(#"{"log": \#(long)}"#)
  #expect(reader.right() == true)
  #expect(reader.right() == false)
}

@Test func `left folds an unfolded value and else goes to the value that holds this one`()
{
  var reader = Reader(voyage, open: 2)
  _ = reader.state.press(reader.value(".crew[0].name"))

  #expect(reader.left() == true)
  #expect(reader.cursor == ".crew[0]")
  #expect(reader.left() == true)
  #expect(reader.state.lines.count == 5)
  #expect(reader.cursor == ".crew[0]")
  #expect(reader.left() == true)
  #expect(reader.cursor == ".crew")
}

@Test func `left on a folded or scalar entry of the outermost value is not consumed`() {
  var reader = Reader(voyage)

  #expect(reader.left() == false)
  _ = reader.down()
  #expect(reader.left() == false)
  #expect(reader.cursor == ".crew")
}

@Test func `Enter folds and unfolds a row with a chevron and no other`() {
  var reader = Reader(voyage)
  #expect(reader.toggle() == false)
  _ = reader.down()

  #expect(reader.toggle() == true)
  #expect(reader.state.lines.count == 5)
  #expect(reader.toggle() == true)
  #expect(reader.state.lines.count == 3)
}

@Test func `unfolding a string at the foot of the view shows all of it`() {
  var reader = Reader(#"[0, 1, 2, 3, 4, 5, \#(long), 7]"#, height: 7)
  _ = reader.state.press(reader.value(".[6]"))

  _ = reader.toggle()

  #expect(reader.state.offset == 4)
}

// MARK: - Mouse table

@Test func `a click brings the cursor and leaves the rows`() {
  var reader = Reader(ten, height: 4)
  _ = reader.state.wheel(isDown: true)

  #expect(reader.state.press(reader.value(".[5]")) == true)
  #expect(reader.cursor == ".[5]")
  #expect(reader.state.offset == 3)
}

@Test func `a click on a chevron folds and unfolds and the cursor stays`() {
  var reader = Reader(voyage)

  #expect(reader.pressChevron(".crew") == true)
  #expect(reader.state.lines.count == 5)
  #expect(reader.cursor == ".ship")
  #expect(reader.pressChevron(".crew") == true)
  #expect(reader.state.lines.count == 3)
  #expect(reader.pressChevron(".ship") == false)
}

@Test func `a chevron that folds the cursor away brings the cursor to it`() {
  var reader = Reader(voyage, open: 2)
  _ = reader.state.press(reader.value(".crew[0].log"))

  #expect(reader.pressChevron(".crew") == true)

  #expect(reader.cursor == ".crew")
}

@Test func `a double click brings the cursor and folds a row with a chevron`() {
  var reader = Reader(voyage)

  #expect(reader.doublePress(".crew") == true)
  #expect(reader.cursor == ".crew")
  #expect(reader.state.lines.count == 5)
  #expect(reader.doublePress(".lit") == false)
  #expect(reader.cursor == ".lit")
}

@Test func `the wheel moves the rows three and leaves the cursor, until no row is left`()
{
  var reader = Reader(ten, height: 4)

  #expect(reader.state.wheel(isDown: false) == false)
  #expect(reader.state.wheel(isDown: true) == true)
  #expect(reader.state.offset == 3)
  #expect(reader.state.wheel(isDown: true) == true)
  #expect(reader.state.wheel(isDown: true) == false)
  #expect(reader.state.offset == 6)
  #expect(reader.cursor == ".[0]")
}

@Test func `a view that takes every row neither pages nor scrolls`() {
  var reader = Reader(ten)

  #expect(reader.state.wheel(isDown: true) == false)
  #expect(reader.state.pageDown() == false)
  #expect(reader.state.moveToLast() == true)
  #expect(reader.state.offset == 0)
}

// MARK: - Copying

@Test func `a copy holds the text of a string and anything else as JSON on one line`() {
  let value = #"{"n": 1.50, "s": "a\nb", "l": [[1], {}, null], "e": [], "b": false}"#
  var reader = Reader(#"{"all": \#(value)}"#, open: 2)
  #expect(reader.state.copyText() == value)

  _ = reader.state.press(reader.value(".all.s"))
  #expect(reader.state.copyText() == "a\nb")
}

// MARK: - New content and changed props

@Test func `a new value keeps by path what was unfolded, also inside a folded one`() {
  var reader = Reader(#"{"a": {"x": 1}, "b": {"y": {"z": 1}}}"#)
  _ = reader.pressChevron(".b")
  _ = reader.pressChevron(".b.y")
  _ = reader.pressChevron(".b")

  reader.read(#"{"new": {"n": 1}, "a": {"x": 2}, "b": {"y": {"z": 3}}}"#)
  #expect(reader.state.lines.count == 3)
  _ = reader.pressChevron(".b")

  #expect(
    reader.drawn == """
        ▸ new {1}
      ▌ ▸ a {1}
        ▾ b {1}
          ▾ y {1}
              z 3
      """)
}

@Test func `a folded value stays folded in a new value and new ones start from open`() {
  var reader = Reader(#"{"a": {"x": 1}, "b": {"x": 1}}"#, open: 1)
  _ = reader.toggle()

  reader.read(#"{"a": {"x": 1}, "b": {"x": 1}, "c": {"x": 1}}"#)

  #expect(
    reader.drawn == """
      ▌ ▸ a {1}
        ▾ b {1}
            x 1
        ▾ c {1}
            x 1
      """)
}

@Test func `a changed open starts the folds over`() {
  var reader = Reader(voyage)
  _ = reader.pressChevron(".crew")
  _ = reader.pressChevron(".crew[0]")

  reader.open = 1
  reader.read(voyage)
  #expect(reader.state.lines.count == 5)

  reader.open = 0
  reader.read(voyage)
  #expect(reader.state.lines.count == 3)
}

@Test func `a changed open that folds the cursor away brings it to the row above`() {
  var reader = Reader(voyage, open: 2)
  _ = reader.state.press(reader.value(".crew[0].name"))

  reader.open = 0
  reader.read(voyage)

  #expect(reader.cursor == ".crew")
}

@Test func `a cursor whose value is gone goes to the nearest row above that still shows`()
{
  var reader = Reader(#"{"a": 1, "b": {"c": 2, "d": 3}, "e": 4}"#, open: 1)
  _ = reader.state.press(reader.value(".b.d"))

  reader.read(#"{"a": 1, "b": {"c": 2}, "e": 4}"#)
  #expect(reader.cursor == ".b.c")

  reader.read(#"{"a": 1, "e": 4}"#)
  #expect(reader.cursor == ".a")

  reader.read(#"{"x": 1, "y": 2}"#)
  #expect(reader.cursor == ".x")
}

@Test func `a list that loses elements above the cursor keeps the cursor by path`() {
  var reader = Reader(#"{"items": ["a", "b", "c", "d", "e"]}"#, open: 1)
  _ = reader.state.press(reader.value(".items[2]"))

  reader.read(#"{"items": ["c", "d", "e"]}"#)
  #expect(reader.cursor == ".items[2]")
  #expect(reader.state.copyText() == "e")

  reader.read(#"{"items": ["e"]}"#)
  #expect(reader.cursor == ".items[0]")
}

@Test func `the same value keeps the second entry of a key, a new one means the first`() {
  var reader = Reader(#"{"k": 1, "k": 2}"#)
  _ = reader.down()

  reader.read(#"{"k": 1, "k": 2}"#)
  #expect(reader.state.copyText() == "2")

  reader.read(#"{"k": 1, "k": 2, "z": 3}"#)
  #expect(reader.state.copyText() == "1")
}

@Test func `a text that is not JSON shows no rows and the next one keeps the folds`() {
  var reader = Reader(voyage)
  _ = reader.down()
  _ = reader.toggle()

  reader.read("{\"ship\": \"Petrel\",\n \"crew\": [")

  #expect(reader.state.failure?.reason == .unfinished)
  #expect(reader.state.failure?.line == 2)
  #expect(reader.state.lines.isEmpty)
  #expect(reader.state.copyText() == nil)
  let consumed = [
    reader.down(), reader.up(), reader.left(), reader.right(), reader.toggle(),
    reader.state.moveToFirst(), reader.state.moveToLast(), reader.state.pageDown(),
    reader.state.wheel(isDown: true), reader.state.press(0),
  ]
  #expect(!consumed.contains(true))

  reader.read(voyage)
  #expect(reader.state.failure == nil)
  #expect(reader.cursor == ".crew")
  #expect(reader.state.lines.count == 5)
}

@Test func `a value that comes to stand whole loses its chevron and stays unfolded`() {
  let tree = JSONTree(["tags": ["a", "b"]])
  let narrow = fit(tree)
  let wide: JSONState.Fit = { _ in nil }
  var state = JSONState()
  state.update(.success(tree), open: 0, width: 10, height: nil, fit: narrow)
  _ = state.right(fit: narrow)
  _ = state.right(fit: narrow)
  #expect(state.lines == [1, 2, 3])

  state.update(.success(tree), open: 0, width: 80, height: nil, fit: wide)
  #expect(state.lines == [1])
  #expect(state.cursor == 1)
  #expect(state.toggle(fit: wide) == false)
  #expect(state.right(fit: wide) == false)

  state.update(.success(tree), open: 0, width: 10, height: nil, fit: narrow)
  #expect(state.lines == [1, 2, 3])
}

@Test func `a new height shows the cursor unless the wheel moved the rows away from it`()
{
  var reader = Reader(ten)
  _ = reader.state.moveToLast()
  reader.height = 4
  reader.read(ten)
  #expect(reader.state.offset == 6)

  _ = reader.state.wheel(isDown: false)
  _ = reader.state.wheel(isDown: false)
  reader.height = 3
  reader.read(ten)
  #expect(reader.state.offset == 0)
  #expect(reader.cursor == ".[9]")
}

@Test func `an unchanged update leaves a row a click left half in view`() {
  let text = #"[0, 1, 2, \#(long)]"#
  var reader = Reader(text, height: 6)
  _ = reader.pressChevron(".[3]")
  _ = reader.state.press(reader.value(".[3]"))

  reader.read(text)

  #expect(reader.state.offset == 0)
}

// MARK: - Work

@Test func `a key press among 100,000 values lays only the rows it folds or unfolds`()
  throws
{
  let text = "[" + (0..<50_000).map { "[\($0)]" }.joined(separator: ",") + "]"
  let tree = try JSONTree(text: text)
  var asked = 0
  let fit: JSONState.Fit = { _ in
    asked += 1
    return 1
  }
  var state = JSONState()
  state.update(.success(tree), open: 2, width: 80, height: 20, fit: fit)
  #expect(tree.nodes.count == 100_001)
  #expect(state.lines.count == 100_000)
  #expect(asked == 50_000)
  asked = 0

  state.update(.success(tree), open: 2, width: 80, height: 20, fit: fit)
  _ = state.moveDown()
  _ = state.moveToLast()
  _ = state.moveUp()
  _ = state.pageUp()
  _ = state.pageDown()
  _ = state.moveToFirst()
  _ = state.wheel(isDown: true)
  #expect(asked == 0)

  _ = state.toggle(fit: fit)
  #expect(state.lines.count == 99_999)
  _ = state.toggle(fit: fit)
  _ = state.right(fit: fit)
  _ = state.left(fit: fit)
  _ = state.pressChevron(1, fit: fit)
  _ = state.pressChevron(1, fit: fit)
  #expect(state.lines.count == 100_000)
  #expect(asked <= 8)
}
