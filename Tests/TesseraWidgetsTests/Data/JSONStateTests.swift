import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// Objects and lists have a chevron, and a string longer than ten characters takes its key's
/// line and one line for every ten characters. Nothing else does.
private func fit(_ tree: JSONTree) -> JSONState.Fit {
  { value in
    switch tree.nodes[value].value {
    case .array, .object: tree.nodes[value].childCount > 0 ? 1 : nil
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
  /// What the cursor's value is.
  var held: JSONTree.Value { tree.nodes[state.cursor].value }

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

  mutating func pressFold(_ path: String) -> Bool {
    state.pressFold(value(path), fit: fit(tree))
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
  // Back onto the string from below, its end is in view and it reads upward.
  for offset in [4, 3, 2, 1] {
    #expect(reader.up() == true)
    #expect(reader.state.offset == offset)
    #expect(reader.cursor == ".log")
  }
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

@Test
func `a press that folds brings the cursor to its row, with a chevron or not`() {
  var reader = Reader(voyage)
  #expect(reader.pressFold(".crew") == true)
  #expect(reader.cursor == ".crew")
  #expect(reader.state.lines.count == 5)
  #expect(reader.pressFold(".crew") == true)
  #expect(reader.state.lines.count == 3)
  #expect(reader.pressFold(".lit") == false)
  #expect(reader.cursor == ".lit")
}

@Test
func `a chevron click comes to its row, so a new value keeps the list it opened in view`()
{
  let list = "[" + (0..<20).map(String.init).joined(separator: ", ") + "]"
  var reader = Reader("[\(list), 1, 2, 3, 4, 5, 6]", height: 5)
  _ = reader.state.press(reader.value(".[3]"))

  _ = reader.pressFold(".[0]")
  reader.read("[\(list), 1, 2, 3, 4, 5, 6, 7]")

  #expect(reader.cursor == ".[0]")
  #expect(reader.state.offset == 0)
}

@Test
func `a press that folds leaves no blank lines under the rows`() {
  var reader = Reader("[0, 1, 2, 3, [5, 6]]", open: 1, height: 4)
  _ = reader.state.moveToLast()
  #expect(reader.state.offset == 3)

  _ = reader.pressFold(".[4]")

  #expect(reader.state.offset == 1)
}

@Test
func `a press that folds a value read into shows the row it came to`() {
  var reader = Reader("[\(long), 1, 2, 3, 4, 5, 6, 7, 8]", height: 3)
  _ = reader.toggle()
  _ = reader.down()
  _ = reader.down()
  #expect(reader.state.offset == 2)

  _ = reader.pressFold(".[0]")

  #expect(reader.state.offset == 0)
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

// MARK: - New content and changed props

@Test func `a new value keeps by path what was unfolded, also inside a folded one`() {
  var reader = Reader(#"{"a": {"x": 1}, "b": {"y": {"z": 1}}}"#)
  _ = reader.pressFold(".b")
  _ = reader.pressFold(".b.y")
  _ = reader.pressFold(".b")

  reader.read(#"{"new": {"n": 1}, "a": {"x": 2}, "b": {"y": {"z": 3}}}"#)
  #expect(reader.state.lines.count == 3)
  _ = reader.pressFold(".b")

  #expect(
    reader.drawn == """
        ▸ new {1}
        ▸ a {1}
      ▌ ▾ b {1}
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
  _ = reader.pressFold(".crew")
  _ = reader.pressFold(".crew[0]")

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
  #expect(reader.held == .string("e"))

  reader.read(#"{"items": ["e"]}"#)
  #expect(reader.cursor == ".items[0]")
}

@Test func `the same value keeps the second entry of a key, a new one means the first`() {
  var reader = Reader(#"{"k": 1, "k": 2}"#)
  _ = reader.down()

  reader.read(#"{"k": 1, "k": 2}"#)
  #expect(reader.held == .number("2"))

  reader.read(#"{"k": 1, "k": 2, "z": 3}"#)
  #expect(reader.held == .number("1"))
}

@Test func `a text that is not JSON shows no rows and the next one keeps the folds`() {
  var reader = Reader(voyage)
  _ = reader.down()
  _ = reader.toggle()

  reader.read("{\"ship\": \"Petrel\",\n \"crew\": [")

  #expect(reader.state.failure?.reason == .unfinished)
  #expect(reader.state.failure?.line == 2)
  #expect(reader.state.lines.isEmpty)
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
  _ = reader.pressFold(".[3]")
  _ = reader.state.press(reader.value(".[3]"))

  reader.read(text)

  #expect(reader.state.offset == 0)
}

// MARK: - Chevrons

@Test
func `an empty object under a key too long for its row unfolds`() throws {
  let tree = try JSONTree(text: #"{"averylongkeyhere": {}}"#)
  let fit: JSONState.Fit = { _ in 2 }
  var state = JSONState()
  state.update(.success(tree), open: 0, width: 16, height: nil, fit: fit)

  #expect(state.hasChevron(1, fit: fit))
  #expect(state.toggle(fit: fit) == true)
  #expect(state.lines == [1, 1])
  #expect(state.right(fit: fit) == false)
  #expect(state.left(fit: fit) == true)
  #expect(state.lines == [1])
}

@Test
func `left on an unfolded value that now stands whole goes to its holder`() throws {
  let tree = try JSONTree(text: #"{"a": {"b": "calm all the way"}}"#)
  let narrow = fit(tree)
  let wide: JSONState.Fit = { $0 == 2 ? nil : 1 }
  var state = JSONState()
  state.update(.success(tree), open: 0, width: 10, height: nil, fit: narrow)
  _ = state.pressFold(1, fit: narrow)
  _ = state.pressFold(2, fit: narrow)
  state.update(.success(tree), open: 0, width: 80, height: nil, fit: wide)

  #expect(state.left(fit: wide) == true)
  #expect(state.cursor == 1)
}

@Test
func `counting the rows at a width changes nothing`() {
  var reader = Reader(voyage)
  _ = reader.pressFold(".crew")
  _ = reader.down()
  let before = reader.state

  let count = before.lineCount(of: .success(reader.tree), open: 0, width: 200) { _ in nil
  }

  #expect(count == 3)
  #expect(reader.state == before)
  #expect(reader.cursor == ".crew[0]")
}

@Test
func `counting the rows at another open counts what that open unfolds`() {
  let reader = Reader(voyage)

  let count = reader.state.lineCount(
    of: .success(reader.tree), open: 2, width: 40, fit: fit(reader.tree))

  #expect(count == 7)
}

// MARK: - Carrying over

@Test
func `the same value at a new width or open keeps its cursor and folds by index`() throws
{
  let tree = try JSONTree(text: #"{"k": [1], "k": [2]}"#)
  let layout = fit(tree)
  var state = JSONState()
  state.update(.success(tree), open: 0, width: 40, height: nil, fit: layout)
  _ = state.pressFold(3, fit: layout)

  state.update(.success(tree), open: 0, width: 20, height: nil, fit: layout)
  #expect(state.cursor == 3)
  #expect(state.lines == [1, 3, 4])

  state.update(.success(tree), open: 1, width: 20, height: nil, fit: layout)
  #expect(state.cursor == 3)
}

@Test
func `the outermost object's unfolding does not pass to a string that takes its place`() {
  var reader = Reader(#"{"a": 1}"#, open: 1)
  reader.read(long)
  #expect(reader.state.lines == [0])
}

@Test
func `a list emptied and filled again stays as it was folded`() {
  var reader = Reader(#"{"log": [1, 2]}"#, open: 1)
  _ = reader.toggle()
  reader.read(#"{"log": []}"#)
  reader.read(#"{"log": [1, 2]}"#)
  #expect(reader.state.lines == [1])
}

@Test
func `a list that was empty from the start unfolds as open says when it fills`() {
  var reader = Reader(#"{"log": []}"#, open: 1)
  reader.read(#"{"log": [1, 2]}"#)
  #expect(reader.state.lines == [1, 2, 3])
}

@Test
func `a key written many times reads the new value under it once`() throws {
  let repeated = Array(repeating: #""a": [1]"#, count: 100).joined(separator: ", ")
  let old = try JSONTree(text: "{\(repeated)}")
  let numbers = (0..<100).map(String.init).joined(separator: ", ")
  let new = try JSONTree(text: #"{"a": [\#(numbers)]}"#)

  let found = JSONState.places(of: old, in: new)

  #expect(found.entriesRead == 101)
  #expect(found.places[old.nodes.count - 1] == 2)
}

@Test
func `a text that is not JSON answers for no line, and the next keeps the offset`() {
  var reader = Reader(ten, height: 4)
  _ = reader.state.moveToLast()

  reader.read("[")
  #expect(reader.state.offset == 0)
  #expect(reader.state.span(of: reader.state.cursor).isEmpty)

  reader.read(ten)
  #expect(reader.state.offset == 6)
}

// MARK: - The wheel's hold

@Test
func `new content leaves the rows the wheel moved within the cursor's value`() {
  var reader = Reader("[\(long), 1, 2, 3, 4, 5, 6, 7]", height: 6)
  _ = reader.toggle()
  _ = reader.state.wheel(isDown: true)

  reader.read("[\(long), 1, 2, 3, 4, 5, 6, 7, 8]")

  #expect(reader.state.offset == 3)
}

@Test
func `new content leaves no blank lines under rows the wheel moved`() {
  var reader = Reader(ten, height: 4)
  _ = reader.state.wheel(isDown: true)
  _ = reader.state.wheel(isDown: true)

  reader.read("[0, 1, 2, 3, 4]")

  #expect(reader.state.offset == 1)
}

@Test
func `a move ends the wheel's hold on the rows`() {
  var reader = Reader(ten, height: 6)
  _ = reader.state.moveToLast()
  _ = reader.state.wheel(isDown: false)
  _ = reader.state.wheel(isDown: false)
  _ = reader.up()

  reader.height = 3
  reader.read(ten)

  #expect(reader.state.offset == 6)
}

@Test
func `a fold by a key ends the wheel's hold on the rows`() {
  let text = #"[0, 1, 2, 3, 4, 5, "0123456789a"]"#
  var reader = Reader(text, height: 6)
  _ = reader.state.moveToLast()
  _ = reader.state.wheel(isDown: false)
  _ = reader.toggle()

  reader.height = 4
  reader.read(text)

  #expect(reader.state.offset == 5)
}

@Test
func `a click ends the wheel's hold on the rows`() {
  var reader = Reader(ten, height: 6)
  _ = reader.state.wheel(isDown: true)
  _ = reader.state.press(reader.value(".[8]"))

  reader.height = 4
  reader.read(ten)

  #expect(reader.state.offset == 5)
}

@Test
func `a resize that brings the cursor back into view ends the wheel's hold`() {
  var reader = Reader(ten, height: 3)
  _ = reader.state.press(reader.value(".[2]"))
  _ = reader.state.wheel(isDown: true)
  reader.height = 9
  reader.read(ten)

  reader.height = 1
  reader.read(ten)

  #expect(reader.state.offset == 2)
}

@Test
func `a new height shows the cursor's value whole`() {
  let text = #"[0, 1, "0123456789a"]"#
  var reader = Reader(text, height: 6)
  _ = reader.state.moveToLast()
  _ = reader.toggle()

  reader.height = 4
  reader.read(text)

  #expect(reader.state.offset == 1)
}

@Test
func `a tall value being read keeps its place through new content`() {
  var reader = Reader("[\(long), 1]", height: 3)
  _ = reader.toggle()
  _ = reader.down()
  _ = reader.down()

  reader.read("[\(long), 1, 2]")

  #expect(reader.state.offset == 2)
}

// MARK: - Tall values

@Test
func `up arrives at the end of a tall value and reads upward`() {
  var reader = Reader("[\(long), 1, 2, 3, 4]", height: 3)
  _ = reader.toggle()
  _ = reader.state.moveToLast()
  for _ in 0..<3 {
    _ = reader.up()
  }

  #expect(reader.up() == true)
  #expect(reader.cursor == ".[0]")
  #expect(reader.state.offset == 4)
  for offset in [3, 2, 1, 0] {
    #expect(reader.up() == true)
    #expect(reader.state.offset == offset)
  }
  #expect(reader.up() == false)
}

@Test
func `up onto a value the view can hold shows it whole`() {
  var reader = Reader(#"["0123456789ab", 1, 2, 3, 4]"#, height: 3)
  _ = reader.toggle()
  _ = reader.state.moveToLast()
  for _ in 0..<3 {
    _ = reader.up()
  }

  #expect(reader.up() == true)
  #expect(reader.cursor == ".[0]")
  #expect(reader.state.offset == 0)
}

@Test
func `page up arrives at the end of a tall value and reads upward`() {
  var reader = Reader("[\(long), 1, 2, 3, 4]", height: 3)
  _ = reader.toggle()
  _ = reader.state.moveToLast()
  #expect(reader.state.pageUp() == true)

  #expect(reader.state.pageUp() == true)
  #expect(reader.cursor == ".[0]")
  #expect(reader.state.offset == 2)

  #expect(reader.state.pageUp() == true)
  #expect(reader.state.offset == 0)
}

@Test
func `a key from a tall value out of sight moves on instead of reading it`() {
  let text = "[0, 1, 2, \(long), 4, 5, 6, 7, 8]"
  var below = Reader(text, height: 3)
  _ = below.state.press(below.value(".[3]"))
  _ = below.toggle()
  _ = below.state.wheel(isDown: false)
  var above = below
  for _ in 0..<3 {
    _ = above.state.wheel(isDown: true)
  }

  var down = below
  #expect(down.down() == true)
  #expect(down.cursor == ".[4]")
  var pageDown = below
  #expect(pageDown.state.pageDown() == true)
  #expect(pageDown.cursor == ".[5]")
  var up = above
  #expect(up.up() == true)
  #expect(up.cursor == ".[2]")
  #expect(above.state.pageUp() == true)
  #expect(above.cursor == ".[1]")
}

@Test
func `Home from inside a tall first value goes back to its first row`() {
  var reader = Reader("[\(long), 1]", height: 3)
  _ = reader.toggle()
  _ = reader.down()
  _ = reader.down()

  #expect(reader.state.moveToFirst() == true)
  #expect(reader.state.offset == 0)
  #expect(reader.state.moveToFirst() == false)
}

@Test
func `End does nothing at the foot of a tall last value`() {
  var reader = Reader("[0, \(long)]", height: 3)
  _ = reader.down()
  _ = reader.toggle()
  for _ in 0..<3 {
    _ = reader.down()
  }

  #expect(reader.state.moveToLast() == false)
  #expect(reader.state.offset == 3)
}

@Test
func `a key at the end brings back a tall value the wheel left out of sight`() {
  var reader = Reader("[0, 1, 2, 3, \(long)]", height: 3)
  _ = reader.state.moveToLast()
  _ = reader.toggle()
  _ = reader.state.wheel(isDown: false)

  #expect(reader.down() == true)
  #expect(reader.state.offset == 2)
}

@Test
func `a page takes the last lines of a tall value in one short step`() {
  var reader = Reader("[\(long), 1]", height: 4)
  _ = reader.toggle()

  #expect(reader.state.pageDown() == true)
  #expect(reader.state.offset == 1)
  #expect(reader.cursor == ".[0]")
}

@Test
func `a page that leaves a tall value counts from its last line`() {
  var reader = Reader("[\(long), 1, 2, 3, 4, 5, 6]", height: 3)
  _ = reader.toggle()
  _ = reader.state.pageDown()

  #expect(reader.state.pageDown() == true)
  #expect(reader.cursor == ".[2]")
}

@Test
func `a value as tall as the view is left by a page without reading it`() {
  var reader = Reader(#"["0123456789a", 1, 2, 3]"#, height: 3)
  _ = reader.toggle()

  #expect(reader.state.pageDown() == true)
  #expect(reader.cursor == ".[1]")
}

@Test
func `a view of one line pages by one`() {
  var reader = Reader(ten, height: 1)
  #expect(reader.state.pageDown() == true)
  #expect(reader.cursor == ".[1]")
  #expect(reader.state.pageUp() == true)
  #expect(reader.cursor == ".[0]")
}

@Test
func `a page from a cursor the wheel left above the view moves no further than it must`()
{
  let text = "[" + (0..<30).map(String.init).joined(separator: ", ") + "]"
  var reader = Reader(text, height: 10)
  _ = reader.state.press(reader.value(".[2]"))
  _ = reader.state.wheel(isDown: true)

  #expect(reader.state.pageDown() == true)
  #expect(reader.cursor == ".[11]")
  #expect(reader.state.offset == 3)
}

@Test
func `a page leaves the rows alone while the wheel has cut the cursor's value`() {
  var reader = Reader(#"[0, "0123456789ab", 2, 3, 4, 5, 6, 7, 8, 9]"#, height: 5)
  _ = reader.state.press(reader.value(".[1]"))
  _ = reader.pressFold(".[1]")
  _ = reader.state.wheel(isDown: true)

  #expect(reader.state.pageDown() == true)
  #expect(reader.cursor == ".[3]")
  #expect(reader.state.offset == 3)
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
  _ = state.pressFold(1, fit: fit)
  _ = state.pressFold(1, fit: fit)
  #expect(state.lines.count == 100_000)
  #expect(asked <= 8)
}
