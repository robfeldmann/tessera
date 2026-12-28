import TesseraTerminalInput
import Testing

@testable import TesseraCore

private func declared(
  _ code: KeyCode, _ label: String, stage: DispatchStage, isListed: Bool = true,
  requiresFocus: Bool = false
) -> DeclaredKey {
  declared(
    KeyPattern(code), label, stage: stage, isListed: isListed,
    requiresFocus: requiresFocus)
}

private func declared(
  _ key: KeyPattern, _ label: String, stage: DispatchStage, isListed: Bool = true,
  requiresFocus: Bool = false
) -> DeclaredKey {
  DeclaredKey(
    node: .root,
    declaration: KeyDeclaration(
      key, label: label, event: DescribedEvent(name: label), isListed: isListed),
    stage: stage, requiresFocus: requiresFocus)
}

@Suite
struct LegendKeysTests {
  @Test
  func `an unlisted key is left out and still hides the same key declared further out`() {
    let keys = DeclaredKey.legendKeys(from: [
      declared(.home, "first", stage: .focused, isListed: false, requiresFocus: true),
      declared(.down, "move", stage: .focused, requiresFocus: true),
      declared(.home, "top", stage: .declared),
    ])

    #expect(keys.map(\.declaration.label) == ["move"])
  }

  @Test
  func `ctrl-underscore is left out beside another key with its label`() {
    let underscore = KeyPattern(.character("_"), modifiers: .control)
    let redo = KeyPattern(.character("y"), modifiers: .control)
    let keys = DeclaredKey.legendKeys(from: [
      declared(
        KeyPattern(.character("z"), modifiers: [.control, .shift]), "undo",
        stage: .declared),
      declared(underscore, "undo", stage: .declared),
      declared(redo, "redo", stage: .declared),
    ])
    let alone = DeclaredKey.legendKeys(from: [
      declared(underscore, "comment", stage: .declared),
      declared(redo, "redo", stage: .declared),
    ])

    #expect(keys.map(\.declaration.label) == ["undo", "redo"])
    #expect(keys.first?.declaration.key.code == .character("z"))
    #expect(alone.map(\.declaration.label) == ["comment", "redo"])
  }

  @Test
  func `ctrl-underscore stays beside another view's key with its label`() {
    let underscore = KeyPattern(.character("_"), modifiers: .control)
    let keys = DeclaredKey.legendKeys(from: [
      declared(.home, "clear", stage: .declared),
      DeclaredKey(
        node: NodeIdentity.root.appending("right"),
        declaration: KeyDeclaration(
          underscore, label: "clear", event: DescribedEvent(name: "clear")),
        stage: .declared, requiresFocus: false),
    ])

    #expect(keys.map(\.declaration.label) == ["clear", "clear"])
  }

  @Test
  func `the keys of a scroll view come before the program's, and hide none of them`() {
    let keys = DeclaredKey.legendKeys(from: [
      declared(.enter, "open", stage: .focused, requiresFocus: true),
      declared(.tab, "divider", stage: .focusMove),
      declared(.pageDown, "page", stage: .program),
      declared(KeyPattern(.character("q")), "quit", stage: .program),
      declared(.pageDown, "scroll", stage: .program),
      declared(.end, "scroll", stage: .program),
      declared(.escape, "close", stage: .layer),
    ])

    #expect(
      keys.map(\.declaration.label) == [
        "open", "divider", "scroll", "page", "quit", "close",
      ])
    #expect(keys[2].declaration.key.code == .end)
  }

  @Test
  func `an unlisted key of a view that captures input is left out`() {
    let keys = DeclaredKey.legendKeys(from: [
      declared(.down, "move", stage: .inputCapture),
      declared(.home, "first", stage: .inputCapture, isListed: false),
    ])

    #expect(keys.map(\.declaration.label) == ["move"])
  }
}
