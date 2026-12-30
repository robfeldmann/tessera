import Observation
import TesseraCore
import TesseraLayout
import Testing

@_spi(Kinds) @testable import TesseraWidgets

private let trail = ["home", "infra", "clusters", "k8s", "prod"].map {
  BreadcrumbItem($0, id: .string($0))
}

@Observable
private final class Model {
  var style = BreadcrumbStyle.chevron
  var selected: [BreadcrumbID] = []
}

@MainActor
private func screen(_ model: Model, columns: Int) -> StyledScreen {
  StyledScreen(columns: columns, rows: 8) {
    Breadcrumb(trail).max(3).onSelect { model.selected.append($0) }
      .breadcrumbStyle(model.style)
  }
}

@MainActor
@Suite
struct `Breadcrumb styles` {
  @Test
  func `a style reaches every trail under it, and the nearest one wins`() {
    let view = VStack {
      Breadcrumb(trail)
      Card("Runs") { Breadcrumb(trail) }
      Breadcrumb(trail).breadcrumbStyle(.chevron)
      Breadcrumb(trail).breadcrumbStyle(.automatic)
    }
    .breadcrumbStyle(.path)

    #expect(
      sentLooks(of: "breadcrumb", in: view) == [
        .name("path"), .name("path"), .name("chevron"), nil,
      ])
  }

  @Test(
    arguments: [
      (BreadcrumbStyle.automatic, nil, "›"), (.chevron, "chevron", "›"),
      (.path, "path", "/"),
    ] as [(BreadcrumbStyle, String?, String)])
  func `a trail draws the look it is sent as`(
    style: BreadcrumbStyle, sent: String?, separator: String
  ) {
    let view = Breadcrumb([trail[0], trail[1]]).breadcrumbStyle(style)

    #expect(sentLooks(of: "breadcrumb", in: view) == [sent.map { .name($0) }])
    #expect(drawnText(view, columns: 40, rows: 1) == "home \(separator) infra")
  }

  @Test(arguments: [60, 24])
  func `a chevron trail opens its fold to a click and walks it with keys`(columns: Int)
    throws
  {
    let model = Model()
    let trail = screen(model, columns: columns)

    try trail.click("home")
    try trail.click("…")
    try trail.click("clusters")
    try trail.click("…")
    trail.press(.down)
    trail.press(.enter)

    #expect(model.selected == ["home", "clusters", "clusters"])
  }

  @Test(arguments: [60, 24])
  func `a path's fold takes no click, and the keys step over it`(columns: Int) throws {
    let model = Model()
    model.style = .path
    let trail = screen(model, columns: columns)

    try trail.click("home")
    try trail.click("…")
    trail.press(.right)
    trail.press(.enter)

    #expect(model.selected == ["home", "k8s"])
  }

  @Test
  func `an open fold keeps its cursor through a path and back`() throws {
    let model = Model()
    let trail = screen(model, columns: 60)
    try trail.click("…")
    trail.press(.down)
    let before = trail.text
    let focused = trail.graph.focusedIdentity

    model.style = .path
    #expect(trail.text != before)
    model.style = .chevron

    #expect(trail.text == before)
    #expect(trail.graph.focusedIdentity == focused)
    trail.press(.enter)
    #expect(model.selected == ["clusters"])
  }
}
