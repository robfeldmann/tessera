import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension KindDecoders {
  static func status() -> KindDecoder {
    KindDecoder("status") { r in
      // The wire names a segment's group; the view divides the two with a `Spacer`.
      let leading = r.children { $0.props["side"] != .string("right") }
      let trailing = r.children { $0.props["side"] == .string("right") }
      var v = Status {
        leading
        Spacer()
        trailing
      }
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
      // The strip around the segment reads its side.
      _ = r.raw("side")
      if let priority: Double = r.take("priority") {
        return AnyView(v.layoutPriority(Int(exactly: priority.rounded()) ?? 0))
      }
      return AnyView(v)
    }
  }

  static func toast() -> KindDecoder {
    KindDecoder("toast") { r in
      let toasts = Toasts()
      let text: String = r.take("text") ?? ""
      let detail: String? = r.take("sub")
      let tone = r.take("tone", Tone?.self).flatMap(\.self)
      let act: ActionName? = r.take("action")
      let label: String? = r.take("label")
      let button = act.map { act in { Button(label ?? act.name) } }
      if let ttl: Int = r.take("ttl") {
        toasts.show(
          text, detail: detail, tone: tone ?? .success, duration: .milliseconds(ttl),
          action: button)
      } else {
        toasts.show(text, detail: detail, tone: tone ?? .success, action: button)
      }
      return AnyView(EmptyView().toasts(toasts))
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
      let anchor: OverlayAnchor? = r.take("anchor")
      let side: OverlaySide? = r.take("side")
      let size: OverlaySize? = r.take("size")
      // The host takes an overlay that says nothing to stand beside the page.
      let isModal: Bool = r.take("modal") ?? false
      let head: Spans? = r.take("head")
      let icon: IconName? = r.take("icon")
      let meta: Spans? = r.take("meta")
      @MainActor func finish<C: View, E: View, F: View>(_ v: Overlay<C, E, F>) -> AnyView
      {
        // The host offers a way out of every overlay, so each closes itself.
        AnyView(v.anchored(at: anchor).modal(isModal).onDismiss {}.overlayStyle(style))
      }
      switch (end, foot) {
      case (let end?, let foot?):
        return finish(
          Overlay(
            head, icon: icon, meta: meta, side: side, size: size, content: { content },
            end: { end }, foot: { foot }))
      case (let end?, nil):
        return finish(
          Overlay(
            head, icon: icon, meta: meta, side: side, size: size, content: { content },
            end: { end }))
      case (nil, let foot?):
        return finish(
          Overlay(
            head, icon: icon, meta: meta, side: side, size: size, content: { content },
            foot: { foot }))
      case (nil, nil):
        return finish(
          Overlay(head, icon: icon, meta: meta, side: side, size: size) { content })
      }
    }
  }

  static func chromeDecoders() -> [KindDecoder] {
    [status(), statusItem(), toast(), overlay()]
  }
}
