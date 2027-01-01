import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer

/// Headline figures side by side, each with its name above and a remark below.
///
/// ```swift
/// Stats([
///   StatsItem("Visitors", value: "412", sub: "since noon"),
///   StatsItem("Missing keepers", value: "1", tone: .warning),
/// ])
/// ```
///
/// Tiles that do not fit one row wrap whole onto more, in columns that every row shares.
public struct Stats: KindView {
  package static var role: String { "stats" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.items)
    ]
  }

  /// The tiles, in order.
  package var items: [StatsItem]

  public var body: some View {
    EnvironmentReader { environment in
      let roles = environment.styleRoles
      TileFlowLayout(gap: 5, rowGap: 1, minimumTile: 14, sharesColumns: true) {
        ForEach(items.indices, id: \.self) { index in
          if index > 0 {
            Divider()
              .environment(\._stackAxis, .horizontal)
              .style(roles[.border])
          }
          tile(items[index], in: environment)
        }
      }
    }
  }

  /// The tiles `items`, in order.
  public init(_ items: [StatsItem]) {
    self.items = items
  }

  /// One tile: its label, its value in bold, and its sub line, each on one row, with a
  /// blank third row when there is no sub line.
  private func tile(
    _ item: StatsItem, in environment: EnvironmentValues
  ) -> some View {
    let roles = environment.styleRoles
    var value = roles[item.tone?.role ?? .primary]
    value.attributes.insert(.bold)
    return VStack(alignment: .leading) {
      row(item.label, style: roles[.secondary], in: environment)
      row(
        valueSpans(item, in: roles, charset: environment.charset), style: value,
        in: environment)
      row(item.sub ?? "", style: roles[.secondary], in: environment)
    }
    .frame(minHeight: 3)
  }

  /// The value's spans, with the tone's mark and a gap before them when the colours resolve
  /// to none and the tone has a mark, so that a toned value says its tone without its hue.
  private func valueSpans(
    _ item: StatsItem, in roles: StyleRoles, charset: Charset
  ) -> Spans {
    guard roles.inputs.tier == .monochrome, let tone = item.tone else {
      return item.value
    }
    let mark = tone.mark(in: charset)
    guard !mark.isNone else {
      return item.value
    }
    return Spans([TextSpan(mark.beforeLabel)] + item.value.runs)
  }

  private func row(
    _ spans: Spans, style: Style, in environment: EnvironmentValues
  ) -> some View {
    TextRows(
      spans.runs.drawnAsText(in: environment.charset, wording: environment.wording)
    )
    .lineLimit(1)
    .truncationMode(.tail)
    .style(style)
  }
}
