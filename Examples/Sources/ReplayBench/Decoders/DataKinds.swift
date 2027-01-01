import Tessera
import TesseraWidgets

extension KindDecoders {
  static func keyValue() -> KindDecoder {
    KindDecoder("kv") { r in
      let v = KeyValueView(r.take("items") ?? [])
      // Set on each list, so that one inside a styled view keeps the look the wire gives it.
      let look: KeyValueViewVariant? = r.take("layout")
      return AnyView(v.keyValueViewStyle(look?.style ?? .automatic))
    }
  }

  static func stats() -> KindDecoder {
    KindDecoder("stats") { r in
      let v = Stats(r.take("items") ?? [])
      return AnyView(v)
    }
  }

  static func table() -> KindDecoder {
    KindDecoder("table") { r in
      var v = TableControl(columns: [], rows: [])
      r.set(&v, "cols", \.columns)
      r.set(&v, "rows", \.rows)
      r.set(&v, "selectable", \.isSelectable)
      r.set(&v, "selected", \.selected)
      r.set(&v, "empty", \.empty)
      r.set(&v, "sort", \.sort)
      r.set(&v, "multi", \.isMulti)
      r.set(&v, "picked", \.picked)
      r.set(&v, "bar", \.bar)
      r.set(&v, "hint", \.hint)
      let look: TableVariant? = r.take("variant")
      return AnyView(v.tableStyle(look?.style ?? .automatic))
    }
  }

  static func tree() -> KindDecoder {
    KindDecoder("tree") { r in
      var v = TreeControl([])
      r.set(&v, "nodes", \.nodes)
      return AnyView(v)
    }
  }

  static func jsonKind() -> KindDecoder {
    KindDecoder("json") { r in
      var v = JSON(r.take("value") ?? .null)
      if let depth: Int = r.take("open") {
        v = v.expanded(depth: depth)
      }
      return AnyView(v.partial(r.take("partial") ?? false))
    }
  }

  static func badge() -> KindDecoder {
    KindDecoder("badge") { r in
      AnyView(Badge(r.take("text") ?? ""))
    }
  }

  static func keyCaps() -> KindDecoder {
    KindDecoder("kbd") { r in
      AnyView(KeyCaps(r.take("keys") ?? []))
    }
  }

  static func icon() -> KindDecoder {
    KindDecoder("icon") { r in
      AnyView(Icon(r.take("name") ?? .box))
    }
  }

  static func avatar() -> KindDecoder {
    KindDecoder("avatar") { r in
      var v = Avatar()
      // A shape a recording may still ask for, which an avatar does not have.
      _ = r.take("variant", String.self)
      r.set(&v, "text", \.text)
      r.set(&v, "seed", \.seed)
      r.set(&v, "icon", \.icon)
      r.set(&v, "blob", \.blob)
      r.set(&v, "size", \.controlSize)
      r.set(&v, "status", \.status)
      return AnyView(v)
    }
  }

  static func avatars() -> KindDecoder {
    KindDecoder("avatars") { r in
      var v = Avatars([])
      r.set(&v, "items", \.items)
      r.set(&v, "max", \.max)
      r.set(&v, "size", \.controlSize)
      r.set(&v, "label", \.label)
      return AnyView(v)
    }
  }

  static func image() -> KindDecoder {
    KindDecoder("image") { r in
      let content = r.content
      var v =
        r.has("builtin") ? Image(builtin: .omp) { content } : Image(blob: "") { content }
      r.set(&v, "blob", \.blob)
      r.set(&v, "builtin", \.builtin)
      r.set(&v, "alt", \.alt)
      r.set(&v, "w", \.width)
      r.set(&v, "h", \.height)
      r.set(&v, "path", \.path)
      return AnyView(v)
    }
  }

  static func carousel() -> KindDecoder {
    KindDecoder("carousel") { r in
      let content = r.content
      var v = Carousel(index: r.take("index")) { content }
        .loop(r.take("loop") ?? false)
      if let height: CarouselHeight = r.take("h") {
        v = v.slideHeight(height)
      }
      // Set on each carousel, so that one inside a slide keeps the look the wire gives it.
      let look: CarouselVariant? = r.take("variant")
      return AnyView(v.carouselStyle(look?.style ?? .automatic))
    }
  }

  static func attachment() -> KindDecoder {
    KindDecoder("attachment") { r in
      var v = Attachment("")
      r.set(&v, "name", \.name)
      r.set(&v, "ext", \.fileExtension)
      r.set(&v, "mime", \.mime)
      r.set(&v, "size", \.size)
      r.set(&v, "meta", \.detail)
      r.set(&v, "blob", \.blob)
      r.set(&v, "path", \.path)
      let phase: AttachmentPhaseName? = r.take("state")
      let share: Double? = r.take("progress")
      let reason: String? = r.take("error")
      if let phase {
        v = v.state(phase.state(share: share, reason: reason))
        // A failed one offers Retry, which the sender of the description answers.
        if case .error = phase {
          v = v.onRetry {}
        }
      }
      r.set(&v, "removable", \.isRemovable)
      r.set(&v, "actions", \.actions)
      let look: AttachmentVariant? = r.take("variant")
      return AnyView(v.attachmentStyle(look?.style ?? .automatic))
    }
  }

  static func dataDecoders() -> [KindDecoder] {
    [
      keyValue(), stats(), table(), tree(), jsonKind(), badge(), keyCaps(), icon(),
      avatar(),
      avatars(), image(), carousel(), attachment(),
    ]
  }
}
