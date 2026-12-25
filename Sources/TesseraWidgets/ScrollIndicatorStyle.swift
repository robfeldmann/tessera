import TesseraCore
import TesseraLayout

/// The glyphs a ``ScrollIndicator`` draws its thumb and its track with.
///
/// Each style fixes the pair for a column and the pair for a row together, so a thumb is
/// never paired with a track it was not designed for, and no style pairs a thumb with a
/// track of the same glyph. A style changes only the glyphs: the thumb has the same length
/// and place in every one, and paints in the `accent` role on a track in `border`.
///
/// A row's cell is about twice as tall as it is wide, so the thumb of a row is as thick as
/// the thumb of the same style's column. `🬋` and `🮂` are Symbols for Legacy Computing,
/// which only a Nerd Font is asked to draw; the Unicode charset draws `━` and `▔` in their
/// place. In ASCII every style's thumb is `#` and its track `|` on a column and `-` on a
/// row, except that ``thumbOnly`` has no track in any charset.
public struct ScrollIndicatorStyle: Equatable, Hashable, Sendable {
  private enum Storage: Equatable, Hashable, Sendable {
    case dashed
    case dotted
    case heavy
    case inner
    case outer
    case standard
    case thin
    case thumbOnly
  }

  // swiftformat:sort:begin
  /// A `█` thumb on a `╎` track, and a `🬋` thumb on a `╌` track on a row.
  public static let dashed = Self(storage: .dashed)

  /// A `█` thumb on a `┊` track, and a `🬋` thumb on a `┈` track on a row.
  public static let dotted = Self(storage: .dotted)

  /// A `█` thumb that covers a `┃` track, and a `🬋` thumb on a `━` track on a row, which
  /// is `─` in the Unicode charset.
  public static let heavy = Self(storage: .heavy)

  /// A `▌` thumb on a `│` track, toward the content, and a `🮂` thumb on a `─` track on a
  /// row.
  public static let inner = Self(storage: .inner)

  /// A `▐` thumb on a `│` track, toward the edge of the screen, and a `▂` thumb on a `─`
  /// track on a row.
  public static let outer = Self(storage: .outer)

  /// A `█` thumb on a `│` track, and a `🬋` thumb on a `─` track on a row.
  public static let standard = Self(storage: .standard)

  /// A `┃` thumb on a `│` track, and a `━` thumb on a `─` track on a row.
  public static let thin = Self(storage: .thin)

  /// A `█` thumb, and a `🬋` thumb on a row, with no track: the cells beside the thumb are
  /// left as they are.
  public static let thumbOnly = Self(storage: .thumbOnly)
  // swiftformat:sort:end

  private let storage: Storage

  /// The thumb and the track of a strip along `axis` in `charset`; a `nil` track paints no
  /// cell.
  func glyphs(along axis: Axis, in charset: Charset) -> (thumb: String, track: String?) {
    if charset == .ascii {
      let track = axis == .vertical ? "|" : "-"
      return ("#", storage == .thumbOnly ? nil : track)
    }
    switch axis {
    case .vertical:
      switch storage {
      case .dashed: return ("█", "╎")
      case .dotted: return ("█", "┊")
      case .heavy: return ("█", "┃")
      case .inner: return ("▌", "│")
      case .outer: return ("▐", "│")
      case .standard: return ("█", "│")
      case .thin: return ("┃", "│")
      case .thumbOnly: return ("█", nil)
      }
    case .horizontal:
      let isNerdFont = charset == .nerdFont
      let bar = isNerdFont ? "\u{1FB0B}" : "━"
      switch storage {
      case .dashed: return (bar, "╌")
      case .dotted: return (bar, "┈")
      case .heavy: return (bar, isNerdFont ? "━" : "─")
      case .inner: return (isNerdFont ? "\u{1FB82}" : "▔", "─")
      case .outer: return ("▂", "─")
      case .standard: return (bar, "─")
      case .thin: return ("━", "─")
      case .thumbOnly: return (bar, nil)
      }
    }
  }
}

private enum ScrollIndicatorStyleKey: EnvironmentKey {
  static let defaultValue = ScrollIndicatorStyle.standard
}

extension EnvironmentValues {
  /// The glyphs the nearest ``ScrollIndicator`` draws with.
  package var scrollIndicatorStyle: ScrollIndicatorStyle {
    get { self[ScrollIndicatorStyleKey.self] }
    set { self[ScrollIndicatorStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets the glyphs the scroll indicators in this view draw with.
  ///
  /// Each indicator takes the value of the nearest `scrollIndicatorStyle(_:)` above it,
  /// whether a ``ScrollView``, a list, a table, a tree, or a text editor draws it, or it is
  /// a ``ScrollIndicator`` placed by hand; ``ScrollIndicatorStyle/standard`` is the
  /// default. A thumb drawn on the edge of a box has its style's thumb, and the edge
  /// stands for the track. The popups of a select, a menu, and a picker keep the standard
  /// thumb. A terminal that draws a view itself, from its description, draws its own mark:
  /// the style is not part of the description.
  ///
  /// ```swift
  /// ScrollView {
  ///   ForEach(log, id: \.self) { Text($0) }
  /// }
  /// .scrollIndicatorStyle(.thin)
  /// ```
  public func scrollIndicatorStyle(_ style: ScrollIndicatorStyle) -> some View {
    environment(\.scrollIndicatorStyle, style)
  }
}
