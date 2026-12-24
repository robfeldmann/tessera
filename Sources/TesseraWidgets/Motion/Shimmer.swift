import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A label with a band of light passing over it (`shimmer`): a "working" message.
///
/// The text wraps as `Text` does and the band is a column over every row, sized by the
/// widest. Outside it the letters are `secondary`; on it they are `primary`, the four in
/// its middle bold. The band moves one frame each 80 ms, a pass taking two seconds. A
/// span's colour does not show while the band runs, and its other tokens do. Where motion
/// is reduced the text stands still in its own colours. It takes no focus and no input.
@_spi(Kinds) public struct Shimmer: KindView {
  package static var role: String { "shimmer" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("mode", \.mode),
      KindProp("palette", \.palette),
    ]
  }

  /// The text the band sweeps across.
  public var text: Spans
  /// How the band moves.
  public var mode: ShimmerMode?
  /// The colors of the sweep.
  public var palette: ShimmerPalette?

  public var body: some View {
    if !text.runs.allSatisfy(\.content.isEmpty) {
      EnvironmentReader { environment in
        if environment.reducesMotion {
          DrawnText(text.runs)
        } else {
          ShimmerText(
            spans: text.runs, mode: mode ?? .classic, palette: palette,
            environment: environment)
        }
      }
    }
  }

  /// A shimmer over `text`.
  public init(_ text: some SpansConvertible) {
    self.text = text.spans
  }

  /// This shimmer with its band moving as `mode`.
  public func mode(_ mode: ShimmerMode) -> Self {
    setting(\.mode, mode)
  }

  /// This shimmer with the three colors of its sweep.
  public func palette(_ palette: ShimmerPalette) -> Self {
    setting(\.palette, palette)
  }
}

// MARK: - Drawing

/// The running shimmer: the text in the low step, and the cells under the band lit over
/// it. A beat draws it again and nothing more.
private struct ShimmerText: Equatable, _TickingLeaf {
  typealias Body = Never

  let text: TesseraCore.Text
  let mode: ShimmerMode
  let low: Style
  let mid: StyleRole
  let high: StyleRole

  init(
    spans: [TextSpan], mode: ShimmerMode, palette: ShimmerPalette?,
    environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    // Without colour the steps are told apart by weight, which a palette cannot set.
    let palette = roles.inputs.tier == .monochrome ? nil : palette
    let low = roles[palette?.low?.role ?? .secondary]
    self.mode = mode
    self.low = low
    mid = palette?.mid?.role ?? .primary
    high = palette?.high?.role ?? .primary
    text = TesseraCore.Text(
      spans.drawnAsText(in: environment.charset).map { span in
        var span = span
        // The role a span's token names would colour it; its fill and attributes stay.
        span.look?.role = nil
        span.style.foreground = low.foreground
        span.style.attributes.formUnion(low.attributes)
        if span.style.attributes.contains(.bold) {
          span.style.attributes.remove(.dim)
        }
        return span
      })
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    text.sizeThatFits(proposal, state: &state, environment: environment)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    text.render(in: &region, state: &state, environment: environment)
    let size = region.bounds.size
    let band = LightBand(over: size.columns, at: environment.now, mode: mode)
    let columns = band.columns(below: size.columns)
    guard !columns.isEmpty else {
      return
    }
    let mid = environment.defaultStyle.merging(environment.styleRoles[mid])
    var high = environment.defaultStyle.merging(environment.styleRoles[high])
    high.attributes.insert(.bold)
    for row in 0..<size.rows {
      for column in columns {
        let position = TerminalPosition(column: column, row: row)
        guard var cell = region.cell(at: position), cell != .blank,
          cell.content != .continuation
        else {
          continue
        }
        let level = band.isHigh(column) ? high : mid
        cell.style.foreground = level.foreground
        cell.style.attributes.subtract(low.attributes)
        cell.style.attributes.formUnion(level.attributes)
        if cell.style.attributes.contains(.bold) {
          cell.style.attributes.remove(.dim)
        }
        region.setCell(cell, at: position)
      }
    }
  }

  func tickRequirement(
    state: Void, size: TerminalSize, environment: EnvironmentValues
  ) -> TickRequirement {
    TickRequirement.every(LightBand.frame).decorative(in: environment)
  }
}
