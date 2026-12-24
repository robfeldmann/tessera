import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Everything an input draws, with its icons, keys and buttons already in the glyphs and
/// widths of its environment, so its cells, its layout and its pointer handling divide the
/// row alike.
struct InputModel: Equatable {
  var entry: TextEntry
  var state: TextEntryState
  var status: TextEntryStatus
  var placeholder: [TextSpan]
  var prompt: [TextSpan]
  /// The text as it draws.
  var decorated: DecoratedText
  var icon = ""
  var keys = ""
  var prefix = ""
  var suffix = ""
  var unit = ""
  var mode: String?
  /// The characters left before the limit, or past it when negative.
  var remaining: Int?
  var clearMark: String?
  var revealWord: String?
  var steps: (up: String, down: String)?
  /// The cells of each button after the well.
  var buttonWidths: [Int]
  /// The glyph of a divider.
  var line: String
  /// The glyph of a secret's characters.
  var mask: Character

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.entry == rhs.entry && lhs.state == rhs.state && lhs.status == rhs.status
      && lhs.placeholder == rhs.placeholder && lhs.prompt == rhs.prompt
      && lhs.decorated == rhs.decorated && lhs.icon == rhs.icon
      && lhs.keys == rhs.keys
      && lhs.prefix == rhs.prefix && lhs.suffix == rhs.suffix && lhs.unit == rhs.unit
      && lhs.mode == rhs.mode && lhs.remaining == rhs.remaining
      && lhs.clearMark == rhs.clearMark && lhs.revealWord == rhs.revealWord
      && lhs.steps?.up == rhs.steps?.up && lhs.steps?.down == rhs.steps?.down
      && lhs.buttonWidths == rhs.buttonWidths && lhs.line == rhs.line
      && lhs.mask == rhs.mask
  }

  /// The text that shows, in the `size` a plan has for it.
  func drawing(in size: TerminalSize) -> TextEntryDrawing {
    let (entry, state) = entry.shown(state, as: decorated)
    return TextEntryDrawing(entry, state: state, size: size, mask: mask)
  }
}

/// Where the parts of an input stand in the width it is given.
struct InputPlan {
  /// What a press on the well is for.
  enum Target: Equatable {
    case clear
    case decrement
    case end
    case increment
    case reveal
    case start
    /// The text, this many cells from its first one.
    case text(Int)

    /// The name a press and a release of the part carry; `nil` for a part whose press moves
    /// the caret at once.
    var name: String? {
      switch self {
      case .clear: "clear"
      case .decrement: "dec"
      case .increment: "inc"
      case .reveal: "reveal"
      case .end, .start, .text: nil
      }
    }

    /// The number of the part under the pointer; `nil` for one that draws nothing there.
    var hoverPart: Int? {
      switch self {
      case .clear: 0
      case .decrement: 1
      case .increment: 2
      case .reveal: 3
      case .end, .start, .text: nil
      }
    }
  }

  /// The ink of a run beside the text.
  enum Ink: Equatable {
    /// A blank cell of the well.
    case blank
    case divider
    case error
    case secondary
    case span(TextSpan)
    case value
  }

  /// Cells beside the text drawn alike.
  struct Run: Equatable {
    var column = 0
    var text: String
    var ink: Ink
    var target: Target?

    var width: Int { cellWidth(of: text) }
    /// Whether the cells hold a glyph or a word, and not the gap or the divider before it.
    var isMark: Bool { ink != .divider && text != " " }
  }

  /// The parts that leave a row too narrow for them, the first to go first.
  private enum Part: CaseIterable {
    case keys, icon, suffix, prefix, unit, stepper, reveal, counter, clear
  }

  /// The least cells of text the parts beside it leave, as long as one can still go.
  private static let textMinimum = 8
  /// The cells of text an input is as wide as with no width proposed.
  private static let textIdeal = 22

  /// The runs beside the text.
  private(set) var runs: [Run] = []
  /// The columns of the text.
  private(set) var text = 0..<0
  /// The cells of the well, its edges included.
  private(set) var wellColumns = 0
  /// Whether the well has room for its edges.
  private(set) var hasEdges = true
  /// The rows of the well: one, or three with a ring.
  let wellRows: Int
  /// The row of the text.
  let textRow: Int
  /// The place of each button.
  private(set) var buttons: [TerminalPosition] = []
  /// The place of the mode chip, when the input has one.
  private(set) var modePlace: [TerminalPosition] = []
  /// The cells of the whole input.
  private(set) var size = TerminalSize(columns: 0, rows: 0)

  /// The room of the text.
  var textSize: TerminalSize { TerminalSize(columns: text.count, rows: 1) }

  /// Divides `width`, or as many cells as `model` wants when it is `nil`.
  ///
  /// Whether the buttons fit beside the well, and what leaves the row, is decided as if the
  /// keys and the clear mark were both to show, whichever does, so an input never moves its
  /// parts because a person focused it or typed.
  init(_ model: InputModel, width: Int?) {
    wellRows = model.status.isRinged ? 3 : 1
    textRow = wellRows / 2
    let beside = model.buttonWidths.reduce(0) { $0 + $1 + 1 }
    let columns =
      width.map { max($0, 0) }
      ?? Self.textIdeal + 2 + beside + Self.reservedColumns(model, without: [])
    let room = columns - 2
    let isBeside =
      beside == 0
      || room - beside - Self.reservedColumns(model, without: []) >= Self.textMinimum
    wellColumns = isBeside ? columns - beside : columns
    placeParts(model)
    placeButtons(model, columns: columns, isBeside: isBeside)
  }

  // MARK: The parts beside the text

  /// The cells the parts beside the text can take, whether the text is empty or not.
  private static func reservedColumns(_ model: InputModel, without dropped: Set<Part>)
    -> Int
  {
    let fixed = dropped.union([.keys, .clear])
    let runs =
      leadingRuns(model, without: dropped) + trailingRuns(model, without: fixed)
    let keys =
      dropped.contains(.keys) || model.keys.isEmpty ? 0 : cellWidth(of: model.keys) + 1
    let clear =
      dropped.contains(.clear) ? 0 : model.clearMark.map { cellWidth(of: $0) + 1 } ?? 0
    return runs.reduce(0) { $0 + $1.width } + max(keys, clear)
  }

  private static func leadingRuns(_ model: InputModel, without dropped: Set<Part>)
    -> [Run]
  {
    var runs: [Run] = []
    if !model.prefix.isEmpty, !dropped.contains(.prefix) {
      runs.append(Run(text: model.prefix, ink: .secondary, target: .start))
      runs.append(Run(text: model.line, ink: .divider, target: .start))
    }
    if !model.icon.isEmpty, !dropped.contains(.icon) {
      runs.append(Run(text: model.icon + " ", ink: .secondary, target: .start))
    }
    return runs
      + model.prompt.map { Run(text: $0.content, ink: .span($0), target: .start) }
  }

  private static func trailingRuns(_ model: InputModel, without dropped: Set<Part>)
    -> [Run]
  {
    let blank = Run(text: " ", ink: .blank, target: .end)
    // A cell that belongs to the mark after it, and draws in its ink.
    let gap = Run(text: " ", ink: .secondary, target: .end)
    let step = Run(text: " ", ink: .value, target: .end)
    var runs: [Run] = []
    if !model.suffix.isEmpty, !dropped.contains(.suffix) {
      runs += [
        blank, Run(text: model.line, ink: .divider, target: .end),
        Run(text: model.suffix, ink: .secondary, target: .end),
      ]
    }
    if !model.unit.isEmpty, !dropped.contains(.unit) {
      runs += [gap, Run(text: model.unit, ink: .secondary, target: .end)]
    }
    if let remaining = model.remaining, !dropped.contains(.counter) {
      runs += [
        blank,
        remaining < 0
          ? Run(text: "+\(-remaining)", ink: .error, target: .end)
          : Run(text: "\(remaining)", ink: .secondary, target: .end),
      ]
    }
    let isEmpty = model.entry.text.isEmpty
    if !model.keys.isEmpty, isEmpty, !model.status.isFocused, !dropped.contains(.keys) {
      runs += [gap, Run(text: model.keys, ink: .secondary, target: .end)]
    }
    if let mark = model.clearMark, !isEmpty, !dropped.contains(.clear) {
      runs += [gap, Run(text: mark, ink: .secondary, target: .clear)]
    }
    if let word = model.revealWord, !dropped.contains(.reveal) {
      runs += [
        blank, Run(text: model.line, ink: .divider, target: .reveal),
        Run(text: " ", ink: .value, target: .reveal),
        Run(text: word, ink: .value, target: .reveal),
      ]
    }
    if let steps = model.steps, !dropped.contains(.stepper) {
      runs += [
        blank, Run(text: model.line, ink: .divider, target: .end), step,
        Run(text: steps.up, ink: .value, target: .increment), step,
        Run(text: model.line, ink: .divider, target: .end), step,
        Run(text: steps.down, ink: .value, target: .decrement),
      ]
    }
    return runs
  }

  /// The columns a press on which is for `run`.
  private static func pressColumns(of run: Run) -> Range<Int> {
    let margin = [.clear, .increment, .decrement].contains(run.target) ? 1 : 0
    return run.column - margin..<run.column + run.width + margin
  }

  // MARK: The well

  private mutating func placeParts(_ model: InputModel) {
    guard wellColumns > 3 else {
      hasEdges = false
      text = 0..<wellColumns
      return
    }
    var dropped: Set<Part> = []
    for part in Part.allCases {
      let least = part == .counter || part == .clear ? 1 : Self.textMinimum
      guard wellColumns - 2 - Self.reservedColumns(model, without: dropped) < least else {
        break
      }
      dropped.insert(part)
    }
    var leading = Self.leadingRuns(model, without: dropped)
    var trailing = Self.trailingRuns(model, without: dropped)
    var column = 1
    // A prompt longer than its row leaves the text a cell for the caret.
    for index in leading.indices {
      let room = wellColumns - 2 - trailing.reduce(0) { $0 + $1.width } - (column - 1)
      leading[index].column = column
      leading[index].text = CellText.cut(
        leading[index].text, to: max(room - 1, 0), mark: "")
      column += leading[index].width
    }
    let start = column
    column = wellColumns - 1 - trailing.reduce(0) { $0 + $1.width }
    text = start..<max(column, start)
    for index in trailing.indices {
      trailing[index].column = column
      column += trailing[index].width
    }
    runs = leading + trailing
  }

  // MARK: Under and beside the well

  private mutating func placeButtons(_ model: InputModel, columns: Int, isBeside: Bool) {
    var rows = wellRows
    if let label = model.mode, !label.isEmpty {
      modePlace = [TerminalPosition(column: min(1, columns), row: rows)]
    }
    if isBeside {
      var column = wellColumns + 1
      for width in model.buttonWidths {
        buttons.append(TerminalPosition(column: column, row: textRow))
        column += width + 1
      }
      rows += modePlace.count
    } else {
      // The first row under the well is the mode chip's too.
      var room = columns - (modePlace.isEmpty ? 0 : 2 + cellWidth(of: model.mode ?? ""))
      var row: [Int] = []
      func place(_ row: [Int], at line: Int) -> [TerminalPosition] {
        var column = columns - row.reduce(-1) { $0 + $1 + 1 }
        return row.map { width in
          defer { column += width + 1 }
          return TerminalPosition(column: max(column, 0), row: line)
        }
      }
      for width in model.buttonWidths {
        let taken = row.reduce(0) { $0 + $1 + 1 }
        if taken + width > room, !row.isEmpty || room < columns {
          buttons += place(row, at: rows)
          rows += 1
          row = []
          room = columns
        }
        row.append(width)
      }
      buttons += place(row, at: rows)
      rows += 1
    }
    size = TerminalSize(columns: columns, rows: rows)
  }

  // MARK: Pointing

  /// What a press on `position` is for; `nil` off the well.
  ///
  /// The clear mark and the two halves of the stepper are pressed through the cell on each
  /// side as well, the well's edge included.
  func target(at position: TerminalPosition) -> Target? {
    guard (0..<wellRows).contains(position.row),
      (0..<wellColumns).contains(position.column)
    else {
      return nil
    }
    let column = position.column
    if text.contains(column) {
      return .text(column - text.lowerBound)
    }
    let pressed = runs.filter { Self.pressColumns(of: $0).contains(column) }
    let run = pressed.first { [.clear, .increment, .decrement].contains($0.target) }
    return (run ?? pressed.first)?.target ?? (column < text.lowerBound ? .start : .end)
  }

  /// The cells of the part a press on which is for `target`.
  func rect(of target: Target) -> Rect? {
    let parts = runs.filter { $0.target == target }
    guard let first = parts.first, let last = parts.last else {
      return nil
    }
    let start = Self.pressColumns(of: first).lowerBound
    let columns = Self.pressColumns(of: last).upperBound - start
    return Rect(column: start, row: textRow, columns: columns, rows: 1)
  }
}
