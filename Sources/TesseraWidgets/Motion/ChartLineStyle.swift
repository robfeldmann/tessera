import TesseraCore

/// How a ``Chart`` draws its lines.
///
/// A style changes only the stroke of a line: an area, bars and a sparkline are the same in
/// both, and so is every line in ASCII.
public struct ChartLineStyle: Equatable, Hashable, Sendable {
  private enum Storage: Equatable, Hashable, Sendable {
    case braille
    case joined
  }

  // swiftformat:sort:begin
  /// Braille dots, two to a column and four to a row, so that a slope looks like a slope:
  /// the clearer of the two for a value that moves.
  public static let braille = Self(storage: .braille)

  /// One solid stroke a row high with a corner at every step, `╭╮╰╯│─`: the clearer of the
  /// two for a value that holds and then jumps.
  public static let joined = Self(storage: .joined)
  // swiftformat:sort:end

  private let storage: Storage
}

private enum ChartLineStyleKey: EnvironmentKey {
  static let defaultValue = ChartLineStyle.braille
}

extension EnvironmentValues {
  /// How the nearest ``Chart`` draws its lines.
  package var chartLineStyle: ChartLineStyle {
    get { self[ChartLineStyleKey.self] }
    set { self[ChartLineStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the charts in this view draw their lines.
  ///
  /// Each chart takes the value of the nearest `chartLineStyle(_:)` above it;
  /// ``ChartLineStyle/braille`` is the default. A terminal that draws a chart itself, from
  /// its description, draws its own lines: the style is not part of the description. The modifiers that
  /// belong to ``Chart`` come before it.
  ///
  /// ```swift
  /// Chart(line: replicas)
  ///   .chartLineStyle(.joined)
  /// ```
  public func chartLineStyle(_ style: ChartLineStyle) -> some View {
    environment(\.chartLineStyle, style)
  }
}
