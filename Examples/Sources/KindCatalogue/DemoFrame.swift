@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

/// The page a kind's demo stands on: what the program is and what it is for in the first
/// row, the demo under it, and the keys that work now in the last row.
///
/// `q` quits, from anywhere but a field that is being typed in. On a page too narrow for
/// both, the first row keeps the title and leaves out what it is for.
struct DemoFrame<Content: View>: View {
  let title: String
  let goal: String
  let quit: () -> Void
  let content: Content

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ViewThatFits(in: .horizontal) {
        head([
          TextSpan(title, tokens: [.title]), TextSpan("  \(goal)", tokens: [.muted]),
        ])
        head([TextSpan(title, tokens: [.title])])
      }
      .layoutPriority(1)
      VStack(alignment: .leading, spacing: 0) {
        content
      }
      // All the rows between the first and the last, whether it needs fewer or more.
      .frame(minHeight: .fraction(1), maxHeight: .fraction(1))
      // Declared here, the key comes after those of the demo, so it is the row's last. Its
      // priority keeps it there when a narrow row drops keys.
      KeyLegend()
        .keyBinding("q", label: "quit", priority: 3, action: quit)
        .layoutPriority(1)
    }
    .frame(minWidth: .fraction(1), minHeight: .fraction(1))
  }

  init(
    _ title: String, goal: String, quit: @escaping () -> Void,
    @ViewBuilder content: () -> Content
  ) {
    self.title = title
    self.goal = goal
    self.quit = quit
    self.content = content()
  }

  private func head(_ spans: [TextSpan]) -> some View {
    TesseraWidgets.Text(spans)
      .lineLimit(1)
      .padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
  }
}

/// A card that takes the rows the rest of a ``DemoFrame`` leaves, and whose content
/// scrolls in them.
///
/// Both are held to that height: held alone, the card would cut content that is still as
/// tall as its rows, and so has nothing to scroll.
struct FillingCard<Content: View>: View {
  let title: String
  let content: Content

  var body: some View {
    Card(title) {
      content.frame(minHeight: .fraction(1), maxHeight: .fraction(1))
    }
    .inset()
    .frame(minHeight: .fraction(1), maxHeight: .fraction(1))
  }

  init(_ title: String, @ViewBuilder content: () -> Content) {
    self.title = title
    self.content = content()
  }
}
