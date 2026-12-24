import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// How hard a model is set to think (`effort`): six pips in six cells, one lit for each
/// step, in the level's colour.
///
/// | `level` | Lit | Lit pips |
/// |---|---|---|
/// | `off` | 0 | |
/// | `minimal` | 1 | `secondary` |
/// | `low` | 2 | `info` |
/// | `medium` | 3 | `accent` |
/// | `high` | 4 | `warning` |
/// | `xhigh` | 5 | `error` |
/// | `max` | 6 | `error`, bold |
/// | `auto` or none | | |
///
/// Unlit pips are in `border`. A level not known, `auto` or none, draws six dashes in
/// `border`, which `off`, with all its pips unlit, does not. Without colour the lit pips
/// are plain, bold at `max`, and the rest dim.
///
/// Under six cells the count of lit pips stands for the pips: `4/6` in three to five cells
/// and `4` in fewer, with `-` for a level not known. Nothing moves, and the kind takes no
/// focus and no input.
@_spi(Kinds) public struct Effort: KindView {
  package static var role: String { "effort" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [KindProp("level", \.level)]
  }

  /// The level shown, `nil` when it is not known.
  public var level: EffortLevel?

  public var body: some View { EffortPips(level: level) }

  /// The pips of `level`.
  public init(_ level: EffortLevel? = nil) {
    self.level = level
  }
}

// MARK: - Drawing

extension EffortLevel {
  /// The pips the level lights, `nil` for a level not resolved.
  fileprivate var litPips: Int? {
    switch self {
    case .auto: nil
    case .high: 4
    case .low: 2
    case .max: 6
    case .medium: 3
    case .minimal: 1
    case .off: 0
    case .xhigh: 5
    }
  }

  /// The role of the lit pips; a level that lights none is in `border`, as its pips are.
  fileprivate var role: StyleRole {
    switch self {
    case .auto, .off: .border
    case .high: .warning
    case .low: .info
    case .max, .xhigh: .error
    case .medium: .accent
    case .minimal: .secondary
    }
  }
}

/// The pips of a level, or the count of the lit ones where six cells do not fit.
private struct EffortPips: Equatable, LeafView {
  typealias Body = Never

  private static let pips = 6
  /// The cells of the longer count, `4/6`.
  private static let countWidth = 3

  let level: EffortLevel?

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    let width = proposal.width ?? Self.pips
    let columns =
      width >= Self.pips ? Self.pips : width >= Self.countWidth ? Self.countWidth : 1
    return TerminalSize(columns: columns, rows: 1)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    let lit = level?.litPips
    let roles = environment.styleRoles
    let unlitStyle = roles[.border]
    var litStyle = unlitStyle
    if let level, let lit, lit > 0 {
      // Without colour the count of pips tells the levels apart, so the roles' own
      // attributes, which would dim one level and embolden another, are left off.
      litStyle = roles.inputs.tier == .monochrome ? Style() : roles[level.role]
      if level == .max {
        litStyle.attributes.insert(.bold)
      }
    }

    let origin = TerminalPosition(column: 0, row: 0)
    guard columns >= Self.pips else {
      let count = lit.map(String.init) ?? "-"
      let text = columns >= Self.countWidth ? count + "/\(Self.pips)" : count
      region.write(text, at: origin, style: litStyle)
      return
    }

    let charset = environment.charset
    guard let lit else {
      let dash = BarGlyph.unknownTrack.glyph(in: charset).text
      for column in 0..<Self.pips {
        region.write(
          dash, at: TerminalPosition(column: column, row: 0), style: unlitStyle)
      }
      return
    }
    let on = BarGlyph.stepLit.glyph(in: charset).text
    let off = BarGlyph.stepUnlit.glyph(in: charset).text
    for column in 0..<Self.pips {
      let isLit = column < lit
      region.write(
        isLit ? on : off,
        at: TerminalPosition(column: column, row: 0),
        style: isLit ? litStyle : unlitStyle)
    }
  }
}
