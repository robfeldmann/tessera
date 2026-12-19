import TesseraTerminalInput
import Testing

@testable import TesseraCore

private func declared(
  _ code: KeyCode, _ label: String, stage: DispatchStage, isListed: Bool = true,
  requiresFocus: Bool = false
) -> DeclaredKey {
  DeclaredKey(
    node: .root,
    declaration: KeyDeclaration(
      KeyPattern(code), label: label, event: DescribedEvent(name: label),
      isListed: isListed),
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
  func `an unlisted key of a view that captures input is left out`() {
    let keys = DeclaredKey.legendKeys(from: [
      declared(.down, "move", stage: .inputCapture),
      declared(.home, "first", stage: .inputCapture, isListed: false),
    ])

    #expect(keys.map(\.declaration.label) == ["move"])
  }
}
