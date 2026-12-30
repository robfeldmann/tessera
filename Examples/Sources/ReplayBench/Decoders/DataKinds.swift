import Tessera
@_spi(Kinds) import TesseraWidgets

extension KindDecoders {
  static func keyValue() -> KindDecoder {
    KindDecoder("kv") { r in
      var v = KeyValueView([])
      r.set(&v, "items", \.items)
      r.set(&v, "layout", \.layout)
      return AnyView(v)
    }
  }

  static func stats() -> KindDecoder {
    KindDecoder("stats") { r in
      var v = Stats([])
      r.set(&v, "items", \.items)
      return AnyView(v)
    }
  }

  static func table() -> KindDecoder {
    KindDecoder("table") { r in
      var v = Table(columns: [], rows: [])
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
      var v = Tree([])
      r.set(&v, "nodes", \.nodes)
      return AnyView(v)
    }
  }

  static func jsonKind() -> KindDecoder {
    KindDecoder("json") { r in
      var v = JSON(.null)
      r.set(&v, "value", \.value)
      r.set(&v, "open", \.open)
      r.set(&v, "partial", \.isPartial)
      return AnyView(v)
    }
  }

  static func badge() -> KindDecoder {
    KindDecoder("badge") { r in
      var v = Badge("")
      r.set(&v, "text", \.text)
      return AnyView(v)
    }
  }

  static func keyCaps() -> KindDecoder {
    KindDecoder("kbd") { r in
      var v = KeyCaps([])
      r.set(&v, "keys", \.keys)
      return AnyView(v)
    }
  }

  static func icon() -> KindDecoder {
    KindDecoder("icon") { r in
      var v = Icon(.box)
      r.set(&v, "name", \.name)
      return AnyView(v)
    }
  }

  static func avatar() -> KindDecoder {
    KindDecoder("avatar") { r in
      var v = Avatar()
      let look: AvatarVariant? = r.take("variant")
      v = v.square(look == .square)
      r.set(&v, "text", \.text)
      r.set(&v, "seed", \.seed)
      r.set(&v, "icon", \.icon)
      r.set(&v, "blob", \.blob)
      r.set(&v, "size", \.size)
      r.set(&v, "status", \.status)
      return AnyView(v)
    }
  }

  static func avatars() -> KindDecoder {
    KindDecoder("avatars") { r in
      var v = Avatars([])
      r.set(&v, "items", \.items)
      r.set(&v, "max", \.max)
      r.set(&v, "size", \.size)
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
      var v = Carousel { content }
      r.set(&v, "index", \.index)
      r.set(&v, "loop", \.isLooping)
      r.set(&v, "h", \.slideHeight)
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
      r.set(&v, "meta", \.meta)
      r.set(&v, "blob", \.blob)
      r.set(&v, "path", \.path)
      r.set(&v, "state", \.state)
      r.set(&v, "progress", \.progress)
      r.set(&v, "error", \.error)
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
