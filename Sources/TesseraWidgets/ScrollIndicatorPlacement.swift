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
  /// for its content.
  ///
  /// The placement applies when the nearest box above the scroll view holds it with no
  /// other scroll view between them; otherwise the scroll view draws as
  /// ``reserved``. The box draws the thumb after its content, on the rows between its
  /// corners, and draws nothing there while the content fits. A horizontal indicator
  /// keeps its reserved row.
  public static let border = Self(storage: .border)

  /// The scroll view takes a column at its trailing edge, and a row at its bottom, for the
  /// indicator of each axis its content overflows.
  public static let reserved = Self(storage: .reserved)

  private let storage: Storage
}

private enum ScrollIndicatorPlacementKey: EnvironmentKey {
  static let defaultValue = ScrollIndicatorPlacement.reserved
}

extension EnvironmentValues {
  /// Where the nearest scroll view draws the indicator of an axis its content overflows.
  package var scrollIndicatorPlacement: ScrollIndicatorPlacement {
    get { self[ScrollIndicatorPlacementKey.self] }
    set { self[ScrollIndicatorPlacementKey.self] = newValue }
  }
}

extension View {
  /// Sets where the scroll views in this view draw an indicator their content overflows.
  ///
  /// Each scroll view reads the value of the nearest `scrollIndicatorPlacement(_:)` above
  /// it; ``ScrollIndicatorPlacement/reserved`` is the default. In this example the log's
  /// thumb rides the right edge of the box, and the log keeps the box's whole interior:
  ///
  /// ```swift
  /// Box(title: "Build") {
  ///   ScrollView {
  ///     ForEach(log, id: \.self) { Text($0) }
  ///   }
  /// }
  /// .scrollIndicatorPlacement(.border)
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

/// The vertical indicator a scroll view draws on the edge of the box around it: a subview
/// with no cells, through which the box draws the thumb, read from the port of the scroll
/// view's node as it is when the frame is drawn.
struct ScrollEdgeMark: Equatable, LeafView, _LayoutValueProvider, _ScrollEdgeRider {
  typealias Body = Never

  let port: () -> ScrollPort?

  static func == (lhs: Self, rhs: Self) -> Bool {
    true
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: 0, rows: 0)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {}

  func drawEdge(in region: inout RenderRegion, environment: EnvironmentValues) {
    let track = region.bounds.size.rows
    guard let port = port(), region.bounds.size.columns > 0, track > 0,
      port.contentSize.rows > port.viewportSize.rows
    else {
      return
    }
    let indicator = ScrollIndicator(
      axis: .vertical, contentExtent: port.contentSize.rows,
      viewportExtent: port.viewportSize.rows, effectiveOffset: port.offset.row)
    let thumb = indicator.thumb(track: track)
    for row in thumb.start..<(thumb.start + thumb.length) {
      let mark = indicator.cell(row, of: thumb, in: environment)
      region.write(
        mark.text, at: TerminalPosition(column: 0, row: row), style: mark.style)
    }
  }

  func _layoutValue(for key: ObjectIdentifier) -> Any? {
    key == ObjectIdentifier(ScrollEdgeMarkKey.self) ? true : nil
  }
}
