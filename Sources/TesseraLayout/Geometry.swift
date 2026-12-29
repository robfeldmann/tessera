import TesseraCore

/// A direction in terminal-cell layout.
public enum Axis: Equatable, Sendable {
  case horizontal
  case vertical

  /// A set of enabled layout axes.
  public struct Set: OptionSet, Sendable {
    public static let all: Self = [.horizontal, .vertical]
    public static let horizontal = Self(rawValue: 1 << 0)
    public static let vertical = Self(rawValue: 1 << 1)

    public let rawValue: UInt8

    public init(rawValue: UInt8) {
      self.rawValue = rawValue
    }
  }
}

/// Horizontal placement inside retained layout slack.
public enum HorizontalAlignment: Equatable, Sendable {
  case center
  case leading
  case trailing
}

/// Vertical placement inside retained layout slack.
public enum VerticalAlignment: Equatable, Sendable {
  case bottom
  case center
  case top
}

/// Two-axis placement inside retained layout slack.
public struct Alignment: Equatable, Sendable {
  public static let topLeading = Self(horizontal: .leading, vertical: .top)
  public static let top = Self(horizontal: .center, vertical: .top)
  public static let topTrailing = Self(horizontal: .trailing, vertical: .top)
  public static let leading = Self(horizontal: .leading, vertical: .center)
  public static let center = Self(horizontal: .center, vertical: .center)
  public static let trailing = Self(horizontal: .trailing, vertical: .center)
  public static let bottomLeading = Self(horizontal: .leading, vertical: .bottom)
  public static let bottom = Self(horizontal: .center, vertical: .bottom)
  public static let bottomTrailing = Self(horizontal: .trailing, vertical: .bottom)

  public let horizontal: HorizontalAlignment
  public let vertical: VerticalAlignment

  public init(
    horizontal: HorizontalAlignment,
    vertical: VerticalAlignment
  ) {
    self.horizontal = horizontal
    self.vertical = vertical
  }
}

/// The stack, or the pane of a split, nearest around a view.
private struct StackAround: Equatable {
  var axis: Axis?
  var givesHeight = false
}

private enum StackAroundKey: EnvironmentKey {
  static let defaultValue = StackAround()
}

private enum StacksRowsKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  /// The axis of the stack nearest around the view, `nil` outside one. A container that is
  /// no stack sets it to `nil` for what it holds.
  package var _stackAxis: Axis? {
    get { self[StackAroundKey.self].axis }
    set { self[StackAroundKey.self] = StackAround(axis: newValue) }
  }

  /// Whether what holds the view gives it a height to fill whether or not it grows: a row
  /// that stretches its children, or a pane of a split. Setting the axis unsets it.
  package var _stackGivesHeight: Bool {
    get { self[StackAroundKey.self].givesHeight }
    set { self[StackAroundKey.self].givesHeight = newValue }
  }

  /// Whether the rows of this subtree lay their children out as columns, as a footer too
  /// narrow for its buttons in a row asks.
  package var stacksRows: Bool {
    get { self[StacksRowsKey.self] }
    set { self[StacksRowsKey.self] = newValue }
  }
}

package func _alignmentOffset(
  slack: Int,
  alignment: HorizontalAlignment
) -> Int {
  switch alignment {
  case .leading:
    0
  case .center:
    slack / 2
  case .trailing:
    slack
  }
}

package func _alignmentOffset(
  slack: Int,
  alignment: VerticalAlignment
) -> Int {
  switch alignment {
  case .top:
    0
  case .center:
    slack / 2
  case .bottom:
    slack
  }
}
