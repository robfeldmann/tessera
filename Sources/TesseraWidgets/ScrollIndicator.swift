import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A strip that shows where the visible part of a scrollable axis lies in its content: a
/// thumb as long as the share of the content in view, on a track.
///
/// The strip is output only. It takes no focus, key, or mouse, and it never decides
/// whether a scroll view has overflow: the view that scrolls draws one for an axis that
/// overflows, in the column or row it reserves for it, and draws none for an axis whose
/// content fits.
///
/// The axis the strip lies along is its length. `.vertical` makes a column one cell
/// wide, with a `█` thumb on a `│` track; `.horizontal` makes a row one cell high,
/// with a `━` thumb on a `─` track, or a `🬋` thumb in a Nerd Font. In ASCII the thumb is
/// `#` and the track `|` on a column and `-` on a row. The thumb paints in the `accent`
/// role and the track in `border`, and they keep their glyphs when colour is off.
///
/// The track is the length layout gives the strip, one cell across. A strip given no length
/// proposes the viewport's. The thumb is at least one cell and touches each end of the
/// track at the first and the last offset.
///
/// ```swift
/// ScrollIndicator(
///   axis: .vertical, contentExtent: 40, viewportExtent: 10, effectiveOffset: 15)
/// ```
public struct ScrollIndicator: Equatable, LeafView {
  public typealias Body = Never

  /// The two glyphs a strip along an axis draws with, in a charset.
  private struct Glyphs {
    var thumb: String
    var track: String

    init(axis: Axis, environment: EnvironmentValues) {
      switch (axis, environment.charset) {
      case (.vertical, .ascii): (thumb, track) = ("#", "|")
      case (.vertical, _): (thumb, track) = ("█", "│")
      case (.horizontal, .ascii): (thumb, track) = ("#", "-")
      case (.horizontal, .nerdFont): (thumb, track) = ("\u{1FB0B}", "─")
      case (.horizontal, .unicode): (thumb, track) = ("━", "─")
      }
    }
  }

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
    switch axis {
    case .vertical:
      let thumb = thumb(track: size.rows)
      for row in 0..<size.rows {
        let mark = cell(row, of: thumb, in: environment)
        region.write(
          mark.text, at: TerminalPosition(column: 0, row: row), style: mark.style)
      }
    case .horizontal:
      let thumb = thumb(track: size.columns)
      let glyphs = Glyphs(axis: axis, environment: environment)
      let roles = environment.styleRoles
      let after = thumb.start + thumb.length
      region.write(
        String(repeating: glyphs.track, count: thumb.start),
        at: TerminalPosition(column: 0, row: 0), style: roles[.border])
      region.write(
        String(repeating: glyphs.thumb, count: thumb.length),
        at: TerminalPosition(column: thumb.start, row: 0), style: roles[.accent])
      region.write(
        String(repeating: glyphs.track, count: size.columns - after),
        at: TerminalPosition(column: after, row: 0), style: roles[.border])
    }
  }

  /// The thumb on a track of `track` cells.
  package func thumb(track: Int) -> ScrollThumb {
    ScrollThumb(
      track: track, content: contentExtent, viewport: viewportExtent,
      offset: effectiveOffset)
  }

  /// The cell at `index` of the track, drawn in the environment's charset: the thumb in
  /// `accent`, the track in `border`.
  package func cell(
    _ index: Int, of thumb: ScrollThumb, in environment: EnvironmentValues
  ) -> (text: String, style: Style) {
    let glyphs = Glyphs(axis: axis, environment: environment)
    let isThumb = (thumb.start..<(thumb.start + thumb.length)).contains(index)
    return (
      isThumb ? glyphs.thumb : glyphs.track,
      environment.styleRoles[isThumb ? .accent : .border]
    )
  }
}
