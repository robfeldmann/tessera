import Tessera
@_spi(Kinds) import TesseraWidgets

extension KindDecoders {
  /// The justification of a row or a column; `start`, where the children begin, is what the
  /// stacks do when none is set.
  @MainActor
  private static func justification(_ r: NodeReader) -> Justification? {
    if case .string("start")? = r.node.props["justify"] {
      _ = r.raw("justify")
      return nil
    }
    return r.take("justify")
  }

  static func col() -> KindDecoder {
    KindDecoder("col") { r in
      let content = r.content
      let alignment: TesseraWidgets.Alignment? = r.take("align")
      let spacing: Spacing? = r.take("gap")
      var v =
        switch (alignment, spacing) {
        case (_, let spacing?):
          VStack(alignment: alignment, spacing: spacing) { content }
        case (let alignment?, nil): VStack(alignment: alignment) { content }
        case (nil, nil): VStack { content }
        }
      if let justification = justification(r) { v = v.justify(justification) }
      // A host keeps a column on one line whatever this says, and `VStack` has no such option.
      _ = r.take("wrap", Bool.self)
      return AnyView(v)
    }
  }

  static func row() -> KindDecoder {
    KindDecoder("row") { r in
      let content = r.content
      let alignment: TesseraWidgets.Alignment? = r.take("align")
      let spacing: Spacing? = r.take("gap")
      var v =
        switch (alignment, spacing) {
        case (_, let spacing?):
          HStack(alignment: alignment, spacing: spacing) { content }
        case (let alignment?, nil): HStack(alignment: alignment) { content }
        case (nil, nil): HStack { content }
        }
      if let justification = justification(r) { v = v.justify(justification) }
      if r.take("wrap") == true { v = v.wrap() }
      return AnyView(v)
    }
  }

  static func card() -> KindDecoder {
    KindDecoder("card", slots: ["head", "end"]) { r in
      let content = r.content
      let head = r.slot("head")
      let end = r.slot("end")
      // Set on each card, so that one inside a bare card keeps the look the wire gives it.
      let variant: CardVariant? = r.take("variant")
      let style: CardStyle = variant == .bare ? .bare : .automatic
      @MainActor func fill<C: View, H: View, E: View>(_ v: inout Card<C, H, E>) {
        r.set(&v, "head", \.title)
        r.set(&v, "icon", \.icon)
        r.set(&v, "meta", \.meta)
        r.set(&v, "status", \.status)
        r.set(&v, "collapsible", \.isCollapsible)
        r.set(&v, "collapsed", \.isCollapsed)
        r.set(&v, "preview", \.preview)
        r.set(&v, "selected", \.isSelected)
        r.set(&v, "inset", \.isInset)
      }
      switch (head, end) {
      case (let head?, let end?):
        var v = Card(content: { content }, header: { head }, end: { end })
        fill(&v)
        return AnyView(v.cardStyle(style))
      case (let head?, nil):
        var v = Card(content: { content }, header: { head })
        fill(&v)
        return AnyView(v.cardStyle(style))
      case (nil, let end?):
        var v = Card("", content: { content }, end: { end })
        fill(&v)
        return AnyView(v.cardStyle(style))
      case (nil, nil):
        var v = Card("") { content }
        fill(&v)
        return AnyView(v.cardStyle(style))
      }
    }
  }

  static func section() -> KindDecoder {
    KindDecoder("section", slots: ["head"]) { r in
      let content = r.content
      let head = r.slot("head")
      @MainActor func fill<C: View, H: View>(_ v: inout Section<C, H>) {
        r.set(&v, "head", \.head)
        r.set(&v, "collapsible", \.isCollapsible)
        r.set(&v, "collapsed", \.isCollapsed)
      }
      switch head {
      case let head?:
        var v = Section(content: { content }, header: { head })
        fill(&v)
        return AnyView(v)
      case nil:
        var v = Section("") { content }
        fill(&v)
        return AnyView(v)
      }
    }
  }

  static func split() -> KindDecoder {
    KindDecoder("split") { r in
      let content = r.content
      var v = SplitView { content }
      let style: SplitViewStyle
      let variant: SplitVariant? = r.take("variant")
      switch variant {
      case .gutter: style = .gutter
      case .hairline: style = .hairline
      case .tiles: style = .tiles
      case nil: style = .automatic
      }
      r.set(&v, "dir", \.axis)
      r.set(&v, "sizes", \.sizes)
      // A record is the common `{w, h}` bound, which the reader lays over every kind.
      var minIsRecord = false
      if case .object? = r.node.props["min"] {
        minIsRecord = true
      }
      if !minIsRecord {
        r.set(&v, "min", \.minimum)
      }
      r.set(&v, "h", \.height)
      r.set(&v, "active", \.activeHandle)
      return AnyView(v.splitStyle(style))
    }
  }

  static func scroll() -> KindDecoder {
    KindDecoder("scroll") { r in
      let content = r.content
      var v =
        if let gap: Spacing = r.take("gap") {
          ScrollView(spacing: gap) { content }
        } else {
          ScrollView { content }
        }
      let style: ScrollViewStyle
      let variant: ScrollVariant? = r.take("variant")
      switch variant {
      case .bar: style = .bar
      case .fade: style = .fade
      case nil: style = .automatic
      }
      if let stick: ScrollStick = r.take("stick") {
        v = v.stick(stick)
      }
      if let pinned: Bool = r.take("pinned") {
        v = v.pinned(pinned)
      }
      switch r.take("noun") as ScrollNoun? {
      case .regular(let singular): v = v.noun(singular)
      case .irregular(let singular, let plural): v = v.noun(singular, plural: plural)
      case nil: break
      }
      let styled = v.scrollStyle(style)
      return switch r.take("bar") as ScrollBarName? {
      case .always: AnyView(styled.scrollIndicators(.visible))
      case .auto: AnyView(styled.scrollIndicators(.automatic))
      case nil: AnyView(styled)
      }
    }
  }

  static func empty() -> KindDecoder {
    KindDecoder("empty") { r in
      let content = r.content
      var v = Empty { content }
      let style: EmptyStyle
      // A drop zone is an argument of the view, so no style names it.
      let variant: EmptyVariant? = r.take("variant")
      switch variant {
      case .center: style = .center
      case .inline: style = .inline
      case .drop:
        style = .automatic
        v = v.dropZone()
      case nil: style = .automatic
      }
      r.set(&v, "icon", \.icon)
      r.set(&v, "title", \.title)
      r.set(&v, "text", \.text)
      r.set(&v, "frame", \.isFramed)
      r.set(&v, "over", \.isOver)
      return AnyView(v.emptyStyle(style))
    }
  }

  static func rule() -> KindDecoder {
    KindDecoder("rule", slots: ["end"]) { r in

      let end = r.slot("end")
      @MainActor func fill<E: View>(_ v: inout Rule<E>) {
        r.set(&v, "variant", \.kind)
        r.set(&v, "label", \.label)
        r.set(&v, "icon", \.icon)
        r.set(&v, "time", \.time)
      }
      switch end {
      case let end?:
        var v = Rule { end }
        fill(&v)
        return AnyView(v)
      case nil:
        var v = Rule()
        fill(&v)
        return AnyView(v)
      }
    }
  }

  static func spacer() -> KindDecoder {
    KindDecoder("spacer") { r in
      var v = SpacerView()
      r.set(&v, "size", \.size)
      return AnyView(v)
    }
  }

  static func layoutDecoders() -> [KindDecoder] {
    [col(), row(), card(), section(), split(), scroll(), empty(), rule(), spacer()]
  }
}
