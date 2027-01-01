import Tessera
import TesseraWidgets

extension KindDecoders {
  static func list() -> KindDecoder {
    KindDecoder("list") { r in
      let content = r.content
      let selected: String? = r.take("selected")
      var v = List(selection: selected) { content }
      r.set(&v, "filter", \.filter)
      r.set(&v, "empty", \.empty)
      r.set(&v, "max", \.max)
      r.set(&v, "virtual", \.isVirtual)
      return AnyView(v)
    }
  }

  static func item() -> KindDecoder {
    KindDecoder("item") { r in
      var v = Item("")
      r.set(&v, "label", \.label)
      r.set(&v, "detail", \.detail)
      r.set(&v, "value", \.value)
      r.set(&v, "icon", \.icon)
      r.set(&v, "hint", \.hint)
      r.set(&v, "disabled", \.isDisabled)
      return AnyView(v)
    }
  }

  static func menu() -> KindDecoder {
    KindDecoder("menu") { r in
      var v = Menu(r.take("text"), icon: r.take("icon"), items: r.take("items") ?? [])
      let trigger: ButtonVariant? = r.take("trigger")
      v = v.role(trigger?.role).caret(r.take("caret") ?? false).active(r.take("active"))
      if let size: ControlSize = r.take("size") {
        v = v.controlSize(size)
      }
      if let open: Bool = r.take("open") {
        v = v.open(open)
      }
      if let align: MenuAlign = r.take("align") {
        v = v.align(align)
      }
      if let disabled: Disabling = r.take("disabled") {
        switch disabled {
        case .reason(let reason): v = v.disabled(reason: reason)
        case .yes: v = v.disabled()
        }
      }
      let look: MenuVariant? = r.take("variant")
      return AnyView(
        v.buttonStyle(trigger?.style ?? .automatic).menuStyle(look?.style ?? .automatic))
    }
  }

  static func menuBar() -> KindDecoder {
    KindDecoder("menubar") { r in
      let menus: [MenuBarMenu] = r.take("menus") ?? []
      let open: String? = r.take("open")
      let v = MenuBar(menus).icon(r.take("icon")).open(open).active(r.take("active"))
      let look: MenuBarVariant? = r.take("variant")
      return AnyView(v.menuBarStyle(look?.style ?? .automatic))
    }
  }

  static func tabs() -> KindDecoder {
    KindDecoder("tabs") { r in
      let items: [WireTab] = r.take("items") ?? []
      let selection: String? = r.take("active")
      let look: TabsVariant? = r.take("variant")
      switch look {
      case .segmented:
        // A row of tabs that filters is a picker.
        return AnyView(
          Picker(selection: selection) {
            for item in items {
              Text(item.label.plainText).tag(item.id)
            }
          }
          .pickerStyle(.segmented))
      case .underline, nil:
        return AnyView(
          TabBar(selection: selection) {
            for item in items {
              Text(item.label).tag(item.id)
            }
          }
          .tabBarStyle(look == nil ? .automatic : .underlined))
      }
    }
  }

  static func nav() -> KindDecoder {
    KindDecoder("nav") { r in
      let items: [NavItem] = r.take("items") ?? []
      let active: String? = r.take("active")
      let open: String? = r.take("open")
      let look: NavVariant? = r.take("variant")
      return AnyView(
        TabBar(selection: active) {
          for item in items {
            item.choice
          }
        }
        .keys(.digits)
        .open(open)
        .tabBarStyle(look?.style ?? .filled))
    }
  }

  static func breadcrumb() -> KindDecoder {
    KindDecoder("breadcrumb") { r in
      let items: [BreadcrumbItem<BreadcrumbID>] = r.take("items") ?? []
      var v = Breadcrumb(items).max(r.take("max")).active(r.take("active"))
      if let open: Bool = r.take("open") {
        v = v.open(open)
      }
      let look: BreadcrumbVariant? = r.take("variant")
      // The recorded program hears the breadcrumb, so it takes focus and presses.
      return AnyView(v.onSelect { _ in }.breadcrumbStyle(look?.style ?? .automatic))
    }
  }

  static func pagination() -> KindDecoder {
    KindDecoder("pager") { r in
      let look: PaginationVariant? = r.take("variant")
      let v = Pagination(
        page: r.take("page"), pages: r.take("pages"), total: r.take("total"),
        pageSize: r.take("size"), noun: r.take("label")
      )
      .more(look == .more)
      .loading(r.take("loading") ?? false)
      // The recorded program hears the pagination, so it takes focus and presses.
      .onChange { _ in }.onMore {}
      return AnyView(v.paginationStyle(look?.style ?? .automatic))
    }
  }

  static func picker() -> KindDecoder {
    KindDecoder("picker") { r in
      let content = r.content
      @MainActor func fill<P: View>(_ v: inout SearchPanelControl<P>) {
        r.set(&v, "size", \.size)
        r.set(&v, "layout", \.layout)
        r.set(&v, "preview", \.previewPlacement)
        r.set(&v, "text", \.title)
        r.set(&v, "subtitle", \.subtitle)
        r.set(&v, "icon", \.icon)
        r.set(&v, "query", \.query)
        r.set(&v, "cursor", \.cursor)
        r.set(&v, "placeholder", \.placeholder)
        r.set(&v, "noun", \.noun)
        r.set(&v, "focus", \.focus)
        r.set(&v, "state", \.state)
        r.set(&v, "message", \.message)
        r.set(&v, "empty", \.empty)
        r.set(&v, "total", \.total)
        r.set(&v, "items", \.items)
        r.set(&v, "itemsAdd", \.itemsAdd)
        r.set(&v, "itemsDel", \.itemsDel)
        r.set(&v, "order", \.order)
        r.set(&v, "selected", \.selection)
        r.set(&v, "current", \.current)
        r.set(&v, "hits", as: [String: [SearchPanelHit]].self, \.hits) { rows in
          rows.sorted { $0.key < $1.key }.map {
            SearchPanelRowHits(id: $0.key, hits: $0.value)
          }
        }
        r.set(&v, "columns", \.columns)
        r.set(&v, "confirm", \.confirm)
        r.set(&v, "scopes", \.scopes)
        r.set(&v, "scope", \.scope)
        r.set(&v, "tabs", \.tabs)
        r.set(&v, "tab", \.tab)
        r.set(&v, "strip", \.strip)
        r.set(&v, "actions", \.actions)
      }
      if r.node.children.isEmpty {
        var v = SearchPanelControl(selection: nil)
        fill(&v)
        return AnyView(v)
      }
      var v = SearchPanelControl(selection: nil) { content }
      fill(&v)
      return AnyView(v)
    }
  }

  static func listsDecoders() -> [KindDecoder] {
    [
      list(), item(), menu(), menuBar(), tabs(), nav(), breadcrumb(), pagination(),
      picker(),
    ]
  }
}
