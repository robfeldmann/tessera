import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer

/// A row of tiles, each a label, a large value and a line under it (`stats`).
@_spi(Kinds) public struct Stats: KindView {
  package static var role: String { "stats" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.items)
    ]
  }

  /// The tiles, in order.
  public var items: [StatsItem]

  public var body: some View {
    EnvironmentReader { environment in
      let roles = environment.styleRoles
      TileFlowLayout(gap: 5, rowGap: 1, minimumTile: 14) {
        ForEach(items.indices, id: \.self) { index in
          if index > 0 {
            Divider()
              .environment(\._stackAxis, .horizontal)
              .style(roles[.border])
          }
          tile(
            items[index], in: roles, looks: environment.kindLooks,
            charset: environment.charset)
        }
      }
    }
  }

  /// The tiles `items` in order.
  public init(_ items: [StatsItem]) {
    self.items = items
  }

  /// One tile: its label, its value in bold, and its sub line, each on one row, with a
  /// blank third row when there is no sub line.
  private func tile(
    _ item: StatsItem, in roles: StyleRoles, looks: KindLooks, charset: Charset
  ) -> some View {
    var value = roles[item.tone?.role ?? .primary]
    value.attributes.insert(.bold)
    return VStack(alignment: .leading) {
      row(item.label, in: roles[.secondary])
      row(valueSpans(item, in: roles, looks: looks, charset: charset), in: value)
      row(item.sub ?? "", in: roles[.secondary])
    }
    .frame(minHeight: 3)
  }

  /// The value's spans, with the tone's mark and a gap before them when the look is
  /// `toneMark`, the colours resolve to none (a toned value then keeps only its bold), and
  /// the tone has a mark.
  private func valueSpans(
    _ item: StatsItem, in roles: StyleRoles, looks: KindLooks, charset: Charset
  ) -> Spans {
    guard looks.statsTonedValue == .toneMark, roles.inputs.tier == .monochrome,
      let tone = item.tone
    else {
      return item.value
    }
    let mark = tone.mark(in: charset)
    guard !mark.isNone else {
      return item.value
    }
    return Spans([TextSpan(mark.beforeLabel)] + item.value.runs)
  }

  private func row(_ spans: Spans, in style: Style) -> some View {
    TesseraCore.Text(spans.runs).lineLimit(1).truncationMode(.tail).style(style)
  }
}
