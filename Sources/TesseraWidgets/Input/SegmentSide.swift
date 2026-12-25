import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// One side of a segmented control: its word between two blank cells, solid between caps
/// while chosen and on the well otherwise. A side is as wide chosen as not, so a control
/// keeps its cells when another side is chosen.
struct SegmentSide {
  let word: String
  let isChosen: Bool
  /// Whether the control has the focus, which lifts the sides not chosen.
  let isFocused: Bool
  let isEnabled: Bool
  /// Whether the word shows the focus itself, for a side that stands with no label and no
  /// other side.
  var isUnderlined = false

  /// The cells a side takes for `word`.
  static func columns(for word: String) -> Int {
    cellWidth(of: word) + 2
  }

  /// Draws the side in `width` cells from `position`. A chosen word the side does not hold
  /// ends in the cut mark.
  func draw(
    width: Int, at position: TerminalPosition, in region: inout RenderRegion,
    environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let blank = String(repeating: " ", count: width)
    let wordPosition = TerminalPosition(column: position.column + 1, row: position.row)
    guard isChosen else {
      let role: StyleRole = isEnabled ? (isFocused ? .primary : .secondary) : .disabled
      let well = roles[role].merging(roles[.surface])
      // The well's blank cells carry its colours and none of the word's weight.
      var margin = well
      margin.attributes = []
      region.write(blank, at: position, style: margin)
      region.write(word, at: wordPosition, style: well)
      return
    }
    var solid = RoleFill.solid(.accent).style(in: roles)
    if !isEnabled {
      solid = roles[.disabled]
      solid.attributes.insert(.reverse)
    }
    let caps = CapShape.squared.caps(in: environment.charset)
    var capStyle = roles[isEnabled ? roles.markAccent : .disabled]
    if isEnabled, caps.inFill {
      capStyle = solid.chipCaps ?? capStyle
    }
    region.write(blank, at: position, style: solid)
    var wordStyle = solid
    if isUnderlined {
      wordStyle.underlineStyle = .single
    }
    region.with(
      Rect(origin: wordPosition, size: TerminalSize(columns: width - 2, rows: 1))
    ) { region in
      var state: Void = ()
      TesseraCore.Text(word, style: wordStyle).render(
        in: &region, state: &state, environment: environment)
    }
    region.write(
      capText(caps.leading, style: capStyle).content, at: position,
      style: capStyle.ending(.openingBracket))
    region.write(
      capText(caps.trailing, style: capStyle).content,
      at: TerminalPosition(column: position.column + width - 1, row: position.row),
      style: capStyle.ending(.closingBracket))
  }
}

extension StyleRoles {
  /// The role of a bracketed box that is on and of a chosen side's caps: `accent`, and
  /// plain without colour, where the glyphs say the state and `accent` is bold.
  var markAccent: StyleRole {
    inputs.tier == .monochrome ? .primary : .accent
  }
}
