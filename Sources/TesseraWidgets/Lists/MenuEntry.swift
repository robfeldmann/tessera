import TesseraCore

/// An entry of a menu as the menu keeps, draws and sends it: a ``MenuItem`` without what it
/// runs.
package enum MenuEntry: Hashable, PropValue, Sendable {
  /// A row running an act, written as its name.
  case action(ActionName)
  /// A section's title.
  case header(String)
  /// A row with its fields.
  case row(MenuEntryRow)
  /// A line between groups of rows.
  case separator

  package static var propKinds: PropKinds { [.name, .record] }

  package static var names: Set<String> { ["separator"] }

  package static var fields: Set<String> { ["act", "header", "row"] }

  /// The row's fields; the separator and a header have none.
  var row: MenuEntryRow? {
    switch self {
    case .action(let action): MenuEntryRow(action: action)
    case .row(let row): row
    case .header, .separator: nil
    }
  }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .action(let action): .record(["act": action.descriptionValue])
    case .header(let title): .record(["header": .string(title)])
    case .row(let row): .record(["row": row.descriptionValue])
    case .separator: .name("separator")
    }
  }

  /// This entry with `change` made to its fields; the separator and a header have none, and
  /// a row written as its name gains them.
  func changing(_ change: (inout MenuEntryRow) -> Void) -> Self {
    guard var row else {
      return self
    }
    change(&row)
    return .row(row)
  }
}

/// The fields of a row of a menu.
package struct MenuEntryRow: Hashable, Sendable {
  /// The act the row runs, whose name is the row's id.
  package var action: ActionName
  package var checked: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// The line under the label.
  package var detail: String?
  package var disabled: Disabling?
  package var icon: IconName?
  package var isDestructive = false
  /// The rows of its submenu.
  package var items: [MenuEntry] = []
  package var keys: [String] = []
  package var label: String?
  package var legend: MenuRowLegend?
  /// The row's name, when it is not its label.
  package var name: String?
  /// The group of a radio row.
  package var radio: String?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["act": action.descriptionValue]
    fields["label"] = label.map(DescriptionValue.string)
    fields["icon"] = icon?.descriptionValue
    if !keys.isEmpty {
      fields["keys"] = keys.descriptionValue
    }
    fields["detail"] = detail.map(DescriptionValue.string)
    fields["checked"] = checked.map(DescriptionValue.bool)
    fields["radio"] = radio.map(DescriptionValue.string)
    fields["disabled"] = disabled?.descriptionValue
    if isDestructive {
      fields["danger"] = .bool(true)
    }
    if !items.isEmpty {
      fields["items"] = items.descriptionValue
    }
    return .record(fields)
  }

  package init(
    action: ActionName, label: String? = nil, icon: IconName? = nil, name: String? = nil
  ) {
    self.action = action
    self.label = label
    self.icon = icon
    self.name = name
  }
}

/// How a key legend lists the key of a row of a closed menu.
package struct MenuRowLegend: Hashable, Sendable {
  package var label: String
  /// How long the legend keeps the key as its row narrows.
  package var priority: KeyLegendPriority
}

extension KeyDeclaration {
  /// Lists this key of a row of a closed menu as `legend` says, and not at all without one.
  mutating func list(as legend: MenuRowLegend?) {
    isListedWithProgram = true
    isListed = legend != nil
    if let legend {
      label = legend.label
      priority = legend.priority
    }
  }
}

// MARK: - What a menu draws of a row

/// What a menu draws of a row that runs an act.
package struct MenuRowFacts: Equatable, Sendable {
  /// The act, whose name is the row's id.
  package var action: ActionName
  /// The text of the row's label.
  package var label: String
  /// A symbol that leads the label.
  package var icon: IconName?
  /// The keys shown at the right, as the chord's key names.
  package var keys: [String]
  /// Whether the row is checked, `nil` for a row with no check.
  package var checked: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// Whether the row is drawn in the error color.
  package var isDestructive: Bool
  /// Whether the row cannot be chosen.
  package var isDisabled: Bool
  /// The line under the label.
  package var detail: String?
  /// Why the row cannot be chosen, when it says.
  package var disabledReason: String?
  /// The group of a radio row, `nil` for one that is none.
  package var radio: String?
  /// The row's name, when it is not its label.
  package var name: String?
  /// The rows of the row's submenu, empty when it has none.
  package var items: [MenuEntry] = []
  /// What a key legend lists the row's key as while the menu is closed, `nil` for not at all.
  package var legend: MenuRowLegend?

  /// The row's id.
  package var id: String { action.name }
}

/// What a menu draws of an entry.
package enum MenuEntryShape: Equatable, Sendable {
  /// A section's title.
  case header(String)
  /// A row that runs an act.
  case row(MenuRowFacts)
  /// The line between groups.
  case separator

  /// A row's icon; a header and a separator have none.
  var icon: IconName? {
    if case .row(let facts) = self { facts.icon } else { nil }
  }
}

extension MenuEntry {
  /// What a menu draws of this entry. A row with no label is labeled by its act's name,
  /// the first letter upper case and its hyphens blanks: `zoom-in` is `Zoom in`.
  package var shape: MenuEntryShape {
    switch self {
    case .separator: .separator
    case .header(let title): .header(title)
    case .action(let action): .row(Self.facts(of: MenuEntryRow(action: action)))
    case .row(let row): .row(Self.facts(of: row))
    }
  }

  private static func facts(of row: MenuEntryRow) -> MenuRowFacts {
    var reason: String?
    if case .reason(let text) = row.disabled {
      reason = text
    }
    return MenuRowFacts(
      action: row.action, label: row.label ?? title(of: row.action), icon: row.icon,
      keys: row.keys, checked: row.checked, isDestructive: row.isDestructive,
      isDisabled: row.disabled != nil, detail: row.detail, disabledReason: reason,
      radio: row.radio, name: row.name, items: row.items, legend: row.legend)
  }

  private static func title(of action: ActionName) -> String {
    let name = String(action.name.map { $0 == "-" ? " " : $0 })
    return name.prefix(1).uppercased() + name.dropFirst()
  }
}
