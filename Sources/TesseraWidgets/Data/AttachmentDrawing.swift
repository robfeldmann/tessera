import TesseraCore
import TesseraLayout
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore

/// What an attachment shows, as its props say it.
struct AttachmentFigures: Equatable, Sendable {
  var variant: AttachmentVariant
  var name: String
  /// The type in capitals, four characters at most, or the word for a file whose type
  /// nothing tells.
  var type: String
  var state: AttachmentState
  /// The meta line: the program's words, else the size.
  var meta: String?
  /// What is under way, in words.
  var activity = ""
  /// How far the file has got, from 0 to 1, while it is under way and the program says.
  var progress: Double?
  var error: String
  /// The buttons in their order: those of the program, `Retry` and the ×.
  var buttons: [AttachmentButton]

  private var isBusy: Bool {
    state == .uploading || state == .processing
  }

  private var percent: String {
    "\(Int(((progress ?? 0) * 100 + 1e-6).rounded(.down)))%"
  }

  /// The type of a file `name`, of the MIME type `mime`, whose extension is `ext`; `nil` when
  /// none of them tells it.
  static func type(ext: String?, name: String, mime: String?) -> String? {
    var found = ext.map { String($0.drop { $0 == "." }) } ?? ""
    if found.isEmpty {
      let last = name.split { $0 == "/" || $0 == "\\" }.last ?? ""
      if let dot = last.lastIndex(of: "."), dot != last.startIndex {
        found = String(last[last.index(after: dot)...])
      }
    }
    if found.isEmpty, let mime, let slash = mime.firstIndex(of: "/") {
      let subtype = mime[mime.index(after: slash)...].prefix { $0 != ";" && $0 != "+" }
      switch subtype {
      case "javascript": found = "js"
      case "jpeg": found = "jpg"
      case "markdown": found = "md"
      case "plain": found = "txt"
      default: found = String(subtype.drop { $0 == "x" || $0 == "-" })
      }
    }
    return found.isEmpty ? nil : String(found.uppercased().prefix(4))
  }
}

/// A button of an attachment.
struct AttachmentButton: Equatable, Sendable {
  var action: ActionName
  /// The words of a button that has no icon to draw.
  var title: String
  var icon: IconName?
  /// Whether this is the ×, which draws bare rather than as a button.
  var isRemove = false

  /// What the button draws in `charset`, and whether it is words.
  func face(in charset: Charset) -> (text: String, isWords: Bool) {
    if isRemove {
      return (charset == .ascii ? "x" : "×", false)
    }
    if let glyph = icon?.glyph(in: charset), !glyph.isNone {
      return (glyph.text, false)
    }
    return (title, true)
  }
}

// MARK: - Plan

/// What a run of an attachment's cells draws in.
enum AttachmentInk: Equatable, Sendable {
  case accent
  case badge
  case buttonIcon
  case buttonLabel
  case capLeading
  case capTrailing
  case error
  case linkedName
  case name
  case pillAction
  case pillError
  case pillFill
  case pillMark
  case pillName
  case pillRemove
  case pillSuccess
  case quiet
  case success
  case tileBorder
  case tileFill
  case track
}

struct AttachmentRun: Equatable, Sendable {
  var column: Int
  var row: Int
  var text: String
  var ink: AttachmentInk
  var spins = false
  /// The button these cells belong to, whose words underline under the pointer.
  var button: Int?
}

/// Where each part of an attachment goes, and the cells each button answers.
struct AttachmentPlan: Equatable, Sendable {
  var runs: [AttachmentRun] = []
  var targets: [(button: Int, rect: Rect)] = []
  var columns = 0
  var rows = 0

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.runs == rhs.runs && lhs.columns == rhs.columns && lhs.rows == rhs.rows
      && lhs.targets.elementsEqual(rhs.targets) { $0 == $1 }
  }

  @discardableResult
  mutating func write(
    _ text: String, _ ink: AttachmentInk, column: Int, row: Int, spins: Bool = false,
    button: Int? = nil
  ) -> Int {
    let width = cellWidth(of: text)
    runs.append(
      AttachmentRun(
        column: column, row: row, text: text, ink: ink, spins: spins, button: button))
    columns = max(columns, column + width)
    rows = max(rows, row + 1)
    return width
  }

  mutating func target(_ button: Int, column: Int, row: Int, width: Int) {
    targets.append((button, Rect(column: column, row: row, columns: width, rows: 1)))
  }

  /// The button holding `position`.
  func button(at position: TerminalPosition) -> Int? {
    targets.first { $0.rect.contains(position) }?.button
  }
}

/// A part of an attachment that moves to the next row as a whole.
private enum AttachmentPiece {
  /// The bar of a file under way, and the cells it takes.
  case bar(Double, cells: Int = AttachmentFigures.barCells.upperBound)
  case button(Int)
  /// A mark, then words that wrap under their own first letter.
  case words(
    mark: (text: String, ink: AttachmentInk, spins: Bool)?, String, AttachmentInk)

  var hasLineBreak: Bool {
    guard case .words(_, let text, _) = self else {
      return false
    }
    return text.contains(where: \.isNewline)
  }
}

extension AttachmentFigures {
  /// The cells the tile's picture takes.
  static let pictureRect = Rect(column: 0, row: 0, columns: 16, rows: 4)

  /// The cells of a bar: 12, and as few as the 4 a progress bar keeps, where that leaves
  /// what follows it on its row.
  static let barCells = 4...12

  private var pillMark: (text: String, ink: AttachmentInk, spins: Bool)? {
    switch state {
    case .idle: nil
    case .uploading, .processing: (" ", .pillMark, true)
    case .done, .error: ("", state == .done ? .pillSuccess : .pillError, false)
    }
  }

  private var spinner: (text: String, ink: AttachmentInk, spins: Bool) {
    (" ", .accent, true)
  }

  /// The plan of the attachment in a place `width` cells wide, `nil` for as wide as it
  /// likes. `charset` and `isFilled`, whether `surface` paints, choose the glyphs; no
  /// cell moves with them but those of an icon.
  func plan(width: Int?, charset: Charset, isFilled: Bool) -> AttachmentPlan {
    let limit = max(width ?? .max, 0)
    let brackets = charset == .ascii || !isFilled
    var plan: AttachmentPlan
    switch variant {
    case .chip: plan = chip(limit: limit, charset: charset, brackets: brackets)
    case .pill: plan = pill(limit: limit, charset: charset, brackets: brackets)
    case .tile: plan = tile(charset: charset, brackets: brackets)
    }
    // A tile keeps its 16 columns in any place.
    if variant != .tile {
      plan.columns = min(plan.columns, limit)
    }
    return plan
  }

  private func errorMark(_ charset: Charset) -> String {
    charset == .ascii ? "[!!]" : "✘"
  }

  private func doneMark(_ charset: Charset) -> String {
    charset == .ascii ? "[ok]" : "✔"
  }

  private func dot(_ charset: Charset) -> String {
    charset == .ascii ? ", " : " · "
  }

  /// `name` cut in the middle to `room` cells, with its extension whole where one cell of the
  /// name still fits before the mark.
  private func cutName(_ name: String, to room: Int, charset: Charset) -> String {
    let mark = charset.cutMark
    let shown = CellText.cutMiddle(name, to: room, mark: mark)
    guard shown != name, let dot = name.lastIndex(of: "."), dot != name.startIndex else {
      return shown
    }
    let ext = String(name[dot...])
    let head = room - cellWidth(of: ext)
    guard !shown.hasSuffix(ext), head > cellWidth(of: mark) else {
      return shown
    }
    return CellText.cut(String(name[..<dot]), to: head, mark: mark) + ext
  }

  // MARK: Chip

  private func status(charset: Charset) -> [AttachmentPiece] {
    switch state {
    case .idle:
      return meta.map { [.words(mark: nil, $0, .quiet)] } ?? []
    case .done:
      return [.words(mark: (doneMark(charset), .success, false), meta ?? "", .quiet)]
    case .uploading:
      guard let progress else {
        return [.words(mark: spinner, activity, .quiet)]
      }
      return [
        .words(mark: nil, "\(activity)\(dot(charset))\(percent)", .quiet), .bar(progress),
      ]
    case .processing:
      guard let progress else {
        return [.words(mark: spinner, activity, .quiet)]
      }
      return [
        .words(mark: spinner, "\(activity)\(dot(charset))\(percent)", .quiet),
        .bar(progress),
      ]
    case .error:
      return [.words(mark: (errorMark(charset), .error, false), error, .error)]
    }
  }

  private func width(of piece: AttachmentPiece, charset: Charset) -> Int {
    switch piece {
    case .words(let mark, let text, _):
      let lead = mark.map { cellWidth(of: $0.text) } ?? 0
      return text.isEmpty ? lead : lead + (mark == nil ? 0 : 1) + cellWidth(of: text)
    case .bar(_, let cells):
      return cells
    case .button(let index):
      let face = buttons[index].face(in: charset)
      return cellWidth(of: face.text) + (buttons[index].isRemove ? 0 : 2)
    }
  }

  private func joinedWidth(of pieces: [AttachmentPiece], charset: Charset) -> Int {
    pieces.reduce(0) { $0 + width(of: $1, charset: charset) }
      + 2 * max(pieces.count - 1, 0)
  }

  /// `pieces` with the bar as much shorter as it takes for them and the buttons after it to
  /// stand in `room` cells on one row, or unchanged where its least is still too long or
  /// no button follows.
  private func fitting(
    _ pieces: [AttachmentPiece], within room: Int, charset: Charset
  ) -> [AttachmentPiece] {
    let excess = joinedWidth(of: pieces, charset: charset) - room
    guard excess > 0, excess < Self.barCells.count, !buttons.isEmpty else {
      return pieces
    }
    return pieces.map { piece in
      guard case .bar(let progress, let cells) = piece else {
        return piece
      }
      return .bar(progress, cells: cells - excess)
    }
  }

  private func bar(
    _ progress: Double, cells: Int = AttachmentFigures.barCells.upperBound, column: Int,
    row: Int, charset: Charset, in plan: inout AttachmentPlan
  ) {
    let filled = Int(progress * Double(cells))
    let full = String(repeating: charset == .ascii ? "#" : "█", count: filled)
    let empty = String(repeating: charset == .ascii ? "." : "░", count: cells - filled)
    plan.write(full, .accent, column: column, row: row)
    plan.write(empty, .track, column: column + filled, row: row)
  }

  /// Writes the button `index` at `column`: a small button, its title cut where its caps
  /// would pass `limit`, or the bare ×.
  private func button(
    _ index: Int, column: Int, row: Int, limit: Int, charset: Charset, brackets: Bool,
    in plan: inout AttachmentPlan
  ) {
    let face = buttons[index].face(in: charset)
    var end = column
    if buttons[index].isRemove {
      end += plan.write(face.text, .quiet, column: end, row: row, button: index)
    } else {
      let caps = CapShape.squared.caps(in: brackets ? .ascii : charset)
      end += plan.write(caps.leading, .capLeading, column: end, row: row)
      let text = CellText.cut(
        face.text, to: max(limit - column - 2, 1), mark: charset.cutMark)
      end += plan.write(
        text, face.isWords ? .buttonLabel : .buttonIcon, column: end, row: row,
        button: face.isWords ? index : nil)
      end += plan.write(caps.trailing, .capTrailing, column: end, row: row)
    }
    plan.target(index, column: column, row: row, width: end - column)
  }

  /// Writes `pieces` from `column` of `row` on, a piece that does not fit starting the
  /// next row, and returns the row after the last.
  private func flow(
    _ pieces: [AttachmentPiece], column: Int, row: Int, limit: Int, charset: Charset,
    brackets: Bool, in plan: inout AttachmentPlan
  ) -> Int {
    var row = row
    var x = column
    // Words that wrapped leave the next piece a row of its own.
    var isAfterWrap = false
    for piece in pieces {
      let width = width(of: piece, charset: charset)
      var start = x == column ? x : x + 2
      if isAfterWrap || (x > column && start + width > limit) {
        row += 1
        start = column
        isAfterWrap = false
      }
      switch piece {
      case .words(let mark, let text, let ink):
        var textStart = start
        if let mark {
          plan.write(mark.text, mark.ink, column: start, row: row, spins: mark.spins)
          textStart += cellWidth(of: mark.text) + 1
        }
        x = start + width
        guard !text.isEmpty else {
          continue
        }
        let room = limit == .max ? Int.max : max(limit - textStart, 1)
        let lines = CalendarText.wrap(text, width: room)
        for (index, line) in lines.enumerated() {
          plan.write(line, ink, column: textStart, row: row + index)
        }
        if lines.count > 1 {
          row += lines.count - 1
          isAfterWrap = true
        }
      case .bar(let progress, let cells):
        bar(
          progress, cells: cells, column: start, row: row, charset: charset, in: &plan)
        x = start + width
      case .button(let index):
        button(
          index, column: start, row: row, limit: limit, charset: charset,
          brackets: brackets, in: &plan)
        x = start + width
      }
    }
    return row + 1
  }

  private func chip(limit: Int, charset: Charset, brackets: Bool) -> AttachmentPlan {
    var plan = AttachmentPlan()
    let badge = brackets ? "[\(type)]" : " \(type) "
    let badgeWidth = plan.write(badge, .badge, column: 0, row: 0)
    let nameColumn = name.isEmpty ? badgeWidth + 2 : max(7, badgeWidth + 2)
    let nameEnd = name.isEmpty ? badgeWidth : nameColumn + cellWidth(of: name)
    let status = status(charset: charset)
    let all = status + buttons.indices.map(AttachmentPiece.button)
    let inline = fitting(all, within: limit - nameEnd - 2, charset: charset)
    let fitsOneRow =
      nameEnd <= limit
      && (all.isEmpty || nameEnd + 2 + joinedWidth(of: inline, charset: charset) <= limit)
      && !name.contains(where: \.isNewline) && !all.contains(where: \.hasLineBreak)
    if fitsOneRow {
      if !name.isEmpty {
        plan.write(name, .name, column: nameColumn, row: 0)
      }
      if !all.isEmpty {
        _ = flow(
          inline, column: nameEnd + 2, row: 0, limit: limit, charset: charset,
          brackets: brackets, in: &plan)
      }
      return plan
    }
    // Where the name's column leaves no room for a button, under fourteen columns for most,
    // everything under the badge starts at the edge.
    let buttonRoom = buttons.indices.reduce(7) {
      max($0, width(of: .button($1), charset: charset))
    }
    let indent = limit - nameColumn < buttonRoom ? 0 : nameColumn
    let room = max(limit - indent, 1)
    // A chip is drawn at the width it measures, which has to choose the same indent.
    if indent > 0 {
      plan.columns = max(plan.columns, nameColumn + buttonRoom)
    }
    var row = 1
    if !name.isEmpty {
      let top = indent == 0 ? 1 : 0
      let lines = CalendarText.wrap(name, width: room)
      for (index, line) in lines.enumerated() {
        plan.write(line, .name, column: indent, row: top + index)
      }
      row = top + lines.count
    }
    let below = fitting(all, within: room, charset: charset)
    if joinedWidth(of: below, charset: charset) <= room {
      if !below.isEmpty {
        _ = flow(
          below, column: indent, row: row, limit: limit, charset: charset,
          brackets: brackets, in: &plan)
      }
    } else {
      if !status.isEmpty {
        row = flow(
          status, column: indent, row: row, limit: limit, charset: charset,
          brackets: brackets, in: &plan)
      }
      if !buttons.isEmpty {
        _ = flow(
          buttons.indices.map(AttachmentPiece.button), column: indent, row: row,
          limit: limit, charset: charset, brackets: brackets, in: &plan)
      }
    }
    return plan
  }

  // MARK: Pill

  private func pill(limit: Int, charset: Charset, brackets: Bool) -> AttachmentPlan {
    var plan = AttachmentPlan()
    let caps = CapShape.squared.caps(in: brackets ? .ascii : charset)
    var mark = pillMark
    if state == .done {
      mark?.text = doneMark(charset)
    } else if state == .error {
      mark?.text = errorMark(charset)
    }
    let faces = buttons.map { $0.face(in: charset) }
    let lead = mark.map { cellWidth(of: $0.text) + 1 } ?? 0
    let tail = faces.reduce(0) { $0 + 2 + cellWidth(of: $1.text) }
    let label = name.isEmpty ? type : name
    // Where the buttons would leave the name fewer than four cells, they go under the reason.
    let areButtonsInside =
      limit == .max || limit - 2 - lead - tail >= min(4, cellWidth(of: label))
    let room =
      limit == .max ? 23 : min(23, limit - 2 - lead - (areButtonsInside ? tail : 0))
    let shown = cutName(label, to: max(room, 1), charset: charset)

    var x = plan.write(caps.leading, .capLeading, column: 0, row: 0)
    if let mark {
      x += plan.write(mark.text, mark.ink, column: x, row: 0, spins: mark.spins)
      x += plan.write(" ", .pillFill, column: x, row: 0)
    }
    x += plan.write(shown, .pillName, column: x, row: 0)
    for (index, face) in faces.enumerated() where areButtonsInside {
      x += plan.write("  ", .pillFill, column: x, row: 0)
      let ink: AttachmentInk = buttons[index].isRemove ? .pillRemove : .pillAction
      let width = plan.write(
        face.text, ink, column: x, row: 0,
        button: face.isWords ? index : nil)
      plan.target(index, column: x, row: 0, width: width)
      x += width
    }
    plan.write(caps.trailing, .capTrailing, column: x, row: 0)

    var row = 1
    if state == .error {
      let room = limit == .max ? Int.max : max(limit - 1, 1)
      for line in CalendarText.wrap(error, width: room) {
        plan.write(line, .error, column: 1, row: row)
        row += 1
      }
    }
    if !areButtonsInside, !buttons.isEmpty {
      let widest = buttons.indices.reduce(0) {
        max($0, width(of: .button($1), charset: charset))
      }
      _ = flow(
        buttons.indices.map(AttachmentPiece.button),
        column: max(0, min(1, limit - widest)),
        row: row, limit: limit, charset: charset, brackets: brackets, in: &plan)
    }
    return plan
  }

  // MARK: Tile

  private func tile(charset: Charset, brackets: Bool) -> AttachmentPlan {
    var plan = AttachmentPlan()
    let ascii = charset == .ascii
    if brackets {
      let edge = String(repeating: ascii ? "-" : "─", count: 14)
      let side = ascii ? "|" : "│"
      plan.write(
        (ascii ? "+" : "╭") + edge + (ascii ? "+" : "╮"), .tileBorder, column: 0, row: 0)
      for row in 1...2 {
        plan.write(side, .tileBorder, column: 0, row: row)
        plan.write(side, .tileBorder, column: 15, row: row)
      }
      plan.write(
        (ascii ? "+" : "╰") + edge + (ascii ? "+" : "╯"), .tileBorder, column: 0, row: 3)
    } else {
      for row in 0..<4 {
        plan.write(String(repeating: " ", count: 16), .tileFill, column: 0, row: row)
      }
    }
    let type = CellText.cut(type, to: 14, mark: charset.cutMark)
    plan.write(type, .badge, column: (16 - cellWidth(of: type)) / 2, row: 1)

    // The name row: a mark for how the file ended, the name, the ×.
    var x = 0
    if state == .error {
      x += plan.write(errorMark(charset), .error, column: 0, row: 4) + 1
    } else if state == .done {
      x += plan.write(doneMark(charset), .success, column: 0, row: 4) + 1
    }
    let remove = buttons.firstIndex(where: \.isRemove)
    let label = name.isEmpty ? type : name
    let room = 16 - x - (remove == nil ? 0 : 3)
    x += plan.write(
      cutName(label, to: max(room, 1), charset: charset), .name, column: x, row: 4)
    if let remove {
      button(
        remove, column: x + 2, row: 4, limit: 16, charset: charset, brackets: brackets,
        in: &plan)
    }

    var row = 5
    switch state {
    case .idle, .done:
      break
    case .uploading, .processing:
      if state == .processing || progress == nil {
        plan.write(spinner.text, spinner.ink, column: 0, row: row, spins: true)
        for line in CalendarText.wrap(activity, width: 14) {
          plan.write(line, .quiet, column: 2, row: row)
          row += 1
        }
      }
      if let progress {
        bar(progress, column: 0, row: row, charset: charset, in: &plan)
        let text = percent
        plan.write(text, .quiet, column: 16 - cellWidth(of: text), row: row)
      }
    case .error:
      for line in CalendarText.wrap(error, width: 16) {
        plan.write(line, .error, column: 0, row: row)
        row += 1
      }
      if let retry = buttons.firstIndex(where: { $0.action == "retry" }) {
        button(
          retry, column: 0, row: row, limit: 16, charset: charset, brackets: brackets,
          in: &plan)
      }
    }
    plan.columns = 16
    return plan
  }
}

// MARK: - Drawing

/// Where the cursor of a focused attachment is: on a button, among
/// ``AttachmentFigures/buttons``, or on the file's name.
enum AttachmentFocus: Equatable, Sendable {
  case button(Int)
  case name
}

/// The cells of an attachment.
struct AttachmentLeaf: Equatable, _TickingLeaf {
  typealias Body = Never

  var figures: AttachmentFigures
  /// The button the pointer rests on, as ``AttachmentPlan/targets`` counts it.
  var hovered: Int?
  /// Where the cursor of a focused attachment is.
  var focus: AttachmentFocus?
  var link: String?
  /// Whether the tile's picture takes the type's rows, which the cells then leave to it.
  var hasPicture: Bool

  /// The row of the plan the cells begin at.
  private var firstRow: Int {
    hasPicture ? AttachmentFigures.pictureRect.size.rows : 0
  }

  private func plan(width: Int?, environment: EnvironmentValues) -> AttachmentPlan {
    figures.plan(
      width: width, charset: environment.charset,
      isFilled: environment.styleRoles[.surface].chipCaps != nil)
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let plan = plan(width: proposal.width, environment: environment)
    return TerminalSize(columns: plan.columns, rows: max(plan.rows - firstRow, 0))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let plan = plan(width: region.bounds.size.columns, environment: environment)
    let styles = AttachmentStyles(environment: environment, link: link)
    let base = environment.defaultStyle
    let hoveredButton = hovered.flatMap {
      plan.targets.indices.contains($0) ? plan.targets[$0].button : nil
    }
    var button: Rect?
    if case .button(let index) = focus {
      button = plan.targets.first { $0.button == index }?.rect
    }
    // A chip without a name has its badge alone to stand for the file.
    let isBadgeTheName = figures.name.isEmpty && figures.variant == .chip
    for run in plan.runs where run.row >= firstRow {
      var isFocused =
        button?.contains(TerminalPosition(column: run.column, row: run.row)) == true
      if focus == .name {
        isFocused =
          switch run.ink {
          case .badge: isBadgeTheName
          case .name, .pillName: true
          default: false
          }
      }
      var style = base.merging(isFocused ? styles.focused(run.ink) : styles[run.ink])
      if let hoveredButton, run.button == hoveredButton, run.ink != .quiet,
        run.ink != .pillRemove
      {
        style.underlineStyle = .single
      }
      let position = TerminalPosition(column: run.column, row: run.row - firstRow)
      switch run.ink {
      // Loose words: the cells between them keep what is behind them.
      case .error,
        .quiet where !isFocused:
        region.writeWords(run.text, at: position, style: style)
      case .name where link == nil && !isFocused:
        region.writeWords(run.text, at: position, style: style)
      default:
        region.write(run.text, at: position, style: style)
      }
      if run.spins {
        region.write(
          SpinnerFrames.braille.currentFrame(in: environment).text, at: position,
          style: style)
      }
    }
  }

  func tickRequirement(
    state: Void, size: TerminalSize, environment: EnvironmentValues
  ) -> TickRequirement {
    plan(width: size.columns, environment: environment).runs.contains(where: \.spins)
      ? SpinnerFrames.braille.tickRequirement(in: environment) : .none
  }
}

/// The style of each ``AttachmentInk`` here.
private struct AttachmentStyles {
  private let roles: StyleRoles
  private let palette: ButtonPalette
  private let ends: (caps: Caps, leading: Style, trailing: Style)
  /// Whether the buttons end in brackets, which the focus chip takes in, not half blocks.
  private let isBracketed: Bool
  private let link: Hyperlink?

  init(environment: EnvironmentValues, link: String?) {
    roles = environment.styleRoles
    palette = ButtonPalette.make(.standard, group: nil, roles: roles)
    ends = palette.ends(in: environment.charset)
    isBracketed = environment.charset == .ascii || roles[.surface].chipCaps == nil
    self.link = link.flatMap { try? Hyperlink(uri: $0) }
  }

  /// The style of `ink` in the part under the cursor, a `solid(focus)` chip.
  func focused(_ ink: AttachmentInk) -> Style {
    var chip = roles.solid(.focus)
    // The name stays a link under the cursor.
    if ink == .name || ink == .pillName {
      chip.hyperlink = link
    }
    guard !isBracketed, let caps = chip.chipCaps else {
      return chip
    }
    return switch ink {
    case .capLeading: caps.ending(.openingBracket)
    case .capTrailing: caps.ending(.closingBracket)
    default: chip
    }
  }

  subscript(_ ink: AttachmentInk) -> Style {
    let surface = roles[.surface]
    switch ink {
    case .accent: return roles[.accent]
    case .badge: return roles[.primary].merging(surface)
    case .buttonIcon: return palette.icon
    case .buttonLabel: return palette.label
    case .capLeading: return ends.leading
    case .capTrailing: return ends.trailing
    case .error: return roles[.error]
    case .linkedName:
      var style = roles[.accent].merging(Style(underlineStyle: .single))
      style.hyperlink = link
      return style
    case .name: return link == nil ? roles[.primary] : self[.linkedName]
    case .pillAction:
      return roles[.primary].merging(surface).merging(Style(attributes: .bold))
    case .pillError: return roles[.error].merging(surface)
    case .pillFill: return surface
    case .pillMark: return roles[.accent].merging(surface)
    case .pillName: return self[.name].merging(surface)
    case .pillRemove: return roles[.secondary].merging(surface)
    case .pillSuccess: return roles[.success].merging(surface)
    case .quiet: return roles[.secondary]
    case .success: return roles[.success]
    case .tileBorder: return roles[.border]
    case .tileFill: return surface
    case .track: return roles[.border]
    }
  }
}

// MARK: - Picture

/// Lays the picture of a tile in the middle of the rows above its cells.
struct AttachmentPictureLayout: Equatable, Layout {
  var size: PictureSize

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let cells = subviews[subviews.startIndex].sizeThatFits(proposal)
    return TerminalSize(
      columns: cells.columns,
      rows: cells.rows + AttachmentFigures.pictureRect.size.rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let place = AttachmentFigures.pictureRect.size
    let drawn = PictureFit(
      width: size.width, height: size.height,
      in: ProposedSize(width: place.columns, height: place.rows)
    ).drawn
    let cells = Rect(
      column: bounds.origin.column, row: bounds.origin.row + place.rows,
      columns: bounds.size.columns, rows: max(bounds.size.rows - place.rows, 0))
    let rect = Rect(
      column: bounds.origin.column + (place.columns - drawn.columns) / 2,
      row: bounds.origin.row + (place.rows - drawn.rows) / 2, columns: drawn.columns,
      rows: drawn.rows)
    subviews[subviews.startIndex].place(
      at: cells.origin, proposal: proposal, clip: cells)
    subviews[subviews.index(after: subviews.startIndex)].place(
      at: rect.origin, proposal: ProposedSize(width: drawn.columns, height: drawn.rows),
      clip: rect.intersection(bounds)
        ?? Rect(origin: bounds.origin, size: TerminalSize(columns: 0, rows: 0)))
  }
}

/// A picture in half blocks, filling the cells it is given.
struct AttachmentPlate: Equatable, LeafView {
  var pixels: PixelBuffer
  var size: PictureSize

  func makeState() -> ScaledPicture { ScaledPicture() }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout ScaledPicture, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion, state: inout ScaledPicture,
    environment: EnvironmentValues
  ) {
    let area = region.bounds.size
    let fit = PictureFit(
      width: size.width, height: size.height,
      in: ProposedSize(width: area.columns, height: area.rows))
    PictureRaster(pixels, fit: fit)
      .draw(in: &region, charset: environment.charset, scaled: &state)
  }
}
