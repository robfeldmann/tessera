import TesseraCore

/// An entry of a tab bar, under the text it is sent as.
package struct TabBarEntry: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["count", "icon", "id", "items", "label"] }

  /// The id a selection names.
  var id: String
  var label: Spans
  var icon: IconName?
  var count: TextOrNumber?
  /// The rows of its menu; empty when it has none.
  var items: [TabBarEntryRow] = []

  /// The name a person reads for the entry.
  var name: String {
    label.labelText ?? id
  }

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = [
      "id": .string(id), "label": .string(name),
    ]
    fields["icon"] = icon?.descriptionValue
    fields["count"] = count?.descriptionValue
    if !items.isEmpty {
      fields["items"] = items.descriptionValue
    }
    return .record(fields)
  }
}

/// A row of the menu of a ``TabBarEntry``.
package struct TabBarEntryRow: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["detail", "icon", "id", "label"] }

  var id: String
  var label: String
  var detail: TextOrNumber?
  var icon: IconName?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = [
      "id": .string(id), "label": .string(label),
    ]
    fields["detail"] = detail?.descriptionValue
    fields["icon"] = icon?.descriptionValue
    return .record(fields)
  }
}

/// An entry as the element `tabs` takes it: a label with the count written into it.
package struct TabBarTab: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["id", "label"] }

  var id: String
  var label: Spans

  package var descriptionValue: DescriptionValue {
    .record(["id": .string(id), "label": label.descriptionValue])
  }
}

/// The look a bar is sent as in the element `nav`.
package enum NavVariant: NamedOption {
  /// Plain words in a line with a thin rule below; a stroke under a word tells which is
  /// current.
  case links
  /// The items share a shallow tray, and the current one looks lifted out of it.
  case pills
}

/// The look a bar is sent as in the element `tabs`.
package enum TabsVariant: NamedOption {
  /// Tabs over an underline.
  case underline
}

/// What a tab bar is made of: the values that decide how it draws and what its events do.
package struct TabBarContents: Equatable, Sendable {
  var entries: [TabBarEntry]
  /// The id of the current entry or menu row.
  var selection: String?
  /// The id of the entry whose menu the program has open.
  var open: String?
  var look: TabBarStyle.Look
  var keys: TabBarKeys
  /// Whether the bar takes no key and no press.
  var isInert = false
}

extension TabBarContents {
  /// Whether the bar is a navigation rather than a row of tabs: it is filled, or an entry
  /// has an icon or a menu. It decides the element the bar is sent as.
  var isNavigation: Bool {
    look == .filled || entries.contains { $0.icon != nil || !$0.items.isEmpty }
  }

  /// Whether the bar draws filled rather than underlined.
  var isFilled: Bool {
    switch look {
    case .automatic: isNavigation
    case .filled: true
    case .underlined: false
    }
  }

  var navVariant: NavVariant? {
    switch look {
    case .automatic: nil
    case .filled: .pills
    case .underlined: .links
    }
  }

  /// A filled bar is no `tabs`.
  var tabsVariant: TabsVariant? {
    look == .underlined ? .underline : nil
  }

  var tabs: [TabBarTab] {
    entries.map { entry in
      let count = entry.count.map {
        [TextSpan(" \($0.drawnText)", tokens: [.muted])]
      }
      return TabBarTab(id: entry.id, label: Spans(entry.label.runs + (count ?? [])))
    }
  }

  /// The menu the bar opens by itself: each entry's rows, every entry, which a click or a
  /// digit selects, and the entries `More` may hold, every one but the current one.
  var menu: OwnedMenuModel {
    OwnedMenuModel(
      groups: entries.filter { !$0.items.isEmpty }
        .map { OwnedMenuModel.Group(id: $0.id, rows: $0.items.map(\.id)) },
      selectable: entries.map(\.id) + places,
      moreable: entries.filter { !isActive($0) }.map(\.id),
      open: open, active: selection)
  }

  /// The place in the bar of each entry, by its id.
  var entryIndices: [String: Int] {
    Dictionary(
      entries.indices.map { (entries[$0].id, $0) }
    ) { first, _ in first }
  }

  /// The ids of the places the bar reaches, in order: an entry, or each row of its menu.
  private var places: [String] {
    entries.flatMap { entry in
      entry.items.isEmpty ? [entry.id] : entry.items.map(\.id)
    }
  }

  /// The rows the bar takes when `mark` tells its current entry.
  func rows(marked mark: TabBarMark) -> Int {
    isFilled || mark == .solidChip ? 1 : 2
  }

  /// Whether `entry` is the current one: it is selected, or a row of its menu is.
  func isActive(_ entry: TabBarEntry) -> Bool {
    entry.id == selection || entry.items.contains { $0.id == selection }
  }

  /// The id of the place `step`, 1 or -1, from the selected one, wrapping at the ends. From
  /// an entry that has a menu and is selected itself, the place after it is the menu's
  /// first row. With nothing selected it is the first place for a step forward and the last
  /// for a step back.
  func place(_ step: Int) -> String? {
    let places = places
    guard !places.isEmpty else {
      return nil
    }
    if let index = places.firstIndex(where: { $0 == selection }) {
      return places[(index + step + places.count) % places.count]
    }
    let head = entries.first { $0.id == selection }?.items.first?.id
    let start = head.flatMap { places.firstIndex(of: $0) } ?? 0
    return step > 0 ? places[start] : places[(start - 1 + places.count) % places.count]
  }

  /// The rows of the menu of `group`: an entry's own, or the entries `More` holds.
  func menuRows(of group: OwnedMenuModel.Group) -> [OwnedMenuRow] {
    guard !group.isMore else {
      let indices = entryIndices
      return group.rows.compactMap { id in
        indices[id].map { index in
          let entry = entries[index]
          return OwnedMenuRow(
            id: entry.id, icon: entry.icon, label: entry.name,
            detail: entry.count?.drawnText)
        }
      }
    }
    return entries.first { $0.id == group.id }?.items.map { row in
      OwnedMenuRow(
        id: row.id, icon: row.icon, label: row.label, detail: row.detail?.drawnText)
    } ?? []
  }

  /// These contents with each entry and row whose id is in `ids` sent as the text there.
  func renamed(_ ids: [String: String]) -> TabBarContents {
    guard !ids.isEmpty else {
      return self
    }
    var contents = self
    for index in contents.entries.indices {
      let id = contents.entries[index].id
      contents.entries[index].id = ids[id] ?? id
      for row in contents.entries[index].items.indices {
        let id = contents.entries[index].items[row].id
        contents.entries[index].items[row].id = ids[id] ?? id
      }
    }
    contents.selection = contents.selection.map { ids[$0] ?? $0 }
    contents.open = contents.open.map { ids[$0] ?? $0 }
    return contents
  }
}

extension OwnedMenuModel {
  /// The id of the row the cursor is on in the open menu, by `state`.
  func activeRow(_ state: OwnedMenuState) -> String? {
    guard let group = openGroup(state), let index = cursorIndex(in: group, state: state)
    else {
      return nil
    }
    return group.rows[index]
  }
}
