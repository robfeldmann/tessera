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
/// the first declaration winning. While a visible view captures input, as an open menu
/// does, the entries are that view's keys alone. A key a visible view already draws on
/// screen, as a button draws its own, is left out, unless the focused view or a view that
/// holds it declares that key: the key reaches that view first, so the legend shows it. A
/// key a view declares without drawing it, as a button group does for a child it dropped,
/// is listed. Tab, which the graph answers itself, is listed only while the stop it leads
/// to has a name, under that name: `divider` for a ``SplitView`` divider, or the name the
/// program gave it. The arrows that move focus in a ``TesseraCore/View/focusGroup()``
/// read `↑↓ move`, after the focused view's keys, and go early as the row narrows. A
/// ``ScrollView`` is listed under Page Down, and at its end under Page Up; while a view has
/// focus, only in the room the other keys leave.
/// Keys that share a description are one entry only within one declaring view:
/// `↑` and `↓` that one view declares as `move` read `↑↓ move`, while two views that each
/// declare `delete` give two entries. The keys that scroll are one entry whatever views
/// they scroll: Right in a focused block and Page Down in the page around it read
/// `→/⇟ scroll`.
///
/// The legend draws only: it takes no focus and consumes no keys. The app places it where
/// the legend belongs. Its entries are one row of single-line text, and when the row is
/// too narrow it drops whole entries, the lowest declared priority first, and entries of
/// equal priority together; it never cuts an entry or wraps one onto a second row. At
/// least 20 cells wide it is always one row high, blank when it has no entries or not even
/// the entries of the highest priority fit, so what the keys declare never changes the
/// room it takes; below 20 cells it takes no room and draws nothing. It keeps its ideal
/// width and leads in any room it is given.
///
/// ``TesseraCore/View/keyLegendStyle(_:)`` sets how it draws each key.
///
/// ```swift
/// VStack {
///   Content()
///   KeyLegend()
/// }
/// ```
public struct KeyLegend: View {
  public var body: some View {
    DeclaredKeysReader(reading: KeyLegendEntry.entries(from:)) { entries in
      EnvironmentReader { environment in
        KeyLegendRowLayout {
          let row = { (entries: [KeyLegendEntry]) in
            KeyLegendRow(
              entries: entries,
              style: environment.keyLegendStyle,
              roles: environment.styleRoles,
              charset: environment.charset,
              wording: environment.wording)
          }
          let now = environment.now
          let said = entries.compactMap(\.confirmation?.until).filter { $0 > now }
          if let end = said.min() {
            // The view that says it may be out of sight, where nothing ticks it.
            TimelineView(.at(end)) { context in
              row(entries.map { $0.unconfirmed(at: context.now) })
            }
          } else {
            row(entries.map { $0.unconfirmed(at: now) })
          }
        }
      }
    }
    .layoutValue(key: FitsRoomKey.self, value: true)
  }

  /// A legend of the keys declared where focus is.
  public init() {}
}

extension View {
  /// Names the Tab stop in this view for the key legend, which lists Tab as `⇥ name`
  /// while Tab moves focus to it.
  ///
  /// Put it on the view that takes focus, or on a view around it that holds no other Tab
  /// stop. Tab is listed only while it moves focus to a stop that has a name: not to a stop
  /// without one, and not while an open menu or another view keeps Tab. On a view that
  /// holds several stops, each takes the name, so the legend also lists it while focus is
  /// already on one of them; the name nearest to a stop wins. A view that names itself, as
  /// a ``SplitView`` divider does, keeps its own name. A view that takes focus does not
  /// pass its name on to the stops it holds.
  public func tabStopName(_ name: String) -> some View {
    environment(\.tabStopName, name)
  }
}

/// One entry of the legend: the keys that share a description, and the priority that
/// keeps the entry as the row narrows.
package struct KeyLegendEntry: Equatable, Sendable {
  /// What answers the keys of an entry.
  private enum Owner: Equatable {
    case group
    /// Whichever views scroll, since one description says what all their keys do.
    case scroll
    case tab
    case view(NodeIdentity)
  }

  /// The keys, in declared order.
  package var keys: [KeyPattern]

  /// The keys of priority `-.infinity`, shown only in the room every other key leaves.
  package var spareKeys: [KeyPattern] = []

  /// Whether the keys scroll. Such an entry, once its priority has dropped it, is still
  /// shown in the room the entries that remain leave.
  package var isScroll = false

  /// What the keys do.
  package var label: String

  /// The larger value is kept longer.
  package var priority: Double
  /// What the entry says for a while in place of ``label``.
  package var confirmation: KeyDeclaration.Confirmation?

  /// The entries the legend shows for `declared`, in the order it shows them.
  ///
  /// The keys are the ones ``DeclaredKey/legendKeys(from:)`` lists. The keys one view
  /// declares with one description are one entry; the keys of two views never are, but for
  /// the keys that scroll, which are one entry whatever views they scroll. The Tab the
  /// graph lists, which no view declares, is an entry of its own, and so are the arrows of
  /// a focus group.
  package static func entries(from declared: [DeclaredKey]) -> [Self] {
    var entries: [Self] = []
    var owners: [Owner] = []
    for key in DeclaredKey.legendKeys(from: declared) {
      let declaration = key.declaration
      let owner: Owner =
        if declaration.event.isScroll {
          .scroll
        } else if key.stage != .focusMove {
          .view(key.node)
        } else if declaration.key.code == .tab {
          .tab
        } else {
          .group
        }
      if !declaration.label.isEmpty,
        let index = entries.indices.first(where: {
          owners[$0] == owner && entries[$0].label == declaration.label
        })
      {
        entries[index].keys.append(declaration.key)
        entries[index].confirmation =
          entries[index].confirmation ?? declaration.confirmation
        if declaration.priority == -.infinity {
          entries[index].spareKeys.append(declaration.key)
        }
        entries[index].priority = max(entries[index].priority, declaration.priority)
      } else {
        owners.append(owner)
        entries.append(
          Self(
            keys: [declaration.key],
            spareKeys: declaration.priority == -.infinity ? [declaration.key] : [],
            isScroll: declaration.event.isScroll,
            label: declaration.label, priority: declaration.priority,
            confirmation: declaration.confirmation))
      }
    }
    return entries
  }

  /// The id and the name of the arrow key `code`, `nil` for any other key.
  private static func arrow(
    of code: KeyCode
  ) -> (id: String, name: KeyPath<Wording.Keys, String>)? {
    switch code {
    case .up: ("up", \.up)
    case .down: ("down", \.down)
    case .left: ("left", \.left)
    case .right: ("right", \.right)
    default: nil
    }
  }

  private static func spelling(
    of key: KeyPattern, in charset: Charset, wording: Wording
  ) -> String {
    var modifiers: [String] = []
    for (modifier, id) in [
      (Modifiers.control, "ctrl"), (.alt, "alt"), (.shift, "shift"), (.super, "cmd"),
      (.meta, "cmd"), (.hyper, "hyper"),
    ] where key.modifiers.contains(modifier) {
      modifiers.append(id)
    }
    let base: String
    if let arrow = arrow(of: key.code) {
      base =
        charset == .ascii
        ? wording.keys[keyPath: arrow.name]
        : KeyGlyph.label(arrow.id, in: charset, wording: wording)
    } else {
      base = codeText(key.code, in: charset, wording: wording)
    }
    guard !modifiers.isEmpty else {
      return base
    }
    let glyphs = modifiers.map { KeyGlyph.label($0, in: charset, wording: wording) }
    return charset == .ascii
      ? (glyphs + [base]).joined(separator: "+") : glyphs.joined() + base
  }

  private static func codeText(
    _ code: KeyCode, in charset: Charset, wording: Wording
  ) -> String {
    let id: String
    switch code {
    case .character(let character):
      return character == " "
        ? KeyGlyph.label("space", in: charset, wording: wording) : String(character)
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
    return KeyGlyph.label(id, in: charset, wording: wording)
  }

  /// The entry, without what it says once that has ended.
  fileprivate func unconfirmed(at now: Duration) -> Self {
    guard let confirmation, confirmation.until <= now else {
      return self
    }
    var entry = self
    entry.confirmation = nil
    return entry
  }

  /// The keys as the legend spells them in `charset`: arrows as arrows, run together,
  /// and every other key as its glyph, or its name in `wording`, joined by `/`.
  func keyText(in charset: Charset, wording: Wording) -> String {
    let spelled = keys.map { Self.spelling(of: $0, in: charset, wording: wording) }
    let arrows = keys.allSatisfy {
      $0.modifiers.isEmpty && Self.arrow(of: $0.code) != nil
    }
    return spelled.joined(separator: arrows && charset != .ascii ? "" : "/")
  }

  /// The entry without its spare keys; `nil` when it has no other.
  fileprivate func withoutSpareKeys() -> Self? {
    var entry = self
    entry.keys.removeAll(where: spareKeys.contains)
    return entry.keys.isEmpty ? nil : entry
  }
}

/// The legend's room: one row however many entries there are, and none below the floor.
///
/// The row's height depends on the width proposed and on nothing the screen declares, so
/// the legend appearing or changing its entries never moves another view: a view beside it
/// on the last row of a scroll area stays visible, and keeps its focus.
///
/// A legend that takes a row takes at least the floor, so its measurement is stable: offered
/// the width it reported, it reports that width again and draws the same entries. A
/// container that places the legend at the width it measured, an `HStack`, a `Card`, padding,
/// never offers it less than the floor it was first offered.
private struct KeyLegendRowLayout: Layout, Equatable {
  /// The least width, in cells, at which the legend takes a row: the width of
  /// `⏎ change · esc close`.
  static let floor = 20

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard hasRoom(proposal) else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let fitted = subviews[0].sizeThatFits(
      ProposedSize(width: proposal.width, height: nil))
    return TerminalSize(columns: max(fitted.columns, Self.floor), rows: 1)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard hasRoom(proposal) else {
      return
    }
    subviews[0].place(
      at: bounds.origin,
      proposal: ProposedSize(width: bounds.size.columns, height: nil))
  }

  private func hasRoom(_ proposal: ProposedSize) -> Bool {
    proposal.width.map { $0 >= Self.floor } ?? true
  }
}

/// The legend's row: the candidates for the width, each the entries that remain after one
/// more drop, and the first that fits.
private struct KeyLegendRow: View {
  let entries: [KeyLegendEntry]
  let style: KeyLegendStyle
  let roles: StyleRoles
  let charset: Charset
  let wording: Wording

  var body: some View {
    // Each step keeps the entries whose priority is at least the next lowest present, so
    // equal priorities drop as a unit; the last candidate is empty. A spare key has only
    // the room the others leave, also in an entry it shares with a key that is not spare,
    // and so has the entry of the keys that scroll once its priority has dropped it: each
    // step is tried with them, then without.
    let thresholds = Array(Set(entries.map(\.priority))).sorted()
    let candidates =
      thresholds.filter { threshold in
        threshold > -.infinity || thresholds.count == 1
          || entries.contains { $0.priority == threshold && !$0.isScroll }
      }
      .flatMap { threshold in
        let kept = entries.filter { $0.priority >= threshold }
          .compactMap { $0.withoutSpareKeys() }
        let withSpare = entries.filter { $0.priority >= threshold || $0.isScroll }
        return withSpare == kept
          ? drawings(of: kept) : drawings(of: withSpare) + drawings(of: kept)
      }
    ViewThatFits(in: .horizontal) {
      ForEach(Array((candidates + [[]]).enumerated()), id: \.offset) { _, spans in
        if spans.isEmpty {
          // A view of no size, not `EmptyView`, which is no child at all and so could
          // not be the one the row falls back to.
          Spacer().frame(width: 0, height: 0)
        } else {
          TextRows(spans).lineLimit(1)
        }
      }
    }
  }

  private var keycaps: Bool {
    style.look == .keycaps && roles[.surface].background != .default
  }

  /// The ways to draw `entries`, of which the first that fits is drawn. An entry that says
  /// what its key did says it after the key, else in the entry's place where that takes no
  /// more cells and so moves no other entry, else not at all.
  private func drawings(of entries: [KeyLegendEntry]) -> [[TextSpan]] {
    let plain = spans(of: entries)
    guard let index = entries.firstIndex(where: { $0.confirmation != nil }),
      let said = entries[index].confirmation?.label
    else {
      return [plain]
    }
    var confirmed = entries
    confirmed[index].label = said
    var drawings = [spans(of: confirmed)]
    let key = entries[index].keyText(in: charset, wording: wording)
    let blank =
      cellWidth(of: keycaps ? Keycap.padded(key) : key) + 1
      + cellWidth(of: entries[index].label) - cellWidth(of: said)
    if blank >= 0 {
      confirmed[index].keys = []
      confirmed[index].label = said + String(repeating: " ", count: blank)
      drawings.append(spans(of: confirmed))
    }
    return drawings + [plain]
  }

  private func spans(of entries: [KeyLegendEntry]) -> [TextSpan] {
    let key = roles[.secondary].merging(Style(attributes: .bold))
    let description = roles[.secondary]
    let rule = roles[.border]
    let separator = charset == .ascii ? " | " : " · "
    var spans: [TextSpan] = []
    for (index, entry) in entries.enumerated() {
      let text = entry.keyText(in: charset, wording: wording)
      if entry.keys.isEmpty {
        if index > 0 {
          spans.append(keycaps ? TextSpan("  ") : TextSpan(separator, style: rule))
        }
        spans.append(TextSpan(entry.label, style: description))
      } else if keycaps {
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
