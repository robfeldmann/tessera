import TesseraCore

/// Where an overlay's card goes in the layer.
@_spi(Looks) public enum OverlayAnchor: Hashable, PropValue, Sendable {
  /// Horizontally centered, near the bottom of the layer.
  case bottom
  /// Beside the caret of the editor or input whose full id is the one given.
  case caret(String)
  /// Centered in the layer.
  case center
  /// Beside the node whose full id is the one given, on `side` of it (below when `nil`).
  case node(String, side: OverlayAnchorSide? = nil)
  /// Horizontally centered, near the top of the layer.
  case top

  package static var propKinds: PropKinds { [.name, .record] }

  package static var names: Set<String> { ["bottom", "center", "top"] }

  package static var fields: Set<String> { ["caret", "node"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .bottom: .name("bottom")
    case .caret(let id): .record(["caret": .string(id)])
    case .center: .name("center")
    case .node(let id, let side):
      .record([
        "node": .record(
          side.map { ["id": .string(id), "side": $0.descriptionValue] }
            ?? ["id": .string(id)]
        )
      ])
    case .top: .name("top")
    }
  }
}

/// Which side of a node an anchored overlay goes on.
@_spi(Looks) public enum OverlayAnchorSide: NamedOption {
  /// Above the node.
  case above
  /// Below the node.
  case below
}

/// The edge of the layer an overlay docks to.
@_spi(Kinds)
public enum OverlaySide: CaseIterable, CustomStringConvertible, Hashable, PropValue,
  Sendable
{
  /// Docked at the bottom, as a drawer.
  case bottom
  /// A full-height sheet on the leading edge.
  case leading
  /// A full-height sheet on the trailing edge.
  case trailing

  package static var propKinds: PropKinds { .name }
  package static var names: Set<String> { Set(allCases.map(\.description)) }
  package var descriptionValue: DescriptionValue { .name(description) }

  /// The edge as the host names it, which knows the sides as left and right.
  public var description: String {
    switch self {
    case .bottom: "bottom"
    case .leading: "left"
    case .trailing: "right"
    }
  }
}

/// How large an overlay is: the card's width, or with a side a sheet's width or a drawer's
/// height.
@_spi(Kinds) public enum OverlaySize: Hashable, PropValue, Sendable {
  /// This fraction of the layer, which only a docked overlay honors.
  case fraction(Double)
  /// Takes up the whole layer; docked, same as ``md``.
  case full
  /// Large.
  case lg
  /// Medium.
  case md
  /// Small.
  case sm

  package static var propKinds: PropKinds { [.name, .record] }

  package static var names: Set<String> { ["full", "lg", "md", "sm"] }

  package static var fields: Set<String> { ["fraction"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .fraction(let fraction): .record(["fraction": .number(fraction)])
    case .full: .name("full")
    case .lg: .name("lg")
    case .md: .name("md")
    case .sm: .name("sm")
    }
  }
}

/// How an overlay is sent, one case for each ``OverlayStyle`` that names its look.
package enum OverlayVariant: NamedOption {
  /// Flush with the edge.
  case edge
  /// Floating off the edge with rounded corners.
  case inset
}
