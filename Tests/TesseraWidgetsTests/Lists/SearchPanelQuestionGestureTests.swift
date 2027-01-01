import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraWidgets

/// A program whose panel deletes the selected row, after a question, on the key `keys`.
@MainActor
@Observable
private final class Shelf {
  var names = ["ant", "bee", "cat", "dog"]
  var selected: String? = "bee"
  @ObservationIgnored var deleted: [String] = []
  @ObservationIgnored let keys: [String]
  @ObservationIgnored let title: String
  @ObservationIgnored var size = SearchPanelSize.lg

  var panel: some View {
    SearchPanel(
      items: names.map { SearchPanelItem($0, value: $0) },
      selection: Binding {
        self.selected
      } set: {
        self.selected = $0
      }
    )
    .title(title).size(size)
    .actions([
      SearchPanelAction(
        "Delete", role: .destructive, confirm: { "Really \($0)?" },
        action: { name in
          self.deleted.append(name)
          self.names.removeAll { $0 == name }
        }
      )
      .keyboardShortcut(keys)
    ])
  }

  init(on keys: [String] = ["enter"], title: String = "Animals") {
    self.keys = keys
    self.title = title
  }

  func screen(
    columns: Int = 80, rows: Int = 16, activation: RowActivation = .secondPress
  ) -> StyledScreen {
    StyledScreen(columns: columns, rows: rows) {
      VStack(alignment: .leading, spacing: 0) {
        self.panel
        Spacer()
        KeyLegend()
      }
      .rowActivates(on: activation)
    }
  }
}

extension StyledScreen {
  /// The key legend at the foot, its blanks made one.
  fileprivate var legend: String {
    text.split(separator: "\n").last.map {
      $0.split(separator: " ").joined(separator: " ")
    } ?? ""
  }

  /// The place of `label` in the first line that holds `mark` as well.
  fileprivate func place(of label: String, besides mark: String) throws
    -> TerminalPosition
  {
    let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
    let row = try #require(
      lines.firstIndex { $0.contains(mark) && $0.contains(label) }, "\(label) in \(text)")
    let start = try #require(lines[row].firstRange(of: label)).lowerBound
    return TerminalPosition(
      column: lines[row].distance(from: lines[row].startIndex, to: start), row: row)
  }

  /// Clicks `position` `count` times in a row, drawing a frame after each press and release.
  fileprivate func click(
    _ position: TerminalPosition, times count: Int, from start: Duration
  ) {
    for index in 0..<count {
      for kind in [MouseEventKind.press(.left), .release(.left)] {
        graph.layoutIfNeeded()
        _ = graph.dispatch(
          .mouse(MouseEvent(kind: kind, position: position)),
          at: start + .milliseconds(50 * index))
        graph.update()
      }
    }
  }
}

@MainActor
struct SearchPanelQuestionGestureTests {
  @Test
  func `Enter pressed again and again deletes nothing`() {
    let shelf = Shelf()
    let screen = shelf.screen()
    for press in 1...6 {
      screen.press(.enter)
      #expect(screen.text.contains("Really bee?") == !press.isMultiple(of: 2))
    }
    #expect(shelf.deleted.isEmpty)
    #expect(shelf.selected == "bee")
  }

  @Test
  func `Enter that a terminal reports as held answers nothing`() {
    let shelf = Shelf()
    let screen = shelf.screen()
    screen.press(.enter)
    for _ in 0..<5 {
      screen.graph.layoutIfNeeded()
      _ = screen.graph.dispatch(.key(Key(code: .enter, kind: .repeat)))
      screen.graph.update()
    }
    #expect(screen.text.contains("Really bee?"))
    #expect(shelf.deleted.isEmpty)
  }

  @Test
  func `Enter held in the menu of actions deletes nothing`() throws {
    let shelf = Shelf(on: ["ctrl", "d"])
    let screen = shelf.screen(columns: 40, rows: 8)
    screen.press(.tab)
    for _ in 1...3 {
      screen.press(.enter)
      screen.press(.enter)
      #expect(screen.text.contains("Really"))
      screen.press(.enter)
    }
    #expect(shelf.deleted.isEmpty)
  }

  @Test(arguments: [KeyCode.right, .tab])
  func `a person moves to the yes button and presses it`(code: KeyCode) {
    let shelf = Shelf()
    let screen = shelf.screen()
    screen.press(.enter)
    screen.press(code)
    #expect(shelf.deleted.isEmpty)
    screen.press(.enter)
    #expect(shelf.deleted == ["bee"])
    // The row that is next is asked about anew, and kept.
    screen.press(.enter)
    #expect(screen.text.contains("Really cat?"))
    screen.press(.enter)
    #expect(shelf.deleted == ["bee"])
  }

  @Test(arguments: [36, 80])
  func `a question shows the key that says yes, on its button or in the legend`(
    columns: Int
  ) {
    let shelf = Shelf()
    let screen = shelf.screen(columns: columns, rows: 24)
    screen.press(.enter)
    let text = screen.text
    let onButton = text.contains("Delete  y")
    #expect(onButton != screen.legend.contains("y Delete"), "\(text)")
    #expect(onButton == (columns == 80), "\(text)")
  }

  @Test(arguments: [
    (20, "⏎/esc keep"), (24, "⏎/esc keep · y Delete"), (30, "⏎/esc keep · y Delete"),
    (36, "⏎/esc keep · y Delete"),
  ])
  func `a narrow legend keeps the safe answer longest, then the key that says yes`(
    columns: Int, legend: String
  ) {
    let screen = Shelf().screen(columns: columns, rows: 24)
    screen.press(.enter)
    #expect(screen.legend.hasPrefix(legend), "\(screen.text)")
    #expect(columns > 20 || screen.legend == legend, "\(screen.text)")
  }

  @Test
  func `the legend names what Enter does to a question`() {
    let onEnter = Shelf().screen()
    onEnter.press(.enter)
    #expect(onEnter.legend == "⏎/esc keep · ←→ move")
    onEnter.press(.right)
    #expect(onEnter.legend == "⏎ Delete · ←→ move · esc keep")
    onEnter.press(.left)
    #expect(onEnter.legend == "⏎/esc keep · ←→ move")
    let another = Shelf(on: ["ctrl", "d"]).screen()
    _ = another.graph.dispatch(
      .key(Key(code: .character("d"), modifiers: .control)))
    another.graph.update()
    #expect(another.legend == "⏎/esc keep · ←→ move")
  }

  @Test(arguments: [RowActivation.firstPress, .secondPress], [2, 3])
  func `the rest of a multiple click presses no button of the question it opened`(
    activation: RowActivation, count: Int
  ) throws {
    for label in ["Delete", "Keep"] {
      for name in ["bee", "cat"] {
        let shelf = Shelf()
        let screen = shelf.screen(activation: activation)
        // Where the button of the question will be.
        let other = Shelf()
        other.selected = name
        let asked = other.screen()
        asked.press(.enter)
        let place = try asked.place(of: label, besides: "Really")
        screen.click(place, times: count, from: .zero)
        #expect(screen.text.contains("Really \(name)?"))
        #expect(shelf.deleted.isEmpty)
        // A click of its own presses it.
        screen.click(place, times: 1, from: .seconds(9))
        #expect(!screen.text.contains("Really \(name)?"))
        #expect(shelf.deleted == (label == "Delete" ? [name] : []))
      }
    }
  }

  @Test(arguments: ["Delete", "Keep"])
  func `steady clicks answer once the wait has passed since the opening click`(
    label: String
  ) throws {
    let shelf = Shelf()
    let screen = shelf.screen(activation: .firstPress)
    let asked = Shelf().screen()
    asked.press(.enter)
    let place = try asked.place(of: label, besides: "Really")
    screen.click(place, times: 1, from: .zero)
    let question = screen.text.contains("Really bee?") ? "bee" : "cat"

    screen.click(place, times: 1, from: .milliseconds(300))
    #expect(screen.text.contains("Really \(question)?"))
    #expect(shelf.deleted.isEmpty)
    screen.click(place, times: 1, from: .milliseconds(600))

    #expect(!screen.text.contains("Really \(question)?"))
    #expect(shelf.deleted == (label == "Delete" ? [question] : []))
  }

  /// The number of presses that open the question; the next one slips to the cell beside.
  @Test(
    arguments: [(RowActivation.firstPress, 1), (.secondPress, 2)], ["Delete", "Keep"])
  func `a multiple click that slips onto a button of its question does not press it`(
    opening: (activation: RowActivation, presses: Int), label: String
  ) throws {
    let shelf = Shelf()
    let screen = shelf.screen(activation: opening.activation)
    let asked = Shelf().screen()
    asked.press(.enter)
    let place = try asked.place(of: label, besides: "Really")
    let beside = TerminalPosition(column: place.column + 1, row: place.row)
    screen.click(beside, times: opening.presses, from: .zero)
    #expect(screen.text.contains("Really bee?"))
    let slip = Duration.milliseconds(120 * opening.presses)
    screen.click(place, times: 1, from: slip)
    #expect(screen.text.contains("Really bee?"))
    #expect(shelf.deleted.isEmpty)
    // A press after the interval is a click of its own.
    screen.click(
      place, times: 1, from: slip + ViewGraph.multiClickInterval + .milliseconds(1))
    #expect(!screen.text.contains("Really bee?"))
    #expect(shelf.deleted == (label == "Delete" ? ["bee"] : []))
  }

  @Test
  func `a double click on a menu item that slips onto the yes button does not press it`()
    throws
  {
    // A title that puts the menu over the button.
    let title = "Animals by the sea"
    let shelf = Shelf(on: ["ctrl", "d"], title: title)
    shelf.selected = "ant"
    let screen = shelf.screen(columns: 40, rows: 9)
    try screen.click("Actions")
    let item = try screen.place(of: "Delete", besides: "Delete")
    let other = Shelf(title: title)
    other.selected = "ant"
    let asked = other.screen(columns: 40, rows: 9)
    asked.press(.enter)
    let yes = try asked.place(of: "Delete", besides: "Really")
    try #require(yes.row == item.row)
    try #require((item.column..<item.column + "Delete  ⌃d".count).contains(yes.column))

    let beside = TerminalPosition(column: yes.column - 1, row: yes.row)
    screen.click(beside, times: 1, from: .zero)
    #expect(screen.text.contains("Really ant?"))
    screen.click(yes, times: 1, from: .milliseconds(120))
    #expect(screen.text.contains("Really ant?"))
    #expect(shelf.deleted.isEmpty)
    screen.click(yes, times: 1, from: .seconds(5))
    #expect(shelf.deleted == ["ant"])
  }
}
