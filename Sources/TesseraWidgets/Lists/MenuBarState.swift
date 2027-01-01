import TesseraCore

/// What a menu bar keeps for itself: the menu that shows, and where the cursor is in it.
package struct MenuBarState: Equatable, Sendable {
  /// The id of the menu that shows, `nil` while none does.
  package private(set) var openID: String?
  /// The id the program last had showing, which wins when it changes.
  private var programOpenID: String?
  /// The cursor in the menu that shows, and the submenus open from it.
  package var menu = MenuState()

  package init() {}

  /// Shows the menu with id `id`, or none for `nil`, its cursor at the start.
  mutating func show(_ id: String?) {
    openID = id
    menu.setOpen(id != nil)
  }

  /// Brings the state in line with the bar's menus and with the menu the program has
  /// showing, which it follows whatever a person did when `isBound`.
  mutating func reconcile(
    _ menus: [MenuBarEntry], showing programID: String?, isBound: Bool, active: String?
  ) {
    if programOpenID != programID || isBound {
      programOpenID = programID
      if openID != programID {
        show(programID)
      }
    }
    guard let entry = openMenu(of: menus) else {
      return
    }
    menu.reconcile(
      items: entry.items, isOpen: true, isBound: true, active: active, isDisabled: false)
  }

  /// The one of `menus` that shows, `nil` when none does, the bar has it no more or it has
  /// no rows.
  func openMenu(of menus: [MenuBarEntry]) -> MenuBarEntry? {
    openID.flatMap { id in menus.first { $0.id == id && $0.canOpen } }
  }
}

/// A menu of a menu bar as the bar keeps, draws and sends it: a ``MenuBarMenu`` without what
/// its rows run.
package struct MenuBarEntry: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { [.record] }

  package static var fields: Set<String> { ["id", "items", "label"] }

  /// The menu's id.
  package var id: String
  /// The menu's title; its id when `nil`.
  package var label: String?
  /// Its rows.
  package var items: [MenuEntry]

  /// Whether the menu has rows to show.
  var canOpen: Bool { !items.isEmpty }

  /// The title as the bar draws it.
  var title: String { label ?? id }

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = [
      "id": .string(id), "items": items.descriptionValue,
    ]
    fields["label"] = label.map(DescriptionValue.string)
    return .record(fields)
  }

  package init(id: String, label: String? = nil, items: [MenuEntry]) {
    self.id = id
    self.label = label
    self.items = items
  }
}
