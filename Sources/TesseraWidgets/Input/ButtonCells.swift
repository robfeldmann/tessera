import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// How a button looks once its state is settled: a disabled button draws disabled, a
/// pressed one draws pressed, and any other draws its variant; a solid `danger` button
/// draws as a `primary` one does, in `destructive`.
enum ButtonLook: Equatable {
  case danger
  case disabled
  case disabledQuiet
  /// The button of a view that has the focus and shows it nowhere else.
  case focused
  case pressed
  case primary
  case quiet
  case solidDanger
  case standard

  /// Whether the look draws caps around the label: every look but the quiet ones.
  var drawsCaps: Bool {
    self != .quiet && self != .disabledQuiet
  }
}

/// The styles a button's cells draw in.
struct ButtonPalette: Equatable {
  /// The caps' style, in the fill's colour; `nil` where the look's own fill paints nothing,
  /// so there is no fill to end: `surface` for `default`, `faint` for pressed and `danger`,
  /// the disabled looks, which have no fill at all, and `quiet`, which draws no caps.
  var caps: Style?
  /// The brackets' style: the caps of a look with no fill in every charset, and of any
  /// look in ASCII, where they draw in the fill's role.
  var bracket: Style
  /// The label.
  var label: Style
  /// The icon and the spinner.
  var icon: Style
  /// The key, and the gap before it.
  var key: Style
  /// The blank cell between the icon and the label.
  var gap: Style
  /// The divider before a button in a group, and its blank cells.
  var divider: Style

  /// The label of a button under the pointer.
  var hoveredLabel: Style {
    label.merging(Style(underlineStyle: .single))
  }

  /// The palette of `look`, on the plain page or, with `group`, inside a group's fill.
  static func make(
    _ look: ButtonLook, group: ButtonGroupContext?, roles: StyleRoles
  ) -> Self {
    let surface = roles[.surface]
    let isMonochrome = roles.inputs.tier == .monochrome
    let standard = standardPalette(roles: roles, surface: surface)
    var palette: Self
    switch look {
    case .primary:
      palette = solidPalette(.accent, roles: roles)
    case .focused:
      palette = solidPalette(.focus, roles: roles)
    case .solidDanger:
      palette = solidPalette(.destructive, roles: roles)
    case .standard:
      palette = standard
    case .quiet where group == nil:
      let label = roles[.primary]
      palette = Self(
        caps: nil, bracket: label, label: label, icon: roles[.accent],
        key: roles[.secondary], gap: label, divider: standard.divider)
    case .quiet:
      palette = standard
    case .danger where isMonochrome:
      palette = standard
    case .danger:
      let faint = roles.faint(.destructive)
      var tint = faint
      if group?.shape == .toolbar {
        tint = roles[.destructive].merging(surface)
      }
      palette = Self(
        caps: faint.chipCaps, bracket: tint, label: tint, icon: tint, key: tint,
        gap: tint, divider: standard.divider)
    case .pressed:
      let faint = roles.faint(.accent)
      let inside = faint.ending(.bold)
      palette = Self(
        caps: faint.chipCaps, bracket: faint, label: inside, icon: inside,
        key: inside, gap: inside, divider: standard.divider)
    case .disabled where group != nil, .disabledQuiet where group != nil:
      let dim = roles[.disabled].merging(surface)
      palette = Self(
        caps: nil, bracket: dim, label: dim, icon: dim, key: dim, gap: dim,
        divider: standard.divider)
    case .disabled, .disabledQuiet:
      // No fill, so no half blocks: the brackets and everything between them draw in the
      // one dim ink.
      let dim = roles[.disabled]
      palette = Self(
        caps: nil, bracket: dim, label: dim, icon: dim, key: dim, gap: dim,
        divider: standard.divider)
    }
    if let group {
      palette.divider = group.isPrimary ? primaryDivider(roles) : dividerStyle(roles)
    }
    return palette
  }

  /// A solid chip in `role` with a bold label, and its icon and key not bold unless the
  /// page has no colour.
  private static func solidPalette(_ role: StyleRole, roles: StyleRoles) -> Self {
    let solid = roles.solid(role)
    var plain = solid
    if roles.inputs.tier != .monochrome {
      plain.attributes.remove(.bold)
    }
    return Self(
      caps: solid.chipCaps, bracket: roles[role], label: solid, icon: plain,
      key: plain, gap: plain, divider: plain)
  }

  private static func standardPalette(roles: StyleRoles, surface: Style) -> Self {
    let label = roles[.primary].merging(surface)
    return Self(
      caps: surface.chipCaps, bracket: label, label: label,
      icon: roles[.accent].merging(surface), key: roles[.secondary].merging(surface),
      gap: label, divider: dividerStyle(roles))
  }

  /// The divider between the buttons of a group on the raised fill.
  static func dividerStyle(_ roles: StyleRoles) -> Style {
    roles[.border].merging(roles[.surface])
  }

  /// The divider inside a solid group: the label's colour, not bold unless the page has no
  /// colour, where bold is what sets it apart.
  static func primaryDivider(_ roles: StyleRoles) -> Style {
    var style = roles.solid(.accent)
    if roles.inputs.tier != .monochrome {
      style.attributes.remove(.bold)
    }
    return style
  }

  /// Whether a chip of `look` in this palette draws without reverse video in
  /// `environment`: on a fill that reverse video paints, as every fill is with no colour, a
  /// chip that reverse video paints would draw as the fill does. A quiet look has no chip.
  func unreverses(_ look: ButtonLook, in environment: EnvironmentValues) -> Bool {
    look.drawsCaps && environment.defaultStyle.attributes.contains(.reverse)
      && label.attributes.contains(.reverse)
  }

  /// This palette without reverse video, for a chip on a fill that reverse video paints,
  /// where a reversed chip would draw as the fill does: the brackets take the label's style.
  func unreversed() -> Self {
    func plain(_ style: Style) -> Style {
      var style = style
      style.attributes.remove(.reverse)
      return style
    }
    return Self(
      caps: caps.map(plain), bracket: plain(label), label: plain(label),
      icon: plain(icon), key: plain(key), gap: plain(gap), divider: plain(divider))
  }

  /// The ends of a chip in this palette in `charset`, and the styles they draw in: the
  /// half blocks in the fill's colour, or the square brackets where there is no fill to
  /// end, in every charset, as wide as the half blocks. With `bracketed` they are the
  /// brackets whatever the fill, for a chip drawn without the reverse video of the fill
  /// under it. Where the fill is taken away every button ends in brackets.
  func ends(
    in charset: Charset, bracketed: Bool = false
  ) -> (caps: Caps, leading: Style, trailing: Style) {
    var shape = CapShape.squared.caps(in: .ascii)
    var style = bracket
    if !bracketed, let caps {
      shape = CapShape.squared.caps(in: charset)
      if shape.inFill {
        style = caps
      }
    }
    return (shape, style.ending(.openingBracket), style.ending(.closingBracket))
  }
}

/// One stretch of a button's cells in one style.
struct ButtonRun: Equatable {
  var text: String
  var style: Style
  /// The mark the text ends with where its button is cut, or `nil` for a run that stays
  /// whole.
  var cutMark: String?
  /// Whether the run's first cell is a spinner's, which turns as time passes.
  var spins = false

  /// The cells the text takes.
  var width: Int {
    text.reduce(0) { $0 + terminalCellWidth(of: String($1)) }
  }
}

/// A button's cells: runs of text on one row, as wide as they are however wide the button is
/// offered, so a row that is too narrow clips a button and never narrows it. A run with a
/// cut mark is the exception: the button narrows by cutting it.
///
/// A button after the first of a joined group leads with its divider. Offered no more than
/// its cells without it, the button leaves the divider out: it is the first the group kept.
struct ButtonCells: Equatable, _TickingLeaf {
  typealias Body = Never

  var runs: [ButtonRun]
  /// The cells of the first run when it is a divider, else zero.
  var dividerWidth = 0
  /// Whether the first and last runs are the ends of a chip, drawn on every row.
  var isCapped = false
  /// Whether the runs draw without the reverse video of the fill they sit on.
  var clearsReverse = false

  private var naturalWidth: Int {
    runs.reduce(0) { $0 + $1.width }
  }

  private var isCuttable: Bool {
    runs.contains { $0.cutMark != nil }
  }

  /// The runs as they are drawn in `columns` cells: the one with a cut mark is cut where
  /// they take more, and the others stay whole.
  func runs(fitting columns: Int) -> [ButtonRun] {
    let excess = naturalWidth - columns
    guard excess > 0, isCuttable else {
      return runs
    }
    return runs.map { run in
      guard let mark = run.cutMark else {
        return run
      }
      var run = run
      run.text = CellText.cut(run.text, to: run.width - excess, mark: mark)
      return run
    }
  }

  /// The rows of a button too narrow for one: the text between the caps broken at its
  /// spaces, and inside a word wider than a row, with the caps on every row and each row
  /// as wide as the widest. Where they take more than `limit` rows, the last of those ends
  /// in `mark`.
  private func rows(wrappedTo columns: Int, limit: Int?, mark: String) -> [[ButtonRun]] {
    let caps = isCapped && runs.count > 2 ? (runs.first, runs.last) : (nil, nil)
    let inner = caps.0 == nil ? runs[...] : runs.dropFirst().dropLast()
    let room = max(columns - (caps.0?.width ?? 0) - (caps.1?.width ?? 0), 1)

    // Each word with the spaces before it, as runs of one style.
    var words: [(gap: [ButtonRun], text: [ButtonRun])] = [([], [])]
    for run in inner {
      for character in run.text {
        let cell = ButtonRun(text: String(character), style: run.style)
        if character == " " {
          if !words[words.count - 1].text.isEmpty {
            words.append(([], []))
          }
          words[words.count - 1].gap.append(cell)
        } else {
          words[words.count - 1].text.append(cell)
        }
      }
    }

    var lines: [[ButtonRun]] = [[]]
    var used = 0
    for word in words where !word.text.isEmpty {
      let gap = word.gap.reduce(0) { $0 + $1.width }
      let width = word.text.reduce(0) { $0 + $1.width }
      if used > 0, used + gap + width <= room {
        lines[lines.count - 1] += word.gap + word.text
        used += gap + width
        continue
      }
      if used > 0 {
        lines.append([])
        used = 0
      }
      for cell in word.text {
        if used > 0, used + cell.width > room {
          lines.append([])
          used = 0
        }
        lines[lines.count - 1].append(cell)
        used += cell.width
      }
    }

    var isCut = false
    if let limit, lines.count > max(limit, 1) {
      isCut = true
      lines.removeLast(lines.count - max(limit, 1))
      var last = lines[lines.count - 1]
      let cut = ButtonRun(text: mark, style: last.last?.style ?? Style())
      var used = last.reduce(0) { $0 + $1.width }
      while used + cut.width > room || last.last?.text == " ", let cell = last.popLast() {
        used -= cell.width
      }
      lines[lines.count - 1] = last + [cut]
    }

    // Cut rows take all the room, so wrapping to the size they measure cuts them alike.
    let widest = isCut ? room : lines.map { $0.reduce(0) { $0 + $1.width } }.max() ?? 0
    let fill = inner.first?.style ?? Style()
    return lines.map { line in
      var line = line
      let short = widest - line.reduce(0) { $0 + $1.width }
      if short > 0 {
        line.append(ButtonRun(text: String(repeating: " ", count: short), style: fill))
      }
      return (caps.0.map { [$0] } ?? []) + line + (caps.1.map { [$0] } ?? [])
    }
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let natural = naturalWidth
    if environment.wrapsButtonLabels, let width = proposal.width, width < natural {
      let rows = rows(
        wrappedTo: width, limit: proposal.height, mark: environment.charset.cutMark)
      let columns = rows.map { $0.reduce(0) { $0 + $1.width } }.max() ?? 0
      return TerminalSize(columns: columns, rows: rows.count)
    }
    if dividerWidth > 0, let width = proposal.width, width <= natural - dividerWidth {
      return TerminalSize(columns: natural - dividerWidth, rows: 1)
    }
    if isCuttable, let width = proposal.width, width < natural {
      return TerminalSize(columns: max(width, 0), rows: 1)
    }
    return TerminalSize(columns: natural, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let withdrawsDivider = dividerWidth > 0 && region.bounds.size.columns < naturalWidth
    var base = environment.defaultStyle
    if clearsReverse {
      base.attributes.remove(.reverse)
    }
    if environment.wrapsButtonLabels, region.bounds.size.columns < naturalWidth {
      let rows = rows(
        wrappedTo: region.bounds.size.columns, limit: region.bounds.size.rows,
        mark: environment.charset.cutMark)
      for (row, runs) in rows.enumerated() {
        var column = 0
        for run in runs {
          region.write(
            run.text, at: TerminalPosition(column: column, row: row),
            style: base.merging(run.style))
          column += run.width
        }
      }
      return
    }
    var column = 0
    for (index, run) in runs(fitting: region.bounds.size.columns).enumerated() {
      if index == 0, withdrawsDivider {
        continue
      }
      region.write(
        run.text, at: TerminalPosition(column: column, row: 0),
        style: base.merging(run.style))
      if run.spins {
        region.write(
          SpinnerFrames.braille.currentFrame(in: environment).text,
          at: TerminalPosition(column: column, row: 0), style: base.merging(run.style))
      }
      column += run.width
    }
  }

  func tickRequirement(
    state: Void, size: TerminalSize, environment: EnvironmentValues
  ) -> TickRequirement {
    runs.contains(where: \.spins)
      ? SpinnerFrames.braille.tickRequirement(in: environment) : .none
  }
}
