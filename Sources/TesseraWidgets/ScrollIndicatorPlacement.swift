import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Where a scroll view draws the ``ScrollIndicator`` of an axis its content overflows.
public struct ScrollIndicatorPlacement: Equatable, Hashable, Sendable {
  private enum Storage: Equatable, Hashable, Sendable {
    case border
    case reserved
  }

  /// The scroll view draws the thumb of its vertical indicator on the right edge of the
  /// `Box` around it, which is the track, and keeps the column the indicator would take
  /// for its content. The thumb is that of the scroll view's ``ScrollIndicatorStyle``,
  /// whose track is not drawn.
  ///
  /// The placement applies when the nearest box above the scroll view holds it with no
  /// other scroll view, and no `border()`, between them; otherwise the scroll view draws
  /// as ``reserved``. The box draws the thumb with its ring, on the edge rows beside the
  /// viewport between its corners, and draws nothing there while the content fits. A box
  /// carries the thumb of one overflowing scroll view; another that overflows under the
  /// same box draws as ``reserved``. A horizontal indicator keeps its reserved row.
  public static let border = Self(storage: .border)

  /// The scroll view takes a column at its trailing edge, and a row at its bottom, for the
  /// indicator of each axis its content overflows. A list or a table draws this way unless
  /// another placement is set.
  public static let reserved = Self(storage: .reserved)

  private let storage: Storage
}

private enum ScrollIndicatorPlacementKey: EnvironmentKey {
  static let defaultValue: ScrollIndicatorPlacement? = nil
}

extension EnvironmentValues {
  /// Where the program asked for the indicator of the nearest scroll view, or `nil` to
  /// leave it to the view: a ``ScrollView`` puts it on the edge of the box around it, and
  /// other views that scroll reserve cells for it.
  package var askedScrollIndicatorPlacement: ScrollIndicatorPlacement? {
    get { self[ScrollIndicatorPlacementKey.self] }
    set { self[ScrollIndicatorPlacementKey.self] = newValue }
  }

  /// Where the nearest ``ScrollView`` draws the indicator of an axis its content overflows.
  package var scrollIndicatorPlacement: ScrollIndicatorPlacement {
    get { askedScrollIndicatorPlacement ?? .reserved }
    set { askedScrollIndicatorPlacement = newValue }
  }
}

extension View {
  /// Sets where the scroll views in this view draw an indicator their content overflows.
  ///
  /// Each scroll view reads the value of the nearest `scrollIndicatorPlacement(_:)` above
  /// it. Where there is none, a ``ScrollView`` takes ``ScrollIndicatorPlacement/border``
  /// and other views that scroll take ``ScrollIndicatorPlacement/reserved``. In this
  /// example the log keeps its indicator in a column of its own, inside the box:
  ///
  /// ```swift
  /// Box(title: "Build") {
  ///   ScrollView {
  ///     ForEach(log, id: \.self) { Text($0) }
  ///   }
  /// }
  /// .scrollIndicatorPlacement(.reserved)
  /// ```
  public func scrollIndicatorPlacement(
    _ placement: ScrollIndicatorPlacement
  ) -> some View {
    environment(\.scrollIndicatorPlacement, placement)
  }
}

/// The layout value that marks a scroll view's indicator drawn on the edge of a box among
/// its subviews.
package enum ScrollEdgeMarkKey: LayoutValueKey {
  package static let defaultValue = false
}

/// The vertical indicator a scroll view draws on the edge of the box around it, read from
/// the port of the scroll view's node as it is when the frame is drawn.
///
/// While the content overflows, the scroll view places the mark with no columns over the
/// viewport's rows, and the box draws the thumb through it beside them. When another
/// scroll view holds the box's edge, the scroll view keeps a column and the mark draws in
/// it as the reserved indicator does.
struct ScrollEdgeMark: Equatable, LeafView, _LayoutValueProvider, _ScrollEdgeRider {
  typealias Body = Never

  let port: () -> ScrollPort?

  var scrollPort: ScrollPort? { port() }

  static func == (lhs: Self, rhs: Self) -> Bool {
    true
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: max(proposal.width ?? 0, 0), rows: max(proposal.height ?? 0, 0))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    guard region.bounds.size.columns > 0 else {
      return
    }
    ScrollMark(axis: .vertical, port: port)
      .render(in: &region, state: &state, environment: environment)
  }

  func drawEdge(
    in region: inout RenderRegion, column: Int, track: Range<Int>,
    environment: EnvironmentValues, riderEnvironment: EnvironmentValues
  ) {
    guard !track.isEmpty, let port = port(),
      port.contentSize.rows > port.viewportSize.rows
    else {
      return
    }
    let indicator = ScrollIndicator(
      axis: .vertical, contentExtent: port.contentSize.rows,
      viewportExtent: port.viewportSize.rows, effectiveOffset: port.offset.row)
    let thumb = indicator.thumb(track: track.count)
    // The style is the scroll view's; the charset and the colour are the edge's.
    let glyph = riderEnvironment.scrollIndicatorStyle
      .glyphs(along: .vertical, in: environment.charset).thumb
    let style = ScrollIndicator.barStyle(
      .accent, on: environment.defaultStyle.background, in: environment)
    for row in thumb.start..<(thumb.start + thumb.length) {
      region.write(
        glyph, at: TerminalPosition(column: column, row: track.lowerBound + row),
        style: style)
    }
  }

  func _layoutValue(for key: ObjectIdentifier) -> Any? {
    key == ObjectIdentifier(ScrollEdgeMarkKey.self) ? true : nil
  }
}
