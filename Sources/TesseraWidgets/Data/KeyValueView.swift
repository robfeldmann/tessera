import TesseraCore
import TesseraLayout

/// A list of key and value pairs: a two-column grid, or one wrapping line (`kv`).
@_spi(Kinds) public struct KeyValueView: KindView {
  package static var role: String { "kv" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.items),
      KindProp("layout", \.layout),
    ]
  }

  /// The pairs, in order.
  public var items: [KeyValueItem]
  /// How the pairs are laid out.
  public var layout: KVLayout?

  public var body: some View {
    EnvironmentReader { environment in
      let roles = environment.styleRoles
      switch layout ?? .grid {
      case .grid:
        KeyValueGridLayout(gap: 2, minimumValue: 8) {
          ForEach(items.indices, id: \.self) { index in
            TextRows(
              Self.keyRuns(items[index], in: roles)
                .drawnAsText(in: environment.charset, wording: environment.wording))
          }
          ForEach(items.indices, id: \.self) { index in
            Self.leaf(Self.valueRuns(items[index], in: environment)).style(
              roles[.primary])
          }
          _CutMark()
        }
      case .inline:
        let separator = GlyphMark.separator.glyph(in: environment.charset).text
        TileFlowLayout(gap: 3, rowGap: 0, minimumTile: 0, fitsHeight: true) {
          ForEach(items.indices, id: \.self) { index in
            if index > 0 {
              TextRows(separator).style(roles[.border])
            }
            Self.leaf(
              Self.pairRuns(items[index], in: environment), inheritsPrimary: false)
          }
        }
      }
    }
  }

  /// The pairs `items` in order, in `layout`.
  public init(_ items: [KeyValueItem], layout: KVLayout? = nil) {
    self.items = items
    self.layout = layout
  }
}

extension KeyValueView {
  /// `spans` as a text draws them, wrapping at spaces and never inside a keycap.
  private static func leaf(_ spans: [TextSpan], inheritsPrimary: Bool = true) -> InnerText
  {
    var text = Text(spans)
    text.inheritsPrimary = inheritsPrimary
    text.isDrawn = true
    return InnerText(text)
  }

  /// The runs of a key: in `secondary` unless a run names a hue, the roles of the neutral
  /// tokens (`muted`, `dim`, `strong`, `title`, `number`) given up and their attributes kept.
  private static func keyRuns(_ item: KeyValueItem, in roles: StyleRoles) -> [TextSpan] {
    item.key.runs.map { run in
      var run = run
      switch run.look {
      case .role(.disabled), .role(.primary), .role(.secondary), .role(.syntaxConstant):
        run.look = nil
      default:
        break
      }
      if run.look == nil {
        run.style = roles[.secondary].merging(run.style)
      }
      return run
    }
  }

  /// The runs of a value as a text draws them: the icon in the tone's role, or in `accent`
  /// with none, and a blank after it unless the value is empty, then the value, which takes
  /// the tone's role instead when the icon draws nothing, except a run that names a colour
  /// of its own. The icon and its blank keep the form `icon`, so a value that wraps keeps
  /// them with its first word when the two fit a row.
  private static func valueRuns(
    _ item: KeyValueItem, in environment: EnvironmentValues
  ) -> [TextSpan] {
    let roles = environment.styleRoles
    let glyph = item.icon?.glyph(in: environment.charset) ?? .none
    var runs = item.value.runs.drawnAsText(
      in: environment.charset, wording: environment.wording)
    if glyph.isNone {
      if let tone = item.tone {
        for index in runs.indices where runs[index].look == nil {
          runs[index].style = roles[tone.role].merging(runs[index].style)
        }
      }
      return runs
    }
    let style = roles[item.tone?.role ?? .accent]
    var icon = TextSpan(glyph.endsInGap ? String(glyph.text.dropLast()) : glyph.text)
    icon.style = style
    icon.form = .icon
    var gap = TextSpan(" ", style: style)
    gap.form = .icon
    return runs.allSatisfy(\.content.isEmpty) ? [icon] + runs : [icon, gap] + runs
  }

  /// One pair as the runs of a single paragraph: the key, a space, the value. The space is
  /// the gap after a key that ends in an icon.
  private static func pairRuns(
    _ item: KeyValueItem, in environment: EnvironmentValues
  ) -> [TextSpan] {
    let roles = environment.styleRoles
    var runs = keyRuns(item, in: roles).drawnAsText(
      in: environment.charset, wording: environment.wording)
    runs.append(TextSpan(" "))
    for var run in valueRuns(item, in: environment) {
      if run.look == nil {
        run.style = roles[.primary].merging(run.style)
      }
      runs.append(run)
    }
    return runs
  }
}
