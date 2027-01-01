import TesseraCore

/// A row of a ``Menu`` or of a menu of a ``MenuBar``: a label with what choosing it does, a
/// check or a radio row, the head of a submenu, a section's title, or a line between groups.
///
/// ```swift
/// Menu("File", items: [
///   MenuItem("Rename", icon: .edit) { rename() }.keyboardShortcut("r"),
///   MenuItem("Wrap Lines") { wraps.toggle() }.checked(wraps),
///   MenuItem("Export").submenu([
///     MenuItem("PNG") { export(.png) },
///     MenuItem("SVG") { export(.svg) },
///   ]),
///   .separator,
///   MenuItem("Delete") { delete() }.destructive(),
/// ])
/// ```
///
/// Choosing a row runs its action once and closes the menu. A check or a radio row changes
/// nothing by itself: its action changes the program's state, from which the program says
/// which rows are ``checked(_:)``.
///
/// A row is known by its label, to scenarios and to a terminal that draws its own controls.
/// Rows of one menu, its submenus included, with the same label each run their own action;
/// from the second on they are known by the label with a number after it, such as `Open 2`.
public struct MenuItem {
  /// A line between groups of rows.
  public static var separator: Self { Self(entry: .separator) }

  /// The row without its action and without the rows of its submenu.
  private var entry: MenuEntry
  /// The rows of its submenu.
  private var items: [Self] = []
  private var action: (() -> Void)?
  /// Whether this is a radio row of the group its place in the menu gives.
  private var isRadio = false
  /// Whether the label names the row, so that another row may have the name too.
  private var isNamedByLabel = false

  /// A row labeled `label` after `icon`, that runs `action` when a person chooses it.
  public init(_ label: String, icon: IconName? = nil, action: (() -> Void)? = nil) {
    entry = .row(MenuEntryRow(action: ActionName(label), label: label, icon: icon))
    self.action = action
    isNamedByLabel = true
  }

  /// A row that runs `act`, sent as the act alone and labeled from its name: `zoom-in` is
  /// `Zoom in`.
  @_spi(Kinds) public init(act: ActionName) {
    entry = .action(act)
  }

  /// A row that runs `act`, labeled `label` (from the act when `nil`) after `icon`.
  @_spi(Kinds) public init(act: ActionName, label: String?, icon: IconName? = nil) {
    entry = .row(MenuEntryRow(action: act, label: label, icon: icon))
  }

  private init(entry: MenuEntry) {
    self.entry = entry
  }

  /// A section's title, `title`, which a person cannot choose.
  public static func header(_ title: String) -> Self {
    Self(entry: .header(title))
  }

  /// This row chosen by the key `first`, or by the chord of `first` and `more`, and showing
  /// it at its right: `keyboardShortcut("r")`, `keyboardShortcut("cmd", "r")`.
  ///
  /// The key works while the menu is open and while it is closed, for a row of a submenu
  /// too: not while the row, the row its submenu opens from, or the menu is disabled, and
  /// not under a modal. A closed menu takes no key for a row without an action. A ``Menu``
  /// keeps the key while it is scrolled out of sight and while a narrow ``Buttons`` group
  /// leaves it out, as a ``Button`` does; a ``MenuBar`` has it while the bar is on screen.
  /// The key never opens the menu.
  ///
  /// While the menu is closed the key is offered as a ``Button``'s is: after the view with
  /// focus and those around it, so a letter still goes into a focused text field, and before
  /// every ``TesseraCore/View/keyBinding(_:_:label:priority:when:isEnabled:action:)`` of the
  /// program. Where a button or another menu on screen has the same key, the one that comes
  /// first in the view tree takes it; within a menu, the key that opens the menu comes first
  /// and then the rows in order. A ``KeyLegend`` lists the key of a
  /// closed menu's row only when the row has a ``keyLegend(_:priority:)``.
  ///
  /// Keys are named as for ``Button/keyboardShortcut(_:_:)``. A row with a submenu takes no
  /// key and shows none.
  public func keyboardShortcut(_ first: String, _ more: String...) -> Self {
    changing { $0.keys = [first] + more }
  }

  /// This row chosen by the chord `keys` and showing it at its right, as
  /// ``keyboardShortcut(_:_:)`` says. An empty chord is none.
  public func keyboardShortcut(_ keys: [String]) -> Self {
    changing { $0.keys = keys }
  }

  /// This row's key listed as `label` in a ``KeyLegend`` while the menu is closed:
  /// `MenuItem("Scroll Down") { … }.keyboardShortcut("J").keyLegend("scroll")`.
  ///
  /// The legend does not list the key of a row without this, of a row that is disabled or
  /// has no action, or of a menu that is open, which shows the keys of its rows itself. Rows
  /// of one menu, or of the menus of one bar, with the same `label` are one entry, such as
  /// `J/K scroll`.
  ///
  /// The key is listed with those of the program: in the place of a
  /// ``TesseraCore/View/keyBinding(_:_:label:priority:when:isEnabled:action:)`` that has the
  /// same key, and before all of them where none has. The row takes the key from such a
  /// binding, so the legend never shows the binding's label for it.
  ///
  /// - Parameters:
  ///   - label: What the key does, in a word or two: `scroll`, `quit`.
  ///   - priority: How long the legend keeps the key as its row narrows, as for a
  ///     `keyBinding`: the larger value is kept longer.
  public func keyLegend(_ label: String, priority: KeyLegendPriority = .standard) -> Self
  {
    changing { $0.legend = MenuRowLegend(label: label, priority: priority) }
  }

  /// This row with `detail` as a second line under its label, or after the label in a
  /// ``MenuStyle/dense`` menu.
  public func detail(_ detail: String) -> Self {
    changing { $0.detail = detail }
  }

  /// This row as a check row, with its mark while `checked` is true.
  public func checked(_ checked: Bool = true) -> Self {
    changing { $0.checked = checked }
  }

  /// This row as one of a group of radio rows, of which one is ``checked(_:)``. The radio
  /// rows between two separators or headers are one group.
  public func radio() -> Self {
    var copy = self
    copy.isRadio = true
    return copy
  }

  /// This row as one of the radio rows of `group`, of which one is ``checked(_:)``.
  @_spi(Kinds) public func radio(_ group: String) -> Self {
    changing { $0.radio = group }
  }

  /// This row dimmed and not choosable when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    changing { $0.disabled = disabled ? .yes : nil }
  }

  /// This row dimmed and not choosable, with `reason` in place of its ``detail(_:)``.
  public func disabled(reason: String) -> Self {
    changing { $0.disabled = .reason(reason) }
  }

  /// This row in the error color when `destructive` is true, for an action that destroys.
  public func destructive(_ destructive: Bool = true) -> Self {
    changing { $0.isDestructive = destructive }
  }

  /// This row opening `items` beside it as a submenu. The row then runs nothing itself. A
  /// ``separator`` and a ``header(_:)`` open nothing, so on them this has no effect.
  public func submenu(_ items: [Self]) -> Self {
    var copy = self
    copy.items = items
    return copy
  }

  /// This row with `change` made to its fields; the separator and a header have none.
  private func changing(_ change: (inout MenuEntryRow) -> Void) -> Self {
    var copy = self
    copy.entry = entry.changing(change)
    return copy
  }
}

/// The rows of a menu as it keeps them: its entries, each row with an id of its own across
/// the submenus, and what each row runs.
struct MenuItemRows {
  private(set) var entries: [MenuEntry] = []
  /// What the rows run, by the row's id.
  private var actions: [String: () -> Void] = [:]

  init(_ items: [MenuItem]) {
    var acts: [String] = []
    var labels: [String] = []
    MenuItem.collectNames(of: items, acts: &acts, labels: &labels)
    var texts = PickerTexts(reserving: acts)
    var names = texts.claim(labels)[...]
    entries = MenuItem.entries(of: items, taking: &names, actions: &actions)
  }

  /// Whether choosing the row with id `id` runs something.
  func hasAction(_ id: String) -> Bool {
    actions[id] != nil
  }

  /// Runs what the row with id `id` runs.
  func run(_ id: String) {
    actions[id]?()
  }
}

extension MenuItem {
  /// Collects the names of `items` and of their submenus, in order: those of the rows
  /// written with an act, which keep them, and those of the rows named by their label.
  fileprivate static func collectNames(
    of items: [Self], acts: inout [String], labels: inout [String]
  ) {
    for item in items {
      guard let row = item.entry.row else {
        continue
      }
      if item.isNamedByLabel {
        labels.append(row.action.name)
      } else {
        acts.append(row.action.name)
      }
      collectNames(of: item.items, acts: &acts, labels: &labels)
    }
  }

  /// The entries of `items`, which take `names` and add to `actions` as
  /// ``entry(taking:actions:)`` says. The id of the first radio row between two separators
  /// or headers names the group of the others there, so no two groups of a menu share a name.
  fileprivate static func entries(
    of items: [Self], taking names: inout ArraySlice<String>,
    actions: inout [String: () -> Void]
  ) -> [MenuEntry] {
    var group: String?
    return items.map { item in
      let entry = item.entry(taking: &names, actions: &actions)
      guard let row = entry.row else {
        group = nil
        return entry
      }
      guard item.isRadio else {
        return entry
      }
      let name = group ?? row.action.name
      group = name
      return entry.changing { $0.radio = name }
    }
  }

  /// The entry of this row, a row named by its label under the next of `names`, with its
  /// action and those of its submenu added to `actions`.
  fileprivate func entry(
    taking names: inout ArraySlice<String>, actions: inout [String: () -> Void]
  ) -> MenuEntry {
    guard let row = entry.row else {
      return entry
    }
    let id = isNamedByLabel ? names.removeFirst() : row.action.name
    if let action, items.isEmpty {
      actions[id] = action
    }
    guard isNamedByLabel || !items.isEmpty else {
      return entry
    }
    let items = Self.entries(of: items, taking: &names, actions: &actions)
    return entry.changing {
      $0.action = ActionName(id)
      $0.items = items
    }
  }
}
