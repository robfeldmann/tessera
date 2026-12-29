import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTestSupport
import Testing

private final class Reference: Sendable {}

private enum ClosureKey: EnvironmentKey {
  static let defaultValue: @Sendable () -> Void = {}
}

private enum ReferenceKey: EnvironmentKey {
  static let defaultValue: Reference? = nil
}

/// An app's own layout that places its children one row apart, `step` columns apart.
private struct Stagger: Equatable, Layout {
  var step: Int

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    TerminalSize(columns: step * subviews.count + 1, rows: subviews.count)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    for (index, subview) in subviews.enumerated() {
      subview.place(
        at: TerminalPosition(
          column: bounds.origin.column + step * index,
          row: bounds.origin.row + index
        ),
        proposal: .unspecified
      )
    }
  }
}

private final class IdleModel {
  var flexAlignment = FlexAlignment.start
  var flexAxis = Axis.horizontal
  var flexConstraint = FlexConstraint.fill(1)
  var flexSpacing = 0
  var flexWrap = FlexWrap.noWrap
  var frameWidth = 3
  var hStackAlignment = VerticalAlignment.top
  var hStackSpacing = 0
  var padding = 1
  var priority = 1
  var selection = ""
  var staggerStep = 1
  var vStackAlignment = HorizontalAlignment.leading
  var vStackSpacing = 0
  var wrappedFlexWrap: FlexWrap = .wrap
  var zStackAlignment = Alignment.topLeading
}

/// A screen built by a view builder from every container and modifier of the layout module,
/// none of which is equatable as a whole.
private struct IdleScreen: View {
  let model: IdleModel

  @ViewBuilder var body: some View {
    VStack(alignment: model.vStackAlignment, spacing: model.vStackSpacing) {
      HStack(alignment: model.hStackAlignment, spacing: model.hStackSpacing) {
        TextRows("a")
        Spacer()
        TextRows("b").layoutPriority(model.priority)
      }
      Divider()
      ZStack(alignment: model.zStackAlignment) {
        TextRows("layer")
      }
      Flex(
        model.flexAxis,
        spacing: model.flexSpacing,
        alignment: model.flexAlignment,
        wrap: model.flexWrap
      ) {
        TextRows("c").flex(model.flexConstraint)
        TextRows("d")
      }
      Flex(.horizontal, wrap: model.wrappedFlexWrap) {
        TextRows("wrapped")
        TextRows("line")
      }
      TextRows("e").frame(width: model.frameWidth).padding(model.padding)
      Stagger(step: model.staggerStep) {
        TextRows("f")
        TextRows("g")
      }
    }
    TextRows("footer")
  }
}

/// A change to one value a layout reads, and nothing else.
private enum LayoutChange: CaseIterable, CustomTestStringConvertible {
  case customLayout
  case flexAlignment
  case flexAxis
  case flexConstraint
  case flexSpacing
  case frame
  case hStackAlignment
  case hStackSpacing
  case layoutPriority
  case padding
  case vStackAlignment
  case vStackSpacing
  case wrapLineSpacing
  case wrapOff
  case wrapOn
  case zStackAlignment

  var testDescription: String {
    "\(self)"
  }

  func apply(to model: IdleModel) {
    switch self {
    case .customLayout: model.staggerStep = 2
    case .flexAlignment: model.flexAlignment = .end
    case .flexAxis: model.flexAxis = .vertical
    case .flexConstraint: model.flexConstraint = .fill(2)
    case .flexSpacing: model.flexSpacing = 1
    case .frame: model.frameWidth = 4
    case .hStackAlignment: model.hStackAlignment = .bottom
    case .hStackSpacing: model.hStackSpacing = 1
    case .layoutPriority: model.priority = 2
    case .padding: model.padding = 2
    case .vStackAlignment: model.vStackAlignment = .trailing
    case .vStackSpacing: model.vStackSpacing = 1
    case .wrapLineSpacing: model.wrappedFlexWrap = .wrap(lineSpacing: 1)
    case .wrapOff: model.wrappedFlexWrap = .noWrap
    case .wrapOn: model.flexWrap = .wrap
    case .zStackAlignment: model.zStackAlignment = .center
    }
  }
}

@Test
func `a view builder root is clean after an update that changes nothing`() {
  let model = IdleModel()
  let size = TerminalSize(columns: 12, rows: 20)
  let graph = ViewGraph(root: { IdleScreen(model: model) }, size: size)
  graph.layoutIfNeeded()

  graph.update()

  #expect(graph.statistics.invalidationReasons.values == [.updateRequested])
  #expect(!graph.needsLayout)
}

@Test(arguments: LayoutChange.allCases)
private func `a view whose layout value changes is laid out again`(change: LayoutChange) {
  let model = IdleModel()
  let size = TerminalSize(columns: 12, rows: 20)
  let graph = ViewGraph(root: { IdleScreen(model: model) }, size: size)
  graph.layoutIfNeeded()

  change.apply(to: model)
  graph.update()

  #expect(graph.statistics.invalidationReasons.values.contains(.layoutViewChanged))
  #expect(graph.needsLayout)
}

@Test
func `values that are not equatable in the base environment keep an idle update clean`() {
  var environment = EnvironmentValues()
  environment[ClosureKey.self] = {}
  environment[ReferenceKey.self] = Reference()
  let size = TerminalSize(columns: 12, rows: 20)
  let graph = ViewGraph(
    root: { IdleScreen(model: IdleModel()) }, size: size, environment: environment)
  graph.layoutIfNeeded()

  graph.update()

  #expect(graph.statistics.invalidationReasons.values == [.updateRequested])
  #expect(!graph.needsLayout)
}

/// A described view whose `select` event sets the model's selection.
private struct SelectableOption: DescribedView {
  let model: IdleModel
  let name: String

  var viewDescription: ViewDescription {
    ViewDescription(role: "option", label: name)
  }

  var body: some View {
    TextRows(name)
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard event.name == "select" else {
      return .ignored
    }
    model.selection = name
    return .handled
  }
}

@Test
func `an update after a delivered event that changed nothing leaves the graph clean`()
  throws
{
  let model = IdleModel()
  model.selection = "a"
  let graph = ViewGraph(
    root: { SelectableOption(model: model, name: "a") },
    size: TerminalSize(columns: 12, rows: 4))
  graph.layoutIfNeeded()
  let option = try #require(graph.describedNodes().first)

  try graph.deliver(DescribedEvent(name: "select"), to: option.identity)
  graph.update()

  #expect(model.selection == "a")
  #expect(graph.statistics.invalidationReasons.values == [.updateRequested])
  #expect(!graph.needsLayout)
}
