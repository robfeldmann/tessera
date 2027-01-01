@_spi(Kinds) import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// What a press on a part of a questionnaire is for.
enum QuestionsTarget: Equatable {
  case back
  /// The choice with this value of the shown question.
  case choice(String)
  /// The line of the written answer.
  case line
  /// `Next`, or `Submit`.
  case next
  case skip
  /// The row of the question with this number in a list.
  case step(Int)

  /// Whether the part is a button.
  var isButton: Bool {
    switch self {
    case .back, .next, .skip: true
    case .choice, .line, .step: false
    }
  }
}

/// All a questionnaire is drawn from.
struct QuestionsSheet {
  var items: [QuestionsControlItem]
  var model: QuestionsState
  var look: QuestionsVariant
  var hint: String?
  var submit: String?
  var isFocused = false
  /// The number of the button under the pointer, counted from the first one drawn.
  var hovered: Int?
  /// Whether anything hears the answers being sent: without it there is no `Submit`.
  var canSubmit = true
  /// The questions that have an input for their written answer.
  var inputs: Set<String> = []
}

/// A questionnaire laid out in a width: the cells it draws, where its parts stand, and
/// where the line of the written answer goes.
///
/// Its cells, the input in it and the pointer all read the one layout, so a press lands on
/// what shows.
struct QuestionsFigures: Equatable {
  /// Text on one row, in one style.
  struct Run: Equatable {
    var row: Int
    var column: Int
    var text: String
    var style: Style
  }

  /// The cells a press on a part lands in.
  struct Area: Equatable {
    var target: QuestionsTarget
    var rect: Rect
    /// What the part reads as to a description.
    var name: String
  }

  /// How the choices of a question are set out.
  private enum ChoiceForm {
    /// One under another, each with its detail.
    case rows
    /// Side by side where they all fit, without details.
    case chips
  }

  private(set) var runs: [Run] = []
  private(set) var areas: [Area] = []
  /// The cells of the written answer's line.
  private(set) var line: Rect?
  /// The question whose written answer is on the line.
  private(set) var lineQuestion: String?
  private(set) var rows = 0

  private let width: Int
  private let sheet: QuestionsSheet
  private let environment: EnvironmentValues

  private var charset: Charset { environment.charset }
  private var wording: Wording.Questions { environment.wording.questions }
  private var roles: StyleRoles { environment.styleRoles }

  /// Where the cursor is, read once: finding it goes through the choices.
  private let cursor: QuestionsCursor?

  private var isWriting: Bool {
    cursor == .written
  }

  private var promptStyle: Style {
    var style = roles[sheet.isFocused ? .focus : .primary]
    style.attributes.insert(.bold)
    return style
  }

  /// The widest row the layout reaches.
  var columns: Int {
    let text = runs.map { $0.column + cellWidth(of: $0.text) }.max() ?? 0
    return max(text, line.map { $0.origin.column + $0.size.columns } ?? 0)
  }

  init(_ sheet: QuestionsSheet, width: Int, in environment: EnvironmentValues) {
    self.width = width
    self.sheet = sheet
    self.environment = environment
    cursor = sheet.model.cursor
    guard width > 0, !sheet.items.isEmpty else {
      return
    }
    switch sheet.look {
    case .inline: layOutInline()
    case .list: layOutList()
    case .steps: layOutSteps()
    }
  }

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.runs == rhs.runs && lhs.areas == rhs.areas && lhs.line == rhs.line
      && lhs.lineQuestion == rhs.lineQuestion && lhs.rows == rhs.rows
  }
}

// MARK: - Looks

extension QuestionsFigures {
  /// `text` with a blank where it broke a line.
  private static func oneLine(_ text: String) -> String {
    guard text.contains(where: \.isNewline) else {
      return text
    }
    return text.split(whereSeparator: \.isNewline).joined(separator: " ")
  }

  private static func wrap(_ text: String, _ width: Int) -> [String] {
    let text = TextRows(text)
    return text.wrappedRows(in: max(width, 1)).map { String(text.content[$0]) }
  }

  private mutating func layOutSteps() {
    guard let index = sheet.model.shownIndex else {
      return
    }
    let question = sheet.items[index]
    putProgress(index)
    rows += 2
    putPrompt(question)
    putDescription(question, indent: 0)
    if !question.choices.isEmpty || question.other != nil {
      rows += 1
    }
    putChoices(question, indent: 0, form: .rows)
    putLine(question, indent: 0)

    var buttons: [(QuestionsTarget, Button?, Int)] = []
    // One question has nothing to go back to.
    if sheet.items.count > 1 {
      let back = turnButton(wording.back, "[", or: "pageup", isOn: index > 0)
      buttons.append((.back, back.button, back.width))
    }
    let isLast = index == sheet.items.count - 1
    if sheet.model.canBeLeftOut(question), !isLast {
      // An answered question has no `Skip`, the solid button goes on with the answer. Its
      // cells stay, so nothing moves as a choice is picked.
      let skip = turnButton(wording.skip, "]", or: "pagedown")
      let isDrawn = sheet.model.offersSkip(question)
      buttons.append((.skip, isDrawn ? skip.button : nil, skip.width))
    }
    if !isLast || sheet.canSubmit {
      let next = nextButton(index)
      buttons.append((.next, next, buttonWidth(next)))
    }
    guard !buttons.isEmpty else {
      return
    }
    rows += 1
    var column = 0
    for (target, button, size) in buttons {
      if column > 0, column + size > width {
        column = 0
        rows += 1
      }
      if let button {
        _ = put(button, for: target, column: column)
      }
      column += size + 1
    }
    rows += 1
  }

  private mutating func layOutInline() {
    guard let index = sheet.model.shownIndex else {
      return
    }
    let question = sheet.items[index]
    let count =
      sheet.items.count > 1 ? wording.position(index + 1, sheet.items.count) : nil
    putPrompt(question, tail: count)
    putDescription(question, indent: 0)
    putChoices(question, indent: 0, form: .chips)
    putLine(question, indent: 0)

    var column = 0
    if index < sheet.items.count - 1 || sheet.canSubmit {
      column = put(nextButton(index), for: .next, column: 0) + 2
    }
    let help = sheet.hint ?? help(for: question, isWriting: isWriting)
    guard !help.isEmpty else {
      // The row of the button, when there is one.
      rows += column > 0 ? 1 : 0
      return
    }
    // Words in a sliver beside the button read worse than a row of their own.
    if column > 0, width - column < 12 {
      rows += 1
      column = 0
    }
    let lines = Self.wrap(help, width - column)
    // Where there is a written answer the line is another one while the cursor is in it.
    // It takes the rows of the longer of the two, so moving the cursor moves no row.
    var end = rows + lines.count
    if sheet.hint == nil, question.other != nil {
      let other = self.help(for: question, isWriting: !isWriting)
      end = max(end, rows + Self.wrap(other, width - column).count)
    }
    for text in lines {
      put(text, column: column, style: roles[.secondary])
      rows += 1
    }
    rows = end
  }

  private mutating func layOutList() {
    let shown = sheet.model.shownIndex
    var wasAnswered = false
    var answeredCount = 0
    for (number, question) in sheet.items.enumerated() {
      let answer = sheet.model.answer(of: question)
      answeredCount += answer == nil ? 0 : 1
      let isFolded = answer != nil && number != shown
      if number > 0, !(isFolded && wasAnswered) {
        rows += 1
      }
      wasAnswered = isFolded
      let first = rows
      if isFolded {
        putAnswered(question)
      } else {
        let label = "\(number + 1)"
        put(label, column: 0, style: roles[.secondary])
        let indent = label.count + 1
        if number == shown {
          putPrompt(question, indent: indent)
          putDescription(question, indent: indent)
          putChoices(question, indent: indent, form: .chips)
          putLine(question, indent: indent)
          continue
        }
        putPrompt(question, indent: indent, isCurrent: false)
      }
      areas.append(
        Area(
          target: .step(number),
          rect: Rect(column: 0, row: first, columns: width, rows: rows - first),
          name: question.id))
    }
    rows += 1

    let tally = wording.answered(answeredCount, sheet.items.count)
    guard sheet.canSubmit else {
      put(tally, column: 0, style: roles[.secondary])
      rows += 1
      return
    }
    let send = button(
      sheet.submit ?? wording.submit, key: "enter", role: .primary,
      isOn: sheet.model.canGoOn)
    var column = cellWidth(of: tally) + 2
    put(tally, column: 0, style: roles[.secondary])
    if column + buttonWidth(send) > width {
      rows += 1
      column = 0
    }
    _ = put(send, for: .next, column: column)
    rows += 1
  }
}

// MARK: - Parts

extension QuestionsFigures {
  private mutating func put(_ text: String, column: Int, style: Style) {
    guard !text.isEmpty, column < width else {
      return
    }
    // Inside disabled content everything draws in the one dim ink, on no fill.
    let ink = environment.isEnabled ? style : roles[.disabled]
    runs.append(Run(row: rows, column: column, text: text, style: ink))
  }

  /// A segment for each question, then the count: shorter segments where they do not fit,
  /// and the count alone where one cell each is too much.
  private mutating func putProgress(_ index: Int) {
    let total = sheet.items.count
    let count = wording.position(index + 1, total)
    let room = width - cellWidth(of: count) - 2
    let cells = min(6, (room - (total - 1)) / total)
    var column = 0
    if cells >= 1 {
      for number in 0..<total {
        let isDone = number <= index
        let glyph = (isDone ? BarGlyph.fill : .track).glyph(in: charset).text
        put(
          String(repeating: glyph, count: cells), column: column,
          style: roles[isDone ? .accent : .border])
        column += cells + 1
      }
      column += 1
    }
    put(count, column: column, style: roles[.secondary])
  }

  /// The prompt, the mark of a required question after it, and `tail` in quiet text. The
  /// prompt of a question that is not the current one in a list is plain.
  private mutating func putPrompt(
    _ question: QuestionsControlItem, indent: Int = 0, isCurrent: Bool = true,
    tail: String? = nil
  ) {
    let style = isCurrent ? promptStyle : roles[.primary]
    var lines = Self.wrap(question.prompt ?? "", width - indent)
    if lines == [""] {
      lines = []
    }
    var column = indent
    for (number, text) in lines.enumerated() {
      if number > 0 {
        rows += 1
      }
      put(text, column: indent, style: style)
      column = indent + cellWidth(of: text)
    }
    func append(_ text: String, gap: Int, style: Style) {
      var at = column == indent ? indent : column + gap
      if at + cellWidth(of: text) > width {
        rows += 1
        at = indent
      }
      put(text, column: at, style: style)
      column = at + cellWidth(of: text)
    }
    if question.required == true {
      append(GlyphMark.required.glyph(in: charset).text, gap: 1, style: roles[.error])
    }
    if let tail {
      append(tail, gap: 2, style: roles[.secondary])
    }
    if column > indent {
      rows += 1
    }
  }

  private mutating func putDescription(_ question: QuestionsControlItem, indent: Int) {
    guard let description = question.description, !description.isEmpty else {
      return
    }
    for text in Self.wrap(description, width - indent) {
      put(text, column: indent, style: roles[.secondary])
      rows += 1
    }
  }

  /// The cells of the mark before a choice.
  private func markWidth(_ question: QuestionsControlItem) -> Int {
    let mark: GlyphMark = question.multi == true ? .checkboxOff : .radioOff
    return cellWidth(of: mark.glyph(in: charset).text)
  }

  /// The number that picks a choice, for the first nine, as the chip of a key.
  private mutating func putNumber(_ number: Int, column: Int) {
    guard number < 9 else {
      return
    }
    var style = roles[.primary]
    if roles.inputs.tier != .monochrome {
      style = style.merging(roles[.surface])
    }
    put(" \(number + 1) ", column: column, style: style)
  }

  /// A choice's number, mark and label from `indent`, with the label in `lines`.
  private mutating func putChoice(
    _ choice: QuestionsControlChoice, number: Int, of question: QuestionsControlItem,
    isTicked: Bool,
    column: Int, lines: [String]
  ) {
    putNumber(number, column: column)
    putMark(question, isTicked: isTicked, column: column + 5)

    var style = roles[.primary]
    if sheet.isFocused, cursor == .choice(choice.value) {
      style = roles[.focus]
      style.attributes.insert(.bold)
      style.underlineStyle = .single
    }
    let labelColumn = column + 6 + markWidth(question)
    for (row, text) in lines.enumerated() {
      if row > 0 {
        rows += 1
      }
      put(text, column: labelColumn, style: style)
    }
  }

  /// The radio button or the box of one line of `question`.
  private mutating func putMark(
    _ question: QuestionsControlItem, isTicked: Bool, column: Int
  ) {
    let mark: GlyphMark
    if question.multi == true {
      mark = isTicked ? .checkboxOn : .checkboxOff
    } else {
      mark = isTicked ? .radioOn : .radioOff
    }
    var style = roles[isTicked ? .accent : .secondary]
    if isTicked, question.multi != true {
      style.attributes.insert(.bold)
    }
    put(mark.glyph(in: charset).text, column: column, style: style)
  }

  private mutating func putChoices(
    _ question: QuestionsControlItem, indent: Int, form: ChoiceForm
  ) {
    guard !question.choices.isEmpty else {
      return
    }
    let ticks = Set(sheet.model.ticks(of: question))
    // The number and its cells, the mark, and the blank after it.
    let lead = 6 + markWidth(question)
    let labels = question.choices.map { Self.oneLine($0.label ?? $0.value) }
    let widths = labels.map { cellWidth(of: $0) }
    let labelColumn = indent + lead

    if form == .chips {
      let total = widths.reduce(0) { $0 + $1 + lead } + 3 * (widths.count - 1)
      if indent + total <= width {
        var column = indent
        for (number, choice) in question.choices.enumerated() {
          putChoice(
            choice, number: number, of: question,
            isTicked: ticks.contains(choice.value), column: column,
            lines: [labels[number]])
          let size = lead + widths[number]
          areas.append(
            Area(
              target: .choice(choice.value),
              rect: Rect(column: column, row: rows, columns: size, rows: 1),
              name: labels[number]))
          column += size + 3
        }
        rows += 1
        return
      }
    }

    let detailColumn = labelColumn + (widths.max() ?? 0) + 4
    let isBeside = question.choices.allSatisfy { choice in
      choice.detail.map { detailColumn + cellWidth(of: Self.oneLine($0)) <= width }
        ?? true
    }
    for (number, choice) in question.choices.enumerated() {
      let first = rows
      putChoice(
        choice, number: number, of: question, isTicked: ticks.contains(choice.value),
        column: indent, lines: Self.wrap(labels[number], width - labelColumn))
      if form == .rows, let detail = choice.detail.map(Self.oneLine), !detail.isEmpty {
        if isBeside {
          put(detail, column: detailColumn, style: roles[.secondary])
        } else {
          for text in Self.wrap(detail, width - labelColumn) {
            rows += 1
            put(text, column: labelColumn, style: roles[.secondary])
          }
        }
      }
      rows += 1
      areas.append(
        Area(
          target: .choice(choice.value),
          rect: Rect(
            column: indent, row: first, columns: width - indent, rows: rows - first),
          name: labels[number]))
    }
  }

  /// The line of the written answer, from the choices' labels to the right edge, as far
  /// as forty cells, after the number that follows the choices' own.
  private mutating func putLine(_ question: QuestionsControlItem, indent: Int) {
    guard let other = question.other else {
      return
    }
    let column = question.choices.isEmpty ? indent : indent + 6 + markWidth(question)
    let columns = max(min(width - column, 40), 0)
    let rect = Rect(column: column, row: rows, columns: columns, rows: 1)
    line = rect
    lineQuestion = question.id
    var area = rect
    if !question.choices.isEmpty {
      // Ticked while what is written is part of the answer.
      let isCounted =
        sheet.model.text(of: question) != nil
        && !sheet.model.isTextSetAside(of: question)
      putMark(question, isTicked: isCounted, column: indent + 5)
    }
    if !question.choices.isEmpty, question.choices.count < 9 {
      putNumber(question.choices.count, column: indent)
      area = Rect(
        column: indent, row: rows, columns: max(column + columns - indent, 0), rows: 1)
    }
    areas.append(Area(target: .line, rect: area, name: "\(question.id).other"))
    if !sheet.inputs.contains(question.id) {
      let written = sheet.model.text(of: question)
      let text = CellText.cut(
        Self.oneLine(written ?? other.placeholder ?? ""), to: columns - 2,
        mark: charset.truncationMark)
      put(text, column: column + 1, style: roles[written == nil ? .secondary : .primary])
    }
    rows += 1
  }

  /// A question of a list that has an answer and is not the current one.
  private mutating func putAnswered(_ question: QuestionsControlItem) {
    let tick = IconName.check.glyph(in: charset).text
    put(tick, column: 0, style: roles[.success])
    let indent = cellWidth(of: tick) + 1
    let labels = Dictionary(
      question.choices.map { ($0.value, $0.label ?? $0.value) }
    ) { first, _ in first }
    // A written text that reads like the name of a choice stays itself.
    var values = sheet.model.ticks(of: question).map { labels[$0] ?? $0 }
    if let text = sheet.model.countedText(of: question) {
      values.append(text)
    }
    let said = Self.oneLine(values.joined(separator: ", "))
    // Without a prompt, a program that describes its questions knows one by its id.
    let prompt = Self.oneLine(
      question.prompt ?? (sheet.model.isBound ? "" : question.id))
    let column = prompt.isEmpty ? indent : indent + cellWidth(of: prompt) + 2
    if column + cellWidth(of: said) <= width {
      put(prompt, column: indent, style: roles[.secondary])
      put(said, column: column, style: roles[.primary])
      rows += 1
      return
    }
    for text in Self.wrap(prompt, width - indent) {
      put(text, column: indent, style: roles[.secondary])
      rows += 1
    }
    for text in Self.wrap(said, width - indent) {
      put(text, column: indent, style: roles[.primary])
      rows += 1
    }
  }

  /// What the keys of the inline look do for `question`.
  private func help(for question: QuestionsControlItem, isWriting: Bool) -> String {
    let count = question.choices.count
    var ownAnswerKey: String?
    if count > 0, question.other != nil {
      let arrow = charset == .ascii ? wording.downKey : "↓"
      ownAnswerKey = count < 9 ? "\(count + 1)" : arrow
    }
    let leaveKey = isWriting ? wording.pageDownKey : "]"
    let goesOnByKey =
      sheet.model.canBeLeftOut(question) && !sheet.model.offersSkip(question)
      && question.id != sheet.items.last?.id
    return wording.hint(
      Wording.Questions.Hint(
        choices: min(count, 9), ticks: question.multi == true,
        ownAnswerKey: ownAnswerKey,
        skipKey: sheet.model.offersSkip(question) ? leaveKey : nil,
        nextKey: goesOnByKey ? leaveKey : nil))
  }
}

// MARK: - Buttons

extension QuestionsFigures {
  private func button(
    _ title: String, key: String, role: ButtonRole? = nil, isOn: Bool = true
  ) -> Button {
    var button = Button(title, role: role).keyboardShortcut(key)
    // The buttons a questionnaire draws itself keep the look it gives them.
    button.ownStyle = .automatic
    guard isOn, environment.isEnabled else {
      // A switched-off button names no key: its key does nothing or something other than
      // the label says, and a bracket key beside the caps reads as part of them.
      button.blanksKey = true
      // In the `steps` look the buttons stand beside keys that are brackets, so a lone
      // bracket of a disabled button reads as a stray key. Blank ends need the fill that
      // still shows a button: without one, and in ASCII, the brackets stay.
      button.blanksEnds =
        environment.isEnabled && sheet.look == .steps && charset != .ascii
        && roles[.surface].background != .default
      return button.disabled()
    }
    return button
  }

  /// A button that leaves the question, and the cells it stands in. Its bracket is text
  /// in the written answer, and in ASCII reads as part of the button's frame, so both
  /// show the page key. It takes the cells of the wider of the two, so the row stays as
  /// it is.
  private func turnButton(
    _ title: String, _ bracket: String, or pageKey: String, isOn: Bool = true
  ) -> (button: Button, width: Int) {
    let onChoice = button(title, key: bracket, isOn: isOn)
    let onLine = button(title, key: pageKey, isOn: isOn)
    return (
      isWriting || charset == .ascii ? onLine : onChoice,
      max(buttonWidth(onChoice), buttonWidth(onLine))
    )
  }

  private func nextButton(_ index: Int) -> Button {
    let title =
      index == sheet.items.count - 1 ? sheet.submit ?? wording.submit : wording.next
    return button(title, key: "enter", role: .primary, isOn: sheet.model.canGoOn)
  }

  private func buttonEnvironment(isHovered: Bool) -> EnvironmentValues {
    var environment = environment
    environment.nodeProps = CommonProps()
    environment.hoveredPart = isHovered ? 0 : nil
    return environment
  }

  private func buttonWidth(_ button: Button) -> Int {
    button.width(in: buttonEnvironment(isHovered: false))
  }

  /// Draws `button` from `column` and gives the column after it.
  private mutating func put(
    _ button: Button, for target: QuestionsTarget, column: Int
  ) -> Int {
    let number = areas.count { $0.target.isButton }
    let cells = button.cells(
      in: buttonEnvironment(isHovered: button.disabled == nil && sheet.hovered == number))
    var end = column
    for run in cells.runs {
      put(run.text, column: end, style: run.style)
      end += run.width
    }
    areas.append(
      Area(
        target: target,
        rect: Rect(column: column, row: rows, columns: end - column, rows: 1),
        name: button.title ?? ""))
    return end
  }
}
