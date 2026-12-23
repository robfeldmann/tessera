import Testing

@testable import TesseraCore

private struct Control: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "control")
  }

  var isFocusable: Bool {
    true
  }

  var body: some View {
    EmptyView()
  }
}

/// A router handed what a walk over a flat page would collect.
private struct Walked {
  /// A control on the page, and how a walk meets it.
  struct Item {
    let path: String
    var isSeen = true
    var preferring = false
  }

  let router = FocusRouter()

  /// The region or view a path such as `screen/a` names.
  static func identity(_ path: String) -> NodeIdentity {
    NodeIdentity(components: ["root"] + path.split(separator: "/").map(String.init))
  }

  static func node(_ path: String) -> RuntimeNode {
    RuntimeNode(
      identity: identity(path), slot: nil, parent: nil, view: Control(),
      environment: EnvironmentValues(), environmentOverrides: [])
  }

  /// Walks a page of `items`, and answers the focused view. There can be a shared layer that
  /// has the root `card`, opened by the first item, and above it a layer that has the root
  /// `layer`, which leaves the page inert.
  @discardableResult
  func walk(
    _ items: [Item], card: RuntimeNode? = nil, layer: RuntimeNode? = nil
  ) -> NodeIdentity? {
    var targets = FocusRouter.Targets()
    let nodes = items.map { Self.node($0.path) }
    if layer == nil {
      for (item, node) in zip(items, nodes) {
        if item.isSeen {
          router.collect(
            node, Control(), isFocusable: true, preferring: item.preferring,
            userScrolled: false, into: &targets)
        } else {
          router.collectUnseen(
            node, isScrolledAway: false, preferring: false, into: &targets)
        }
      }
    }
    if let card, let opener = nodes.first {
      targets.beginScope(card, holder: opener, isShared: true, after: opener)
      if layer == nil {
        router.collect(
          card, Control(), isFocusable: true, preferring: false, userScrolled: false,
          into: &targets)
      }
    }
    if let layer {
      targets.beginScope(
        layer, holder: Self.node("owner"), isShared: false, after: nil)
      router.collect(
        layer, Control(), isFocusable: true, preferring: false, userScrolled: false,
        into: &targets)
    }
    _ = router.adopt(targets, placingDefault: true)
    return router.identity
  }
}

struct FocusRegionTests {
  @Test
  func `a region shown again has focus on the view it had it on, even out of sight`() {
    let page = Walked()
    page.walk([.init(path: "one/a"), .init(path: "one/b")])
    _ = page.router.focus(Walked.identity("one/b"))
    page.router.remember(in: Walked.identity("one"))
    page.walk([.init(path: "two/c")])

    page.router.restore(in: Walked.identity("one"), cause: .programmatic)
    let focused = page.walk([
      .init(path: "two/c"), .init(path: "one/a"), .init(path: "one/b", isSeen: false),
    ])

    #expect(focused == Walked.identity("one/b"))
    #expect(page.router.stepChanges.last?.cause == .programmatic)
  }

  @Test
  func `a region whose view is gone gives focus to its own default`() {
    let page = Walked()
    page.walk([.init(path: "one/b")])
    page.router.remember(in: Walked.identity("one"))
    page.walk([.init(path: "two/c")])

    page.router.restore(in: Walked.identity("one"), cause: .programmatic)
    let focused = page.walk([
      .init(path: "two/c", preferring: true), .init(path: "one/a"),
      .init(path: "one/d", preferring: true),
    ])

    #expect(focused == Walked.identity("one/d"))
  }

  @Test
  func `a region under a layer remembers the opener and is restored once it closes`() {
    let page = Walked()
    let layer = Walked.node("layer")
    page.walk([.init(path: "one/a"), .init(path: "one/b")])
    _ = page.router.focus(Walked.identity("one/b"))
    page.walk([], layer: layer)

    page.router.remember(in: Walked.identity("one"))
    page.router.restore(in: Walked.identity("one"), cause: .programmatic)
    #expect(page.walk([], layer: layer) == layer.identity)

    let focused = page.walk([.init(path: "one/a"), .init(path: "one/b")])
    #expect(focused == Walked.identity("one/b"))
    #expect(page.router.stepChanges.last?.cause == .programmatic)
  }

  @Test
  func `a region whose shared layer has focus remembers the view focus goes back to`() {
    let page = Walked()
    let items: [Walked.Item] = [.init(path: "one/a"), .init(path: "one/b")]
    page.walk(items)
    _ = page.router.focus(Walked.identity("one/b"))
    let card = Walked.node("one/a/layer")
    #expect(page.walk(items, card: card) == card.identity)
    page.router.remember(in: Walked.identity("one"))

    page.walk([.init(path: "two/c")])
    page.router.restore(in: Walked.identity("one"), cause: .programmatic)
    #expect(page.walk(items) == Walked.identity("one/b"))
  }

  @Test(arguments: [FocusDirection.forward, .backward], [1, 2])
  func
    `a view out of sight that focus goes back to stands after a shared layer before it`(
      direction: FocusDirection, walks: Int
    )
  {
    let page = Walked()
    let items: [Walked.Item] = [
      .init(path: "a"), .init(path: "b", isSeen: false), .init(path: "c"),
    ]
    let card = Walked.node("a/layer")
    page.walk([.init(path: "a"), .init(path: "b"), .init(path: "c")], card: card)
    _ = page.router.focus(Walked.identity("b"))
    page.walk(items, card: card, layer: Walked.node("dialog"))

    // The first walk gives focus back to it, and in the next it keeps focus.
    for _ in 0..<walks {
      #expect(page.walk(items, card: card) == Walked.identity("b"))
    }
    page.router.advance(direction, cause: .programmatic)
    #expect(
      page.router.identity
        == (direction == .forward ? Walked.identity("c") : card.identity))
  }
}
