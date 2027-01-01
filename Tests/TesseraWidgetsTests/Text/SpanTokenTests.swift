import TesseraCore
import TesseraTerminalBuffer
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Suite
struct SpanTokenTests {
  private func span(_ tokens: SpanToken...) -> TextSpan {
    TextSpan("text", tokens: tokens)
  }

  @Test
  func `a hue token takes the role of its name`() {
    #expect(span(.success).look == .role(.success))
    #expect(span(.warning).look == .role(.warning))
    #expect(span(.error).look == .role(.error))
    #expect(span(.info).look == .role(.info))
    #expect(span(.pending).look == .role(.pending))
  }

  @Test
  func `muted dim and strong are secondary disabled and bold primary`() {
    #expect(span(.muted).look == .role(.secondary))
    #expect(span(.dim).look == .role(.disabled))
    #expect(span(.strong).look == .role(.primary))
    #expect(span(.strong).style.attributes == .bold)
  }

  @Test
  func `when two tokens set the colour the tone wins in either order`() {
    #expect(span(.inserted, .number).look == .role(.success))
    #expect(span(.number, .inserted).look == .role(.success))
    #expect(span(.deleted, .number).look == .role(.error))
    #expect(span(.deleted, .number).style.attributes == .strikethrough)
    #expect(span(.strong, .error).look == .role(.error))
    #expect(span(.strong, .error).style.attributes == .bold)
    #expect(span(.muted, .path).look == .role(.secondary))
    #expect(span(.muted, .path).form == .path)
  }

  @Test
  func `attribute tokens add attributes and no colour`() {
    #expect(span(.emphasis).look == nil)
    #expect(span(.emphasis).style.attributes == .italic)
    #expect(span(.typo).style.underlineStyle == .single)
    #expect(span(.link).look == .role(.accent))
    #expect(span(.link).style.underlineStyle == .single)
  }

  @Test
  func `code and mark draw on a fill and key and icon are forms`() {
    #expect(span(.code).look == SpanLook(role: .warning, fill: .surface))
    #expect(span(.mark).look == SpanLook(fill: .faint(.accent)))
    #expect(span(.key).look == SpanLook(role: .primary, fill: .surface))
    #expect(span(.key).form == .keycap)
    #expect(span(.icon, .success).form == .icon)
    #expect(span(.icon, .success).look == .role(.success))
  }

  @Test
  func `a fill stays beside the colour another token sets`() {
    #expect(span(.strong, .mark).look == SpanLook(role: .primary, fill: .faint(.accent)))
    #expect(span(.mark, .error).look == SpanLook(role: .error, fill: .faint(.accent)))
    #expect(span(.error, .code).look == SpanLook(role: .error, fill: .surface))
    #expect(span(.key, .error).look == SpanLook(role: .error, fill: .surface))
    #expect(span(.key, .error).form == .keycap)
  }

  @Test
  func `a hidden span has no content and an unknown token is plain`() {
    #expect(span(.hide).content.isEmpty)
    #expect(span("myTone") == TextSpan("text"))
  }

  @Test
  func `a token drawn as another keeps its name`() {
    let added = SpanToken("added", drawnAs: .inserted)
    #expect(added.name == "added")
    #expect(added.role == .success)
    #expect(span(added).look == .role(.success))
    #expect(span(SpanToken("file", drawnAs: .path)).form == .path)
    #expect(span(SpanToken("block", drawnAs: .monospaced)) == TextSpan("text"))
    #expect(span(SpanToken("heading", drawnAs: .strong)) == span(.strong))
  }
}
