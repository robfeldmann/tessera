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

  /// Walks a page of `items`, with a layer that has the root `layer` above it when there is one,
  /// which leaves the page inert, and answers the focused view.
  @discardableResult
  func walk(_ items: [Item], layer: RuntimeNode? = nil) -> NodeIdentity? {
    var targets = FocusRouter.Targets()
    if layer == nil {
      for item in items {
        let node = Self.node(item.path)
        if item.isSeen {
          router.collect(
            node, Control(), isFocusable: true, preferring: item.preferring,
            userScrolled: false, into: &targets)
        } else {
          router.collectUnseen(node, into: &targets)
        }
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
}
