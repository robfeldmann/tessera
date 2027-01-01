import TesseraCore
import TesseraLayout
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A strip that shows where the visible part of a scrollable axis lies in its content: a
/// thumb as long as the share of the content in view, on a track.
///
/// The strip is output only. It takes no focus, key, or mouse, and it never decides
/// whether a scroll view has overflow: the view that scrolls draws one for an axis that
/// overflows, in the column or row it reserves for it, and draws none for an axis whose
/// content fits. A strip placed by hand is drawn whether the content fits or not, with a
/// thumb as long as the track when it does, so leave it out then.
///
/// The axis the strip lies along is its length. `.vertical` makes a column one cell
/// wide and `.horizontal` a row one cell high. The nearest `scrollIndicatorStyle(_:)`
/// chooses the glyphs; ``ScrollIndicatorStyle/standard``, the default, draws a `█` thumb
/// on a `│` track in a column, and a `━` thumb on a `─` track in a row, or a `🬋` thumb in
/// a Nerd Font. The thumb paints in the `accent` role and the track in `border`, and they
/// keep their glyphs when colour is off.
///
/// The track is the length layout gives the strip, one cell across, and the strip takes all
/// the length it is offered. Offered none, it is as long as the viewport, or the content
/// when that is shorter. The thumb is at least one cell and touches each end of the
/// track at the first and the last offset.
///
/// ```swift
/// ScrollIndicator(
///   axis: .vertical, contentExtent: 40, viewportExtent: 10, effectiveOffset: 15)
/// ```
public struct ScrollIndicator: Equatable, LeafView {
  public typealias Body = Never

  private let axis: Axis
  private let contentExtent: Int
  private let viewportExtent: Int
  private let effectiveOffset: Int

  /// Creates a strip along `axis` for a viewport of `viewportExtent` cells over
  /// `contentExtent` cells, scrolled so that its first visible cell is `effectiveOffset`.
  ///
  /// The extents and the offset are cell counts along `axis`. A negative extent counts as
  /// zero, a viewport larger than the content counts as the content, and an offset outside
  /// the content's range counts as its nearest end.
  public init(axis: Axis, contentExtent: Int, viewportExtent: Int, effectiveOffset: Int) {
    self.axis = axis
    self.contentExtent = contentExtent
    self.viewportExtent = viewportExtent
    self.effectiveOffset = effectiveOffset
  }

  /// The style of a part of the bar drawn in `role`, on the `fill` the content beside it
  /// stands on. The bar takes nothing else of the style around it: an underline or a dim
  /// that is meant for the text would change its glyphs.
  package static func barStyle(
    _ role: StyleRole, on fill: Color, in environment: EnvironmentValues
  ) -> Style {
    Style(background: fill).merging(environment.styleRoles[role])
  }

  public func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let natural = min(max(viewportExtent, 0), max(contentExtent, 1))
    switch axis {
    case .vertical:
      return TerminalSize(
        columns: min(max(proposal.width ?? 1, 0), 1),
        rows: max(proposal.height ?? natural, 0))
    case .horizontal:
      return TerminalSize(
        columns: max(proposal.width ?? natural, 0),
        rows: min(max(proposal.height ?? 1, 0), 1))
    }
  }

  public func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    guard size.columns > 0, size.rows > 0 else {
      return
    }
    let glyphs = environment.scrollIndicatorStyle.glyphs(
      along: axis, in: environment.charset)
    let fill = environment.defaultStyle.background
    let thumbStyle = Self.barStyle(.accent, on: fill, in: environment)
    let trackStyle = Self.barStyle(.border, on: fill, in: environment)
    let thumb = thumb(track: axis == .vertical ? size.rows : size.columns)
    let after = thumb.start + thumb.length
    switch axis {
    case .vertical:
      for row in 0..<size.rows {
        let isThumb = row >= thumb.start && row < after
        guard let glyph = isThumb ? glyphs.thumb : glyphs.track else {
          continue
        }
        region.write(
          glyph, at: TerminalPosition(column: 0, row: row),
          style: isThumb ? thumbStyle : trackStyle)
      }
    case .horizontal:
      if let track = glyphs.track {
        region.write(
          String(repeating: track, count: thumb.start),
          at: TerminalPosition(column: 0, row: 0), style: trackStyle)
        region.write(
          String(repeating: track, count: size.columns - after),
          at: TerminalPosition(column: after, row: 0), style: trackStyle)
      }
      region.write(
        String(repeating: glyphs.thumb, count: thumb.length),
        at: TerminalPosition(column: thumb.start, row: 0), style: thumbStyle)
    }
  }

  /// The thumb on a track of `track` cells.
  package func thumb(track: Int) -> ScrollThumb {
    ScrollThumb(
      track: track, content: contentExtent, viewport: viewportExtent,
      offset: effectiveOffset)
  }

  /// The cell at `index` of the track, drawn in the environment's style and charset, on
  /// the `fill` the rows beside it stand on: the thumb in `accent`, the track in `border`.
  /// A style without a track gives a blank cell there, for a caller that composes whole
  /// lines.
  package func cell(
    _ index: Int, of thumb: ScrollThumb, on fill: Color, in environment: EnvironmentValues
  ) -> (text: String, style: Style) {
    let glyphs = environment.scrollIndicatorStyle.glyphs(
      along: axis, in: environment.charset)
    if (thumb.start..<(thumb.start + thumb.length)).contains(index) {
      return (glyphs.thumb, Self.barStyle(.accent, on: fill, in: environment))
    }
    guard let track = glyphs.track else {
      return (" ", Style(background: fill))
    }
    return (track, Self.barStyle(.border, on: fill, in: environment))
  }

  /// The cell ``cell(_:of:on:in:)`` gives, with the track of a kind that has the focus in
  /// `focus`: bold, and heavy along a column. A style without a track has one then too,
  /// since nothing else says where the focus is.
  package func cell(
    _ index: Int, of thumb: ScrollThumb, isFocused: Bool, on fill: Color,
    in environment: EnvironmentValues
  ) -> (text: String, style: Style) {
    let isThumb = (thumb.start..<(thumb.start + thumb.length)).contains(index)
    guard isFocused, !isThumb else {
      return cell(index, of: thumb, on: fill, in: environment)
    }
    let isASCII = environment.charset == .ascii
    let track =
      switch axis {
      case .horizontal: isASCII ? "-" : "─"
      case .vertical: isASCII ? "|" : "┃"
      }
    return (
      track,
      Self.barStyle(.focus, on: fill, in: environment).merging(Style(attributes: .bold))
    )
  }
}
