import TesseraCore
import TesseraTerminalCore

/// What a ``ScrollView`` holds as it was last laid out: the size of its content, the size
/// of the viewport that shows it, and the offset the content is drawn at.
///
/// A program reads it through ``ScrollView/onScrollGeometryChange(_:)``, to page by its own
/// keys or to show whether there is anything to scroll:
///
/// ```swift
/// let page = geometry.offset.row + geometry.viewportSize.rows - 1
/// offset.row = min(page, geometry.maximumOffset.row)
/// let scrolls = geometry.maximumOffset.row > 0
/// ```
public struct ScrollGeometry: Equatable, Sendable {
  private let port: ScrollPort

  /// The size the content measured at.
  ///
  /// On an axis the view scrolls, the content measures at its ideal length; on the other it
  /// is offered the viewport's.
  public var contentSize: TerminalSize {
    port.contentSize
  }

  /// The size of the part of the view that shows the content, which is the view's frame.
  public var viewportSize: TerminalSize {
    port.viewportSize
  }

  /// The offset the content is drawn at, between zero and ``maximumOffset`` on each axis.
  public var offset: TerminalPosition {
    port.offset
  }

  /// The largest offset that still fills the viewport: `max(content - viewport, 0)` on each
  /// axis the view scrolls, and zero on an axis it does not.
  public var maximumOffset: TerminalPosition {
    port.maximumOffset
  }

  package init(_ port: ScrollPort) {
    self.port = port
  }
}

extension ScrollView {
  package var reportsPort: Bool {
    geometryAction != nil
  }

  package func reportPort(_ port: ScrollPort) {
    geometryAction?(ScrollGeometry(port))
  }
}
