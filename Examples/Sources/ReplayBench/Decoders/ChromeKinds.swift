import Tessera
@_spi(Kinds) import TesseraWidgets

extension KindDecoders {
  static func status() -> KindDecoder {
    KindDecoder("status") { r in
      let content = r.content
      var v = Status { content }
      r.set(&v, "transparent", \.isTransparent)
      return AnyView(v)
    }
  }

  static func statusItem() -> KindDecoder {
    KindDecoder("seg") { r in
      let content = r.content
      var v = StatusItem(icon: nil) { content }
      r.set(&v, "text", \.text)
      r.set(&v, "spans", \.text)
      r.set(&v, "icon", \.icon)
      r.set(&v, "side", \.side)
      r.set(&v, "priority", \.priority)
      return AnyView(v)
    }
  }

  static func toast() -> KindDecoder {
    KindDecoder("toast") { r in
      var v = Toast("")
      r.set(&v, "text", \.text)
      r.set(&v, "sub", \.sub)
      r.set(&v, "action", \.action)
      r.set(&v, "label", \.label)
      r.set(&v, "ttl", \.ttl)
      return AnyView(v)
    }
  }

  static func overlay() -> KindDecoder {
    KindDecoder("overlay", slots: ["end", "foot"]) { r in
      let content = r.content
      let end = r.slot("end")
      let foot = r.slot("foot")
      // An overlay may be opened from inside another, whose style would reach it.
      let variant: OverlayVariant? = r.take("variant")
      let style = variant?.style ?? .automatic
      @MainActor func fill<C: View, E: View, F: View>(_ v: inout Overlay<C, E, F>) {
        r.set(&v, "anchor", \.anchor)
        r.set(&v, "side", \.side)
        r.set(&v, "size", \.size)
        r.set(&v, "modal", \.isModal)
        r.set(&v, "head", \.head)
        r.set(&v, "icon", \.icon)
        r.set(&v, "meta", \.meta)
      }
      switch (end, foot) {
      case (let end?, let foot?):
        var v = Overlay(content: { content }, end: { end }, foot: { foot })
        fill(&v)
        return AnyView(v.overlayStyle(style))
      case (let end?, nil):
        var v = Overlay(content: { content }, end: { end })
        fill(&v)
        return AnyView(v.overlayStyle(style))
      case (nil, let foot?):
        var v = Overlay(content: { content }, foot: { foot })
        fill(&v)
        return AnyView(v.overlayStyle(style))
      case (nil, nil):
        var v = Overlay { content }
        fill(&v)
        return AnyView(v.overlayStyle(style))
      }
    }
  }

  static func chromeDecoders() -> [KindDecoder] {
    [status(), statusItem(), toast(), overlay()]
  }
}
