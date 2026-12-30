import TernWire
import TesseraCore
import TesseraTern
@_spi(Kinds) import TesseraWidgets
import Testing

@Suite(.timeLimit(.minutes(1)))
struct SpanLoweringTests {
  private func lowered(_ tokens: SpanToken...) -> TernWire.JSONValue {
    Lowering.json(TextSpan("text", tokens: tokens))
  }

  private func object(_ tokens: String) -> TernWire.JSONValue {
    TernWire.JSONValue.object(["s": .string(tokens), "t": .string("text")])
  }

  @Test
  func `muted and dim go out as the dim token, as they did before spans carried a role`()
  {
    #expect(lowered(.muted) == object("dim"))
    #expect(lowered(.dim) == object("dim"))
    #expect(lowered(.muted, .dim) == object("dim"))
  }

  @Test
  func `a single toned span keeps its tone`() {
    #expect(lowered(.error) == object("error"))
    #expect(lowered(.success) == object("success"))
    #expect(lowered(.warning) == object("warning"))
    #expect(lowered(.info) == object("info"))
    #expect(lowered(.pending) == object("pending"))
    #expect(!Lowering.isPlain(TextSpan("text", tokens: [.error])))
  }

  @Test
  func `attributes and tones add up and each token goes out once`() {
    #expect(lowered(.strong, .error) == object("strong error"))
    #expect(lowered(.emphasis, .strong) == object("strong em"))
    #expect(lowered(.deleted) == object("del"))
    #expect(lowered(.link) == object("link"))
    #expect(lowered(.accent) == object("accent"))
  }

  @Test
  func `fills and forms go out as their tokens`() {
    #expect(lowered(.mark) == object("mark"))
    #expect(lowered(.code) == object("code"))
    #expect(lowered(.key) == object("key"))
    #expect(lowered(.path) == object("path"))
    #expect(lowered(.icon, .success) == object("success icon"))
  }

  @Test
  func `a span with no style goes out as its text`() {
    let span = TextSpan("text", tokens: [])
    #expect(Lowering.isPlain(span))
    #expect(Lowering.json(span) == .string("text"))
    #expect(Lowering.isPlain(TextSpan("text", tokens: [.monospaced])))
  }
}
