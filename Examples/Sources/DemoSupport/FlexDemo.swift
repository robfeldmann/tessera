import Tessera
import TesseraHarness

/// `Flex`: explicit integer constraints on one axis, in three pages (`n` switches them).
///
/// Page one shows the constraint vocabulary (`length`, `fill`, `max`, `percentage`, `ratio`,
/// and `min`) as bars whose width is the allocation the constraint resolved to. Most bars are
/// runs of one letter far wider than their allocation, so what shows is exactly the cells
/// `Flex` gave them: `A` runs for the first child, `B` for the second. Two rows use short
/// letters instead, because an allocation can only be seen through where the next child
/// starts: the fill weights (`w` cycles 1:1, 1:2, 1:3, and 2:1 and moves where `B` starts),
/// and a `min` row whose first child grows into the space left. The last sample is a
/// vertical `Flex` in a seven-row frame.
///
/// Page two shows what the constraint rows do not: three equal fills against the same three
/// with a `layoutPriority` tier on the last (the higher tier takes the whole remainder), a
/// child with no `.flex` value beside a `fill(1)`, and where a child smaller than the cross
/// axis sits, which `a` cycles through `.start`, `.center`, and `.end` for both axes.
///
/// Page three wraps: five capped bars that continue on as many lines as the width needs,
/// and five mixed constraints whose lines are each solved on their own. `s` cycles the
/// spacing of every row between 0, 1, and 2. `q` quits.
final class FlexDemo: Demo {
  static let name = "flex"
  static let minimum = TerminalSize(columns: 40, rows: 22)
  static let viewports: [Viewport] = [.desktop, .mobile]
  static let fixtures: [DemoFixture<FlexDemo>] = []

  private static let weights: [(first: Int, second: Int)] = [
    (1, 1), (1, 2), (1, 3), (2, 1),
  ]

  private static let alignments: [FlexAlignment] = [.start, .center, .end]

  private static let titles = [
    "Flex: constraints", "Flex: priority, defaults, alignment", "Flex: wrapping",
  ]

  /// The keys only one page uses, ahead of the keys every page shares.
  private static let pageKeys = ["w weights   ", "a align   ", ""]

  private var weightIndex = 0
  private var alignmentIndex = 0
  private var spacing = 1
  private var page = 0
  private var quitRequested = false

  var isFinished: Bool {
    quitRequested
  }

  private var weight: (first: Int, second: Int) {
    Self.weights[weightIndex]
  }

  private var alignment: FlexAlignment {
    Self.alignments[alignmentIndex]
  }

  var body: some View {
    VStack(spacing: 0) {
      Text(Self.titles[page])
      Divider()
      switch page {
      case 0: constraints
      case 1: variants
      default: wrapping
      }
      Divider()
      if page == 1 {
        Text("spacing \(spacing)   alignment .\(alignment)")
      } else {
        Text("spacing \(spacing)")
      }
      Text(Self.pageKeys[page] + "s spacing   n page   q quit")
    }
  }

  /// Page one: the constraint vocabulary, each constraint on its own row.
  @ViewBuilder private var constraints: some View {
    row("length(4) fill(1) max(4)") {
      bar("A").flex(.length(4))
      bar("B").flex(.fill(1))
      bar("C").flex(.max(4))
    }
    row("percentage(25) percentage(75)") {
      bar("A").flex(.percentage(25))
      bar("B").flex(.percentage(75))
    }
    row("ratio(1, 3) fill(1)") {
      bar("A").flex(.ratio(1, 3))
      bar("B").flex(.fill(1))
    }
    row("fill(\(weight.first)) fill(\(weight.second))") {
      Text("A").flex(.fill(weight.first))
      Text("B").flex(.fill(weight.second))
    }
    row("min(10) length(1)") {
      Text("A").flex(.min(10))
      Text("B").flex(.length(1))
    }
    HStack(alignment: .top, spacing: 2) {
      Flex(.vertical, spacing: spacing) {
        column("A").flex(.length(1))
        column("B").flex(.fill(1))
        column("C").flex(.length(1))
      }
      .frame(width: 1, height: 7)
      Text("vertical: length(1) fill(1) length(1)")
    }
  }

  /// Page two: what priority and a missing constraint do, and where a child smaller than
  /// the cross axis sits under the current alignment. Each row has short children,
  /// because the allocation shows only in where the next child starts.
  @ViewBuilder private var variants: some View {
    row("fill(1) fill(1) fill(1)") {
      Text("D").flex(.fill(1))
      Text("E").flex(.fill(1))
      Text("F").flex(.fill(1))
    }
    row("the same, the third layoutPriority(1)") {
      Text("G").flex(.fill(1))
      Text("H").flex(.fill(1))
      Text("I").flex(.fill(1)).layoutPriority(1)
    }
    row("no flex value, fill(1)") {
      Text("J")
      Text("K").flex(.fill(1))
    }
    VStack(alignment: .leading, spacing: 0) {
      Text("cross axis: 3-row child, 1-row child")
      Flex(.horizontal, spacing: spacing, alignment: alignment) {
        Text("┃\n┃\n┃").flex(.length(1))
        Text("•").flex(.length(1))
      }
    }
    VStack(alignment: .leading, spacing: 0) {
      Text("cross axis: 8-column child, 1-column")
      Flex(.vertical, spacing: spacing, alignment: alignment) {
        Text("########").flex(.length(1))
        Text("◦").flex(.length(1))
      }
    }
  }

  /// Page three: wrapped rows. Every text is as wide as the cells its constraint gives
  /// it, so each child fits its allocation: the capped bars show their lines, and the
  /// mixed row shows that each line shares its own spare cells, through where each child
  /// starts.
  @ViewBuilder private var wrapping: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("wrap, max: 30 20 25 10 40")
      Flex(.horizontal, spacing: spacing, wrap: .wrap) {
        bar("A", count: 30).flex(.max(30))
        bar("B", count: 20).flex(.max(20))
        bar("C", count: 25).flex(.max(25))
        bar("D", count: 10).flex(.max(10))
        bar("E", count: 40).flex(.max(40))
      }
    }
    VStack(alignment: .leading, spacing: 0) {
      Text("fill(1) length(12) fill(2) max(6) min(8)")
      Flex(.horizontal, spacing: spacing, wrap: .wrap) {
        bar("F", count: 10).flex(.fill(1))
        bar("G", count: 12).flex(.length(12))
        bar("H", count: 10).flex(.fill(2))
        bar("I", count: 6).flex(.max(6))
        bar("J", count: 3).flex(.min(8))
      }
    }
  }

  init() {}

  func apply(_ event: InputEvent) {
    guard case .key(let key) = event, key.kind != .release else {
      return
    }
    if isQuitKey(key) {
      quitRequested = true
      return
    }
    guard key.modifiers.isEmpty else {
      return
    }
    switch key.code {
    case .character("a"): alignmentIndex = (alignmentIndex + 1) % Self.alignments.count
    case .character("w"): weightIndex = (weightIndex + 1) % Self.weights.count
    case .character("s"): spacing = (spacing + 1) % 3
    case .character("n"): page = (page + 1) % Self.titles.count
    default: break
    }
  }

  /// A caption over one horizontal `Flex`.
  private func row<Content: View>(
    _ caption: String, @ViewBuilder content: () -> Content
  ) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(caption)
      Flex(.horizontal, spacing: spacing, content: content)
    }
  }

  /// A one-row run of `count` copies of `letter`, clipped without a mark; by default wider
  /// than any allocation the demo's rows can give it.
  private func bar(_ letter: String, count: Int = 80) -> some View {
    Text(String(repeating: letter, count: count))
      .lineLimit(1)
      .truncationMode(.clip)
  }

  /// A column of `letter` taller than the vertical sample's frame, clipped without a mark.
  private func column(_ letter: String) -> some View {
    Text(Array(repeating: letter, count: 12).joined(separator: "\n"))
      .truncationMode(.clip)
  }
}
