import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A label with a band of light passing over it (`shimmer`): a "working" message.
///
/// The text wraps as `Text` does and the band is a column over every row, sized by the
/// widest. Outside it the letters are `secondary`; on it they are `primary`, the four in
/// its middle bold. The band moves one frame each 80 ms, a pass taking two seconds, the way
/// ``TesseraCore/View/shimmerStyle(_:)`` sets. A
/// span's colour does not show while the band runs, and its other tokens do. Where motion
/// is reduced the text stands still in its own colours. It takes no focus and no input.
@_spi(Kinds) public struct Shimmer: KindView, StyledView {
  package static var role: String { "shimmer" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("mode", \.variant),
      KindProp("palette", \.palette),
    ]
  }

  /// The text the band sweeps across.
  public var text: Spans
  /// The colors of the sweep.
  public var palette: ShimmerPalette?
  private var style = ShimmerStyle.automatic

  /// The look the shimmer is sent as, `nil` under no style.
  package var variant: ShimmerVariant? {
    switch style.look {
    case .automatic: nil
    case .classic: .classic
    case .kitt: .kitt
    }
  }

  public var body: some View {
    if !text.runs.allSatisfy(\.content.isEmpty) {
      EnvironmentReader { environment in
        if environment.reducesMotion {
          DrawnText(text.runs)
        } else {
          ShimmerText(
            spans: text.runs, variant: variant ?? .classic, palette: palette,
            environment: environment)
        }
      }
    }
  }

  /// A shimmer over `text`.
  public init(_ text: some SpansConvertible) {
    self.text = text.spans
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.shimmerStyle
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
  let variant: ShimmerVariant
  let low: Style
  let mid: StyleRole
  let high: StyleRole

  init(
    spans: [TextSpan], variant: ShimmerVariant, palette: ShimmerPalette?,
    environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    // Without colour the steps are told apart by weight, which a palette cannot set.
    let palette = roles.inputs.tier == .monochrome ? nil : palette
    let low = roles[palette?.low?.role ?? .secondary]
    self.variant = variant
    self.low = low
    mid = palette?.mid?.role ?? .primary
    high = palette?.high?.role ?? .primary
    let drawn = spans.drawnAsText(in: environment.charset, wording: environment.wording)
    text = TesseraCore.Text(
      drawn.map { span in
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
    let size = region.bounds.size
    let band = LightBand(over: size.columns, at: environment.now, variant: variant)
    let columns = band.columns(below: size.columns)
    let mid = environment.defaultStyle.merging(environment.styleRoles[mid])
    var high = environment.defaultStyle.merging(environment.styleRoles[high])
    high.attributes.insert(.bold)
    text.render(in: &region, environment: environment) { region, row, written in
      for column in written.clamped(to: columns) {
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
