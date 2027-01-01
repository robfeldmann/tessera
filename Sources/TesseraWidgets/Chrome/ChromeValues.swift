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

/// The edge of the window an overlay docks to.
public enum OverlaySide: CaseIterable, Hashable, PropValue, Sendable {
  /// Docked at the bottom, as a drawer.
  case bottom
  /// A full-height sheet on the leading edge.
  case leading
  /// A full-height sheet on the trailing edge.
  case trailing

  package static var propKinds: PropKinds { .name }
  package static var names: Set<String> { Set(allCases.map(\.name)) }
  package var descriptionValue: DescriptionValue { .name(name) }

  /// The edge as the host names it, which knows the sides as left and right.
  private var name: String {
    switch self {
    case .bottom: "bottom"
    case .leading: "left"
    case .trailing: "right"
    }
  }
}

/// How large an overlay is: the card's width, or with a side a sheet's width or a drawer's
/// height. No size is more than the window has.
public enum OverlaySize: Hashable, PropValue, Sendable {
  /// This fraction, from 0 to 1, of the window: of its width for a card or a side sheet, of
  /// its height for a drawer. A side sheet still leaves a wide window 4 columns of page.
  case fraction(Double)
  /// A card that takes the whole window. A docked overlay reads it as ``md``.
  case full
  /// A card 90 columns wide, a side sheet 70, a drawer three quarters of the rows.
  case lg
  /// A card 60 columns wide, a side sheet 50, a drawer half the rows.
  case md
  /// A card or a side sheet 40 columns wide, a drawer as tall as its content.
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
