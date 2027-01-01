import Tessera
@_spi(Kinds) import TesseraWidgets

/// How a row or a column lines its children up across it.
private enum StackAlignment: WireCases {
  /// On the text of their first lines, which differs from the start only on a host.
  case baseline
  case center
  case end
  case start
  case stretch
}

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
      let alignment: StackAlignment? = r.take("align")
      let across: HorizontalAlignment? =
        switch alignment {
        case .start: .leading
        case .center: .center
        case .end: .trailing
        case .baseline, .stretch, nil: nil
        }
      let spacing: Spacing? = r.take("gap")
      var v =
        if let spacing {
          VStack(alignment: across, spacing: spacing) { content }
        } else {
          VStack(alignment: across) { content }
        }
      if alignment == .baseline { v = v.alignedToBaseline() }
      if alignment == .stretch { v = v.stretchingChildren() }
      if let justification = justification(r) { v = v.justify(justification) }
      // A host keeps a column on one line whatever this says, and `VStack` has no such option.
      _ = r.take("wrap", Bool.self)
      return AnyView(v)
    }
  }

  static func row() -> KindDecoder {
    KindDecoder("row") { r in
      let content = r.content
      let alignment: StackAlignment? = r.take("align")
      let across: VerticalAlignment? =
        switch alignment {
        case .start: .top
        case .center: .center
        case .end: .bottom
        case .baseline, .stretch, nil: nil
        }
      let spacing: Spacing? = r.take("gap")
      var v =
        if let spacing {
          HStack(alignment: across, spacing: spacing) { content }
        } else {
          HStack(alignment: across) { content }
        }
      if alignment == .baseline { v = v.alignedToBaseline() }
      if alignment == .stretch { v = v.stretchingChildren() }
      if let justification = justification(r) { v = v.justify(justification) }
      if r.take("wrap") == true { v = v.wrap() }
      return AnyView(v)
    }
  }

  static func card() -> KindDecoder {
    KindDecoder("card", slots: ["head", "end"]) { r in
      let content = r.content
      let end = r.slot("end")
      // Set on each card, so that one inside a bare card keeps the looks the wire gives it.
      let variant: CardVariant? = r.take("variant")
      let style: CardStyle = variant == .bare ? .bare : .automatic
      let icon: IconName? = r.take("icon")
      let meta: Spans? = r.take("meta")

      @MainActor func finish<C: View, H: View, E: View>(_ card: Card<C, H, E>) -> AnyView
      {
        AnyView(
          card
            .status(r.take("status"))
            .collapsible(r.take("collapsible") ?? false)
            .collapsed(r.take("collapsed") ?? false)
            .preview(r.take("preview"))
            .selected(r.take("selected") ?? false)
            .inset(r.take("inset") ?? false)
            .cardStyle(style)
        )
      }

      if let head = r.slot("head") {
        guard let end else {
          return finish(
            Card(icon: icon, meta: meta, content: { content }, header: { head }))
        }
        return finish(
          Card(
            icon: icon, meta: meta, content: { content }, header: { head }, end: { end }))
      }
      let title: Spans = r.take("head") ?? ""
      guard let end else {
        return finish(Card(title, icon: icon, meta: meta) { content })
      }
      return finish(
        Card(title, icon: icon, meta: meta, content: { content }, end: { end }))
    }
  }

  static func section() -> KindDecoder {
    KindDecoder("section", slots: ["head"]) { r in
      let content = r.content

      @MainActor func finish<C: View, H: View>(_ section: Section<C, H>) -> AnyView {
        AnyView(
          section
            .collapsible(r.take("collapsible") ?? false)
            .collapsed(r.take("collapsed") ?? false)
        )
      }

      if let head = r.slot("head") {
        return finish(Section(content: { content }, header: { head }))
      }
      let title: Spans = r.take("head") ?? ""
      return finish(Section(title) { content })
    }
  }

  static func split() -> KindDecoder {
    KindDecoder("split") { r in
      let content = r.content
      var v = SplitView(r.take("dir"), sizes: r.take("sizes") ?? []) { content }
      let style: SplitViewStyle
      let variant: SplitVariant? = r.take("variant")
      switch variant {
      case .gutter: style = .gutter
      case .hairline: style = .hairline
      case .tiles: style = .tiles
      case nil: style = .automatic
      }
      // A record is the common `{w, h}` bound, which the reader lays over every kind.
      var minIsRecord = false
      if case .object? = r.node.props["min"] {
        minIsRecord = true
      }
      if !minIsRecord {
        switch r.take("min") as SplitMinimumName? {
        case .each(let minimums): v = v.minimums(minimums)
        case .every(let minimum): v = v.minimum(minimum)
        case nil: break
        }
      }
      if let height: Extent = r.take("h") {
        v = v.height(height)
      }
      v = v.active(r.take("active"))
      return AnyView(v.splitViewStyle(style))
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
      let stick: ScrollStick? = r.take("stick")
      // Without `stick` a host does nothing with this either.
      let pinned = r.take("pinned").map { (follows: Bool) in Binding.constant(follows) }
      if stick == .end {
        v = pinned.map(v.followsEnd(_:)) ?? v.followsEnd()
      }
      switch r.take("noun") as ScrollNounName? {
      case .regular(let singular): v = v.noun(singular)
      case .irregular(let singular, let plural): v = v.noun(singular, plural: plural)
      case nil: break
      }
      let styled = v.scrollViewStyle(style)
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
      let title: Spans? = r.take("title")
      let text: Spans? = r.take("text")
      var v = Empty(title, icon: r.take("icon"), text: text) { content }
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
      v = v.framed(r.take("frame") ?? false)
      v = v.over(r.take("over") ?? false)
      return AnyView(v.emptyStyle(style))
    }
  }

  static func rule() -> KindDecoder {
    KindDecoder("rule", slots: ["end"]) { r in
      let label: Spans? = r.take("label")
      let icon: IconName? = r.take("icon")
      let time: String? = r.take("time")
      let kind: RuleKind? = r.take("variant")

      @MainActor func finish<E: View>(_ rule: Rule<E>) -> AnyView {
        AnyView(kind.map(rule.kind) ?? rule)
      }

      guard let end = r.slot("end") else {
        return finish(Rule(label, icon: icon, time: time))
      }
      return finish(Rule(label, icon: icon, time: time) { end })
    }
  }

  static func spacer() -> KindDecoder {
    KindDecoder("spacer") { r in
      AnyView(Spacer(r.take("size") ?? .md))
    }
  }

  static func layoutDecoders() -> [KindDecoder] {
    [col(), row(), card(), section(), split(), scroll(), empty(), rule(), spacer()]
  }
}
