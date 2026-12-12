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
      let keys = environment.styleRoles[.secondary]
      let values = environment.styleRoles[.primary]
      switch layout ?? .grid {
      case .grid:
        KeyValueGridLayout(gap: 2, minimumValue: 8) {
          ForEach(items.indices, id: \.self) { index in
            TesseraCore.Text(items[index].key.runs).style(keys)
          }
          ForEach(items.indices, id: \.self) { index in
            TesseraCore.Text(items[index].value.runs).style(values)
          }
        }
      case .inline:
        let separator = environment.charset == .ascii ? "|" : "\u{B7}"
        KindStack(
          .horizontal, spacing: .xs, alignment: .start, justification: nil, wraps: true,
          content: ForEach(items.indices, id: \.self) { index in
            HStack(spacing: 1) {
              TesseraCore.Text(items[index].key.runs).style(keys)
              TesseraCore.Text(items[index].value.runs).style(values)
              if index < items.count - 1 {
                TesseraCore.Text(separator).style(environment.styleRoles[.border])
              }
            }
          }
        )
      }
    }
  }

  /// The pairs `items` in order, in `layout`.
  public init(_ items: [KVItem], layout: KVLayout? = nil) {
    self.items = items
    self.layout = layout
  }
}
