import TesseraCore
import TesseraTerminalCore

/// A one-cell rule oriented across its enclosing stack's cross axis.
public struct Divider: Equatable, LeafView {
  public typealias Body = Never

  /// Creates a light divider whose orientation follows the nearest linear stack.
  public init() {}

  public func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    switch environment._stackAxis {
    case .horizontal:
      TerminalSize(columns: 1, rows: proposal.height ?? 1)
    case .vertical, nil:
      TerminalSize(columns: proposal.width ?? 1, rows: 1)
    }
  }

  public func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    let ascii = environment.charset == .ascii
    let horizontal = ascii ? "-" : "─"
    let vertical = ascii ? "|" : "│"
    let paint = environment.defaultStyle
    switch environment._stackAxis {
    case .horizontal:
      for row in 0..<region.bounds.size.rows {
        region.write(vertical, at: TerminalPosition(column: 0, row: row), style: paint)
      }
    case .vertical, nil:
      region.write(
        String(repeating: horizontal, count: max(region.bounds.size.columns, 0)),
        at: TerminalPosition(column: 0, row: 0),
        style: paint
      )
    }
  }
}

extension Divider: DescribedView {
  /// A `rule`, whose orientation the described surface takes from its stack.
  package var viewDescription: ViewDescription {
    ViewDescription(role: "rule")
  }
}
