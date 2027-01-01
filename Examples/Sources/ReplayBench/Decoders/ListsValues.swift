import Tessera
import TesseraWidgets

extension BreadcrumbID: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .string(let id): self = .string(id)
    case .integer(let id): self = .number(id)
    default: throw .expected("a string or an integer", got: wire)
    }
  }
}

/// The looks of a `breadcrumb`, each a style of the view that draws it.
enum BreadcrumbVariant: WireCases {
  case chevron
  case path

  var style: BreadcrumbStyle {
    switch self {
    case .chevron: .chevron
    case .path: .path
    }
  }
}

/// The looks of a `menu`'s popover, each a style of the view that draws it.
enum MenuVariant: WireCases {
  case `default`
  case dense

  var style: MenuStyle {
    switch self {
    case .default: .automatic
    case .dense: .dense
    }
  }
}

/// The looks of a `menubar`, each a style of the view that draws it.
enum MenuBarVariant: WireCases {
  case pill
  case strip

  var style: MenuBarStyle {
    switch self {
    case .pill: .pill
    case .strip: .strip
    }
  }
}

/// The looks of a `nav`, each a style of the view that draws it.
enum NavVariant: WireCases {
  case links
  case pills

  var style: TabBarStyle {
    switch self {
    case .links: .underlined
    case .pills: .filled
    }
  }
}

/// The looks of a `pager`: `more` is an argument of the view, the others its styles.
enum PaginationVariant: WireCases {
  case more
  case pages
  case range

  var style: PaginationStyle {
    switch self {
    case .more: .automatic
    case .pages: .pages
    case .range: .range
    }
  }
}

/// The looks of a `tabs`: `segmented` is another view, a picker.
enum TabsVariant: WireCases {
  case segmented
  case underline
}

extension TextOrNumber: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .string(let text): self = .text(text)
    case .integer(let number): self = .number(number)
    default: throw .expected("a string or an integer", got: wire)
    }
  }
}

extension BreadcrumbItem: WireDecodable where Value == BreadcrumbID {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(
      try f.optional("label"), id: try f.required("id"), icon: f.icon(),
      href: try f.optional("href"))
    try f.finish()
  }
}

extension ListMax: WireDecodable {
  /// A fraction as a number, or `{lines: n}`.
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .integer, .number:
      self = .fraction(try Double(wire: wire))
    default:
      var f = try Fields(wire)
      self = .lines(try f.required("lines"))
      try f.finish()
    }
  }
}

extension MenuItem: WireDecodable {
  /// `"-"` for a separator, an act's name, `{header}`, or `{id, label, icon, keys, detail,
  /// checked, radio, disabled, danger, items}`.
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .string(let name):
      self = name == "-" ? .separator : Self(act: ActionName(name))
    case .object(let fields) where fields["header"] != nil:
      var f = try Fields(wire)
      self = .header(try f.required("header"))
      try f.finish()
    default:
      var f = try Fields(wire)
      var v = Self(
        act: try f.required("id"), label: try f.optional("label"), icon: f.icon()
      )
      if let keys: WireValue = try f.optional("keys") {
        if case .string(let key) = keys {
          v = v.keyboardShortcut(key)
        } else {
          v = v.keyboardShortcut(try [String](wire: keys))
        }
      }
      if let detail: String = try f.optional("detail") { v = v.detail(detail) }
      if let checked: Bool = try f.optional("checked") { v = v.checked(checked) }
      if let radio: String = try f.optional("radio") { v = v.radio(radio) }
      if let disabled: Disabling = try f.optional("disabled") {
        switch disabled {
        case .yes: v = v.disabled()
        case .reason(let reason): v = v.disabled(reason: reason)
        }
      }
      if let danger: Bool = try f.optional("danger") { v = v.destructive(danger) }
      if let items: [MenuItem] = try f.optional("items") { v = v.submenu(items) }
      try f.finish()
      self = v
    }
  }
}

extension MenuBarMenu: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    let id: String = try f.required("id")
    let items: [MenuItem] = try f.required("items")
    if let label: String = try f.optional("label") {
      self.init(label, id: id, items: items)
    } else {
      self.init(id: id, items: items)
    }
    try f.finish()
  }
}

/// An item of a `nav`.
struct NavItem: WireDecodable {
  let choice: Choice<String>

  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    let id: String = try f.required("id")
    let label: String? = try f.optional("label")
    var v = Text(label ?? id).tag(id)
    if let icon = f.icon() {
      v = v.icon(icon)
    }
    switch try f.optional("count") as TextOrNumber? {
    case .number(let count): v = v.count(count)
    case .text(let count): v = v.count(count)
    case nil: break
    }
    if let rows: [NavMenuItem] = try f.optional("items") {
      v = v.menu {
        for row in rows {
          row.choice
        }
      }
    }
    try f.finish()
    choice = v
  }
}

extension SearchPanelButton: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(try f.optional("label"), id: try f.required("id"))
    try f.set(&v, "keys", \.keys)
    try f.set(&v, "primary", \.isPrimary)
    try f.set(&v, "end", \.isEnd)
    try f.set(&v, "danger", \.isDanger)
    try f.set(&v, "on", \.isOn)
    try f.set(&v, "disabled", \.disabled)
    try f.finish()
    self = v
  }
}

extension SearchPanelColumnRecord: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(id: try f.required("id"))
    try f.set(&v, "head", \.head)
    try f.set(&v, "format", \.format)
    try f.set(&v, "priority", \.priority)
    try f.set(&v, "min", \.min)
    try f.finish()
    self = v
  }
}

extension SearchPanelConfirm: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(
      try f.required("text"), action: try f.optional("act"),
      label: try f.optional("label"))
    try f.finish()
  }
}

extension SearchPanelMark: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(
      try f.required("text"), seed: try f.optional("seed"), icon: f.icon())
    try f.finish()
  }
}

extension SearchPanelHit: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    let bounds = try [Int](wire: wire)
    guard bounds.count == 2 else { throw .expected("a pair of offsets", got: wire) }
    self.init(bounds[0], bounds[1])
  }
}

extension SearchPanelFact: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .integer, .number: self = .number(try Double(wire: wire))
    default: self = .text(try Spans(wire: wire))
    }
  }
}

extension SearchPanelChip: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(try f.required("text"))
    try f.set(&v, "dot", \.dot)
    try f.set(&v, "on", \.isOn)
    try f.set(&v, "auto", \.isAuto)
    try f.finish()
    self = v
  }
}

extension SearchPanelRow: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(try f.required("label") as Spans, id: try f.required("id"))
    try f.set(&v, "detail", \.detail)
    v.icon = f.icon()
    try f.set(&v, "role", \.role)
    try f.set(&v, "mark", \.mark)
    try f.set(&v, "dot", \.dot)
    try f.set(&v, "mono", \.isMono)
    try f.set(&v, "facts", \.facts)
    try f.set(&v, "badges", \.badges)
    try f.set(&v, "chips", \.chips)
    try f.set(&v, "tone", \.tone)
    try f.set(&v, "disabled", \.disabled)
    try f.set(&v, "hits", \.hits)
    try f.set(&v, "node", \.node)
    try f.set(&v, "depth", \.depth)
    try f.set(&v, "open", \.isOpen)
    try f.set(&v, "title", \.help)
    try f.finish()
    self = v
  }
}

extension SearchPanelOrder: WireDecodable {
  /// An item's id, or `{group, label, count}`.
  init(wire: WireValue) throws(WireFault) {
    if case .string(let id) = wire {
      self = .item(id)
      return
    }
    var f = try Fields(wire)
    self = .group(
      try f.required("group"), label: try f.required("label"),
      count: try f.optional("count"))
    try f.finish()
  }
}

extension SearchPanelScopeRecord: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(try f.required("label") as Spans, id: try f.required("id"))
    try f.set(&v, "group", \.group)
    try f.set(&v, "mark", \.mark)
    v.icon = f.icon()
    try f.set(&v, "dot", \.dot)
    try f.set(&v, "count", \.count)
    try f.set(&v, "disabled", \.disabled)
    try f.finish()
    self = v
  }
}

extension SearchPanelStripItem: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(try f.required("label") as Spans, id: try f.required("id"))
    try f.set(&v, "on", \.isOn)
    try f.set(&v, "dot", \.dot)
    try f.finish()
    self = v
  }
}

extension SearchPanelStrip: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(
      label: try f.optional("label"), items: try f.required("items"),
      selection: try f.optional("selected"))
    try f.finish()
  }
}

extension SearchPanelTabRecord: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(
      try f.required("label") as Spans, id: try f.required("id"),
      count: try f.optional("count"))
    try f.finish()
  }
}

/// An item of a `tabs`.
struct WireTab: WireDecodable {
  let id: String
  let label: Spans

  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    label = try f.required("label")
    id = try f.required("id")
    try f.finish()
  }
}

/// A row of the menu of a `nav` item.
struct NavMenuItem: WireDecodable {
  let choice: Choice<String>

  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    let id: String = try f.required("id")
    let label: String? = try f.optional("label")
    var v = Text(label ?? id).tag(id)
    switch try f.optional("detail") as TextOrNumber? {
    case .number(let detail): v = v.count(detail)
    case .text(let detail): v = v.hint(detail)
    case nil: break
    }
    if let icon = f.icon() {
      v = v.icon(icon)
    }
    try f.finish()
    choice = v
  }
}
