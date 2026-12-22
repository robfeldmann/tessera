import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// What a one-time code's cells draw.
struct OtpModel: Equatable {
  /// What each cell shows: its character, or the mask in its place; `nil` while it is empty.
  var cells: [Character?]
  /// The cells to a group.
  var group: Int
  /// The form the code draws where its width has room for it.
  var look: OtpPlan.Form
  /// Whether the cells show marks in place of the characters.
  var isMasked: Bool
  /// The cell the next key goes to, while the code shows it.
  var active: Int?
  /// The verdict the cells are ringed as.
  var verdict: OtpState?
  /// Whether the code is dimmed and inert.
  var isDisabled: Bool

  /// Where the cells stand in `width` columns.
  func plan(width: Int?) -> OtpPlan {
    OtpPlan(length: cells.count, group: group, look: look, width: width)
  }
}

/// The cells of a one-time code and the dashes between their groups.
struct OtpCells: Equatable, LeafView {
  typealias Body = Never

  let model: OtpModel

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    model.plan(width: proposal.width).size
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let plan = model.plan(width: region.bounds.size.columns)
    var painter = OtpPainter(model: model, plan: plan, environment: environment)
    painter.draw(in: &region)
    if let active = model.active {
      region.requestCursor(
        at: TerminalPosition(
          column: plan.column(ofCell: active), row: plan.form.textRow))
    }
  }
}

/// The glyphs and styles one drawing of a code's cells writes.
private struct OtpPainter {
  private let model: OtpModel
  private let plan: OtpPlan
  private let base: Style
  private let charset: Charset
  /// Rings, rules and the mark of an empty cell at rest.
  private let ring: Style
  /// The same of the active cell.
  private let active: Style
  /// A character, or the mask in its place.
  private let character: Style
  /// The dashes.
  private let dash: Style
  /// The fill of a well.
  private let well: Style

  init(model: OtpModel, plan: OtpPlan, environment: EnvironmentValues) {
    let roles = environment.styleRoles
    func ink(_ role: StyleRole) -> Style {
      roles[model.isDisabled ? .disabled : role]
    }
    self.model = model
    self.plan = plan
    base = environment.defaultStyle
    charset = environment.charset
    let verdict: StyleRole =
      switch model.verdict {
      case .error: .error
      case .success: .success
      // With no color a ring at rest is plain, where the border role would dim it.
      case nil: roles.inputs.tier == .monochrome ? .primary : .border
      }
    ring = ink(verdict)
    var active = ink(model.verdict == .error ? .error : .focus)
    active.attributes.insert(.bold)
    self.active = active
    var character = ink(model.isMasked ? .secondary : .primary)
    if !model.isDisabled, !model.isMasked {
      character.attributes.insert(.bold)
    }
    self.character = character
    dash = ink(.secondary)
    well = roles[.surface]
  }

  mutating func draw(in region: inout RenderRegion) {
    for cell in model.cells.indices {
      switch plan.form {
      case .joined: drawJoined(cell, in: &region)
      case .line: drawLine(cell, in: &region)
      case .rings: drawRing(cell, in: &region)
      case .underline: drawUnderline(cell, in: &region)
      case .wells: drawWell(cell, in: &region)
      }
    }
    for group in 0..<plan.groups {
      if let column = plan.dash(afterGroup: group) {
        write(
          charset == .ascii ? "-" : "–", column, plan.form.textRow, dash, in: &region)
      }
    }
  }

  private func glyphs(isActive: Bool) -> BorderGlyphs {
    (isActive ? BorderStyle.heavy : .rounded).glyphs(in: charset)
  }

  private func drawRing(_ cell: Int, in region: inout RenderRegion) {
    let isActive = model.active == cell
    let glyphs = glyphs(isActive: isActive)
    let style = isActive ? active : ring
    let column = plan.start(ofCell: cell)
    write(
      "\(glyphs.topLeading)\(glyphs.horizontal)\(glyphs.topTrailing)", column, 0, style,
      in: &region)
    write(String(glyphs.vertical), column, 1, style, in: &region)
    write(String(glyphs.vertical), column + 2, 1, style, in: &region)
    write(
      "\(glyphs.bottomLeading)\(glyphs.horizontal)\(glyphs.bottomTrailing)", column, 2,
      style, in: &region)
    drawCharacter(cell, column + 1, 1, in: &region)
  }

  /// One cell of a joined group: its leading hairline and, at the end of the group, the
  /// closing one. The active cell draws both its sides heavy over its neighbors'.
  private func drawJoined(_ cell: Int, in region: inout RenderRegion) {
    let isActive = model.active == cell
    let index = cell % plan.group
    let opens = index == 0
    let closes = index == plan.count(inGroup: cell / plan.group) - 1
    // A light cell beside the active one leaves the hairline they share to it.
    let sharesLeading = !opens && model.active == cell - 1
    let glyphs = glyphs(isActive: isActive)
    let style = isActive ? active : ring
    let isAscii = charset == .ascii
    let topTee: Character = isAscii ? "+" : isActive ? "┳" : "┬"
    let bottomTee: Character = isAscii ? "+" : isActive ? "┻" : "┴"
    let column = plan.start(ofCell: cell)
    let horizontal = String(glyphs.horizontal)
    if !sharesLeading {
      write(String(opens ? glyphs.topLeading : topTee), column, 0, style, in: &region)
      write(String(glyphs.vertical), column, 1, style, in: &region)
      write(
        String(opens ? glyphs.bottomLeading : bottomTee), column, 2, style, in: &region)
    }
    write(horizontal, column + 1, 0, style, in: &region)
    write(horizontal, column + 1, 2, style, in: &region)
    if isActive || closes {
      write(
        String(closes ? glyphs.topTrailing : topTee), column + 2, 0, style, in: &region)
      write(String(glyphs.vertical), column + 2, 1, style, in: &region)
      write(
        String(closes ? glyphs.bottomTrailing : bottomTee), column + 2, 2, style,
        in: &region)
    }
    drawCharacter(cell, column + 1, 1, in: &region)
  }

  private func drawUnderline(_ cell: Int, in region: inout RenderRegion) {
    let isActive = model.active == cell
    let column = plan.start(ofCell: cell)
    let rule = String(repeating: glyphs(isActive: isActive).horizontal, count: 3)
    write(rule, column, 1, isActive ? active : ring, in: &region)
    drawCharacter(cell, column + 1, 0, in: &region)
  }

  /// A well of three columns on the surface; the active one has heavy edges. Where the
  /// theme has no surface an empty well draws `_`, so that it can still be seen.
  private func drawWell(_ cell: Int, in region: inout RenderRegion) {
    let column = plan.start(ofCell: cell)
    write("   ", column, 0, well, in: &region)
    if model.active == cell {
      let edge = String(glyphs(isActive: true).vertical)
      write(edge, column, 0, well.merging(active), in: &region)
      write(edge, column + 2, 0, well.merging(active), in: &region)
    }
    if let shown = model.cells[cell] {
      write(String(shown), column + 1, 0, well.merging(character), in: &region)
    } else if well.background == .default {
      write("_", column + 1, 0, model.active == cell ? active : ring, in: &region)
    }
  }

  private func drawLine(_ cell: Int, in region: inout RenderRegion) {
    let column = plan.start(ofCell: cell)
    if model.cells[cell] == nil {
      write("_", column, 0, model.active == cell ? active : ring, in: &region)
    } else {
      drawCharacter(cell, column, 0, in: &region)
    }
  }

  private func drawCharacter(
    _ cell: Int, _ column: Int, _ row: Int, in region: inout RenderRegion
  ) {
    if let shown = model.cells[cell] {
      write(String(shown), column, row, character, in: &region)
    }
  }

  private func write(
    _ text: String, _ column: Int, _ row: Int, _ style: Style,
    in region: inout RenderRegion
  ) {
    region.write(
      text, at: TerminalPosition(column: column, row: row), style: base.merging(style))
  }
}
