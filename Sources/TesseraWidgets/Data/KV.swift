import TesseraCore
import TesseraLayout

/// A list of key and value pairs: a two-column grid, or one wrapping line (`kv`).
@_spi(Kinds) public struct KV: KindView {
  package static var role: String { "kv" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.items),
      KindProp("layout", \.layout),
    ]
  }

  /// The pairs, in order.
  public var items: [KVItem]
  /// How the pairs are laid out.
  public var layout: KVLayout?

  public var body: some View {
    EnvironmentReader { environment in
      let roles = environment.styleRoles
      switch layout ?? .grid {
      case .grid:
        KeyValueGridLayout(gap: 2, minimumValue: 8) {
          ForEach(items.indices, id: \.self) { index in
            TesseraCore.Text(
              Self.keyRuns(items[index], in: roles)
                .drawnAsText(in: environment.charset))
          }
          ForEach(items.indices, id: \.self) { index in
            Self.leaf(items[index].value.runs).style(roles[.primary])
          }
        }
      case .inline:
        let separator = GlyphMark.separator.glyph(in: environment.charset).text
        TileFlowLayout(gap: 3, rowGap: 0, minimumTile: 0) {
          ForEach(items.indices, id: \.self) { index in
            if index > 0 {
              TesseraCore.Text(separator).style(roles[.border])
            }
            Self.leaf(Self.pairRuns(items[index], in: roles), inheritsPrimary: false)
          }
        }
      }
    }
  }

  /// The pairs `items` in order, in `layout`.
  public init(_ items: [KVItem], layout: KVLayout? = nil) {
    self.items = items
    self.layout = layout
  }
}

extension KV {
  /// `spans` as a text draws them, wrapping at spaces and never inside a keycap.
  private static func leaf(_ spans: [TextSpan], inheritsPrimary: Bool = true) -> TextLeaf
  {
    TextLeaf(
      spans: spans, wrap: nil, truncation: nil, lineLimit: nil, measure: nil,
      inheritsPrimary: inheritsPrimary)
  }

  /// The runs of a key: in `secondary` unless a run names a hue, the roles of the neutral
  /// tokens (`muted`, `dim`, `strong`, `title`, `num`) given up and their attributes kept.
  private static func keyRuns(_ item: KVItem, in roles: StyleRoles) -> [TextSpan] {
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

  /// One pair as the runs of a single paragraph: the key, a space, the value. The space is
  /// the gap after a key that ends in an icon.
  private static func pairRuns(_ item: KVItem, in roles: StyleRoles) -> [TextSpan] {
    var runs = keyRuns(item, in: roles)
    runs.append(TextSpan(" "))
    for var run in item.value.runs {
      if run.look == nil {
        run.style = roles[.primary].merging(run.style)
      }
      runs.append(run)
    }
    return runs
  }
}
