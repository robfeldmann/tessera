import Tessera
@_spi(Kinds) import TesseraWidgets

extension KindDecoders {
  static func el() -> KindDecoder {
    KindDecoder("el") { r in
      let content = r.content
      var v = El(r.take("tag") ?? "div") { content }
      r.set(&v, "tag", \.tag)
      r.set(&v, "class", \.className)
      r.set(&v, "attrs", \.attributes)
      r.set(&v, "text", \.text)
      r.set(&v, "type", \.type)
      r.set(&v, "name", \.name)
      r.set(&v, "value", \.value)
      r.set(&v, "checked", \.isChecked)
      r.set(&v, "disabled", \.isDisabled)
      return AnyView(v)
    }
  }

  static func elDecoders() -> [KindDecoder] {
    [el()]
  }
}
