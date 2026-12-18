import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// A one-row strip of key hints: `⏎ change · ⇥ next tab · esc close`.
///
/// The legend is built from the keys the screen declares, so it always matches what the
/// keys do. Its entries are the keys of the focused view and of the views that hold it,
/// innermost first, then the keys of the visible views that take no focus, each key once,
/// the first declaration winning. A key a visible view already draws on screen, as a
/// button draws its own, is left out, so a screen never shows a key twice; a key a view
/// declares without drawing it, as a button group does for a child it dropped, is listed.
/// Keys that share a description are one entry: `↑` and `↓` declared as `move` read `↑↓
/// move`.
///
/// The legend draws only: it takes no focus and consumes no keys. The app places it where
/// the legend belongs. Its entries are one row of single-line text, and when the row is
/// too narrow it drops whole entries, the lowest declared priority first, and entries of
/// equal priority together; it never cuts an entry or wraps one onto a second row. Below
/// the width of the entries that cannot drop, it draws nothing. It keeps its ideal width
/// and leads in any room it is given.
///
/// ```swift
/// VStack {
///   Content()
///   KeyLegend()
/// }
/// ```
public struct KeyLegend: View {
  /// How the legend draws each key.
  public enum Look: Equatable, Sendable {
    /// The key in bold `secondary`, then its description, entries apart by a rule in
    /// `border`.
    case plain

    /// The key on a keycap, then its description, entries two cells apart. Where the
    /// terminal paints no fill for `surface`, the legend draws the plain look.
    case keycaps
  }

  /// How the legend draws each key.
  public var look: Look

  public var body: some View {
    DeclaredKeysReader { declared in
      EnvironmentReader { environment in
        KeyLegendRow(
          entries: KeyLegendEntry.entries(from: declared),
          look: look,
          roles: environment.styleRoles,
          charset: environment.charset)
      }
    }
  }

  /// A legend in `look`.
  public init(look: Look = .plain) {
    self.look = look
  }
}

/// One entry of the legend: the keys that share a description, and the priority that
/// keeps the entry as the row narrows.
package struct KeyLegendEntry: Equatable, Sendable {
  /// The keys, in declared order.
  package var keys: [KeyPattern]

  /// What the keys do.
  package var label: String

  /// The larger value is kept longer.
  package var priority: Double

  /// The entries the legend shows for `declared`, in the order it shows them.
  ///
  /// Only the keys of the focused view, of the views that hold it, and of views that take
  /// no focus are listed, as routing offers them: the focused view first, then the views
  /// that hold it innermost first, then the rest in document order. A key drawn on screen
  /// by a visible view is left out wherever it is declared, and a key two entries declare
  /// is listed once, at its first declaration. Entries with one description are one entry.
  package static func entries(from declared: [DeclaredKey]) -> [Self] {
    let drawn = declared.filter(\.declaration.isDrawn).map(\.declaration.key)
    let focused = declared.filter { $0.stage == .focused }
    var held: [[DeclaredKey]] = []
    for key in declared where key.stage == .ancestor {
      if held.last?.first?.node == key.node {
        held[held.count - 1].append(key)
      } else {
        held.append([key])
      }
    }
    let others = declared.filter { $0.stage == .declared && !$0.takesFocus }

    var seen: [KeyPattern] = []
    var entries: [Self] = []
    for key in focused + held.reversed().flatMap(\.self) + others {
      let declaration = key.declaration
      guard !drawn.contains(declaration.key), !seen.contains(declaration.key) else {
        continue
      }
      seen.append(declaration.key)
      if let index = entries.firstIndex(where: { $0.label == declaration.label }) {
        entries[index].keys.append(declaration.key)
        entries[index].priority = max(entries[index].priority, declaration.priority)
      } else {
        entries.append(
          Self(
            keys: [declaration.key], label: declaration.label,
            priority: declaration.priority))
      }
    }
    return entries
  }

  private static func arrow(of code: KeyCode) -> String? {
    switch code {
    case .up: "up"
    case .down: "down"
    case .left: "left"
    case .right: "right"
    default: nil
    }
  }

  private static func spelling(of key: KeyPattern, in charset: Charset) -> String {
    var modifiers: [String] = []
    for (modifier, id) in [
      (Modifiers.control, "ctrl"), (.alt, "alt"), (.shift, "shift"), (.super, "cmd"),
      (.meta, "cmd"), (.hyper, "hyper"),
    ] where key.modifiers.contains(modifier) {
      modifiers.append(id)
    }
    let base: String
    if let arrow = arrow(of: key.code) {
      base = charset == .ascii ? arrow : KeyGlyph.label(arrow, in: charset)
    } else {
      base = codeText(key.code, in: charset)
    }
    guard !modifiers.isEmpty else {
      return base
    }
    let glyphs = modifiers.map { KeyGlyph.label($0, in: charset) }
    return charset == .ascii
      ? (glyphs + [base]).joined(separator: "+") : glyphs.joined() + base
  }

  private static func codeText(_ code: KeyCode, in charset: Charset) -> String {
    let id: String
    switch code {
    case .character(let character):
      return character == " " ? KeyGlyph.label("space", in: charset) : String(character)
    case .enter: id = "enter"
    case .escape: id = "esc"
    case .tab: id = "tab"
    case .backspace: id = "backspace"
    case .delete: id = "delete"
    case .home: id = "home"
    case .end: id = "end"
    case .pageUp: id = "pageup"
    case .pageDown: id = "pagedown"
    case .function(let number): id = "f\(number)"
    default: id = String(describing: code)
    }
    return KeyGlyph.label(id, in: charset)
  }

  /// The keys as the legend spells them in `charset`: arrows as arrows, run together,
  /// and every other key as its glyph, or its word in ASCII, joined by `/`.
  func keyText(in charset: Charset) -> String {
    let spelled = keys.map { Self.spelling(of: $0, in: charset) }
    let arrows = keys.allSatisfy {
      $0.modifiers.isEmpty && Self.arrow(of: $0.code) != nil
    }
    return spelled.joined(separator: arrows && charset != .ascii ? "" : "/")
  }
}

/// The legend's row: the candidates for the width, each the entries that remain after one
/// more drop, and the first that fits.
private struct KeyLegendRow: View {
  let entries: [KeyLegendEntry]
  let look: KeyLegend.Look
  let roles: StyleRoles
  let charset: Charset

  var body: some View {
    // Candidate `n` keeps the entries whose priority is at least the `n`th lowest
    // priority present, so equal priorities drop as a unit; the last candidate is empty.
    let thresholds = Array(Set(entries.map(\.priority))).sorted()
    let candidates = thresholds.map { threshold in
      spans(of: entries.filter { $0.priority >= threshold })
    }
    ViewThatFits(in: .horizontal) {
      ForEach(Array((candidates + [[]]).enumerated()), id: \.offset) { _, spans in
        if spans.isEmpty {
          // A view of no size, not `EmptyView`, which is no child at all and so could
          // not be the one the row falls back to.
          Spacer().frame(width: 0, height: 0)
        } else {
          TesseraCore.Text(spans).lineLimit(1)
        }
      }
    }
  }

  private var keycaps: Bool {
    look == .keycaps && roles[.surface].background != .default
  }

  private func spans(of entries: [KeyLegendEntry]) -> [TextSpan] {
    let key = roles[.secondary].merging(Style(attributes: .bold))
    let description = roles[.secondary]
    let rule = roles[.border]
    let separator = charset == .ascii ? " | " : " · "
    var spans: [TextSpan] = []
    for (index, entry) in entries.enumerated() {
      let text = entry.keyText(in: charset)
      if keycaps {
        if index > 0 {
          spans.append(TextSpan("  "))
        }
        spans.append(TextSpan(Keycap.padded(text), style: roles.keycap))
        spans.append(TextSpan(" \(entry.label)", style: description))
      } else {
        if index > 0 {
          spans.append(TextSpan(separator, style: rule))
        }
        spans.append(TextSpan(text, style: key))
        spans.append(TextSpan(" \(entry.label)", style: description))
      }
    }
    return spans
  }
}
