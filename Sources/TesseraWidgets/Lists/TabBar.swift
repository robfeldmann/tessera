import TesseraCore
import TesseraLayout

/// A row of the places of an app or of a page, one of them current.
///
/// ```swift
/// TabBar(selection: $page) {
///   Text("Deploys").tag(.deploys).count(48)
///   Text("Pods").tag(.pods)
///   Text("Settings").tag(.hooks).menu {
///     Text("Hooks").tag(.hooks)
///     Text("Secrets").tag(.secrets)
///   }
/// }
/// ```
///
/// Each entry is a ``Text`` with the value of its place as its tag. It keeps the styles of
/// the text, and can have an icon, a count and a menu, as ``Choice`` says. A row of a menu
/// shows its label in one style.
///
/// The bar draws the row and nothing else: the program draws the page of the current value
/// beside it. To choose a value rather than a place, such as a filter, use a ``Picker``
/// with ``PickerStyle/segmented``.
///
/// The program owns the selection. A bar draws it and asks for another one: it writes the
/// binding, if it was given one, and then does the action of ``onSelect(_:)``. A bar over a
/// constant binding shows its selection and takes no key and no press.
///
/// The bar takes no focus. ``keys(_:)`` says which keys choose an entry while any part of
/// the screen has the focus; `[` and `]` do unless it says otherwise.
///
/// An entry with a menu does not go anywhere itself when it is pressed: it opens the menu,
/// and is current while it or one of its rows is selected. The open menu takes every key:
/// ↑ and ↓ move its cursor, Enter chooses, and Escape or a press outside closes it.
///
/// Entries there is no room for fold into a `More` entry at the end, which counts them and
/// opens a menu of them. The current entry always stays in the row, cut when there is no
/// room for all of it. Too narrow for it and `More` both, the bar shows the current entry
/// alone, and the keys still reach the others.
///
/// ``TesseraCore/View/tabBarStyle(_:)`` sets how it looks.
///
/// Inside `disabled()` a bar takes no key and no press. It is not drawn dimmed.
///
/// A terminal that draws its own controls is sent one of two elements: its navigation when
/// the bar is ``TabBarStyle/filled`` or an entry has an icon or a menu, and its tabs
/// otherwise.
public struct TabBar<Value: Hashable>: View {
  private let selection: Binding<Value?>
  /// Whether nothing the bar asks for can change what it shows.
  private let isConstant: Bool
  /// Whether the program gave a binding that keeps what is written to it.
  private let isBound: Bool
  private let items: [TabBarPlace<Value>]
  /// What tells the entries and rows apart, empty while no label names one.
  private let identities: [PickerIdentity]
  private var openValue: Value?
  private var keys = TabBarKeys.brackets
  private var selectAction: ((Value) -> Void)?

  public var body: some View {
    EnvironmentReader { environment in
      TabBarControl(
        contents(style: environment.tabBarStyle), identities: identities, choose: choose)
    }
  }

  private var choose: ((String) -> Void)? {
    isBound || selectAction != nil ? { select(text: $0) } : nil
  }

  /// A bar of `tabs` with the one of `selection` current, or none for `nil`. The program
  /// answers what a person chooses in ``onSelect(_:)``.
  public init(
    selection: Value?, @ChoiceBuilder<Value> tabs: () -> ChoiceGroup<Value>
  ) {
    self.selection = Binding(get: { selection }, set: { _ in })
    isConstant = false
    isBound = false
    (items, identities) = distinct(tabs())
  }

  /// A bar of `tabs` that shows and changes the value of `selection`.
  public init(
    selection: Binding<Value>, @ChoiceBuilder<Value> tabs: () -> ChoiceGroup<Value>
  ) {
    self.selection = Binding(
      get: { selection.wrappedValue },
      set: { asked in
        if let asked {
          selection.wrappedValue = asked
        }
      })
    isConstant = selection.isConstant
    isBound = !selection.isConstant
    (items, identities) = distinct(tabs())
  }

  /// A bar of `tabs` that shows and changes the value of `selection`, which is `nil` while
  /// no entry is current. Nothing in the bar sets it back to `nil`.
  public init(
    selection: Binding<Value?>, @ChoiceBuilder<Value> tabs: () -> ChoiceGroup<Value>
  ) {
    self.selection = selection
    isConstant = selection.isConstant
    isBound = !selection.isConstant
    (items, identities) = distinct(tabs())
  }

  /// This bar with `keys` choosing its entries. Of two bars on a screen with the same keys,
  /// the first takes them, so give one of them other keys.
  public func keys(_ keys: TabBarKeys) -> Self {
    setting(\.keys, keys)
  }

  /// This bar doing `perform` with the value of the entry or menu row a person chooses, the
  /// current one included, after it is written to the binding the bar was given.
  public func onSelect(_ perform: @escaping (_ value: Value) -> Void) -> Self {
    setting(\.selectAction, perform)
  }

  /// This bar with the menu of the entry of `value` open, or none for `nil`. It wins over
  /// what a person did when it changes; a person can always close the menu. The menus of a
  /// bar over a constant binding stay shut.
  package func open(_ value: Value?) -> Self {
    setting(\.openValue, value)
  }

  private func contents(style: TabBarStyle) -> TabBarContents {
    TabBarContents(
      entries: items.map(\.described), selection: text(of: selection.wrappedValue),
      open: isConstant ? nil : items.first { $0.tab.value == openValue }?.tab.text,
      look: style.look, keys: keys, isInert: isConstant)
  }

  /// The text `value` is sent as when it is selected: that of its menu row or entry, or a
  /// `String` as it is written, unless that is the text of another value. A row comes
  /// before the entry it shares its value with, so the row is the current one in the open
  /// menu and the next key steps on from it.
  private func text(of value: Value?) -> String? {
    guard let value else {
      return nil
    }
    for item in items {
      if let row = item.rows.first(where: { $0.value == value }) {
        return row.text
      }
      if item.tab.value == value {
        return item.tab.text
      }
    }
    guard let text = value as? String, self.value(of: text) == nil else {
      return nil
    }
    return text
  }

  /// The value of the entry or menu row that is sent as `text`.
  private func value(of text: String) -> Value? {
    for item in items {
      if item.tab.text == text {
        return item.tab.value
      }
      if let row = item.rows.first(where: { $0.text == text }) {
        return row.value
      }
    }
    return nil
  }

  private func select(text: String) {
    guard let value = value(of: text) else {
      return
    }
    selection.wrappedValue = value
    selectAction?(value)
  }

  private func setting<Setting>(
    _ keyPath: WritableKeyPath<Self, Setting>, _ value: Setting
  ) -> Self {
    var copy = self
    copy[keyPath: keyPath] = value
    return copy
  }
}

/// An entry of a bar: a place to go, or the head of a menu of places.
struct TabBarPlace<Value: Hashable> {
  var tab: OfferedChoice<Value>
  var rows: [OfferedChoice<Value>]

  /// The entry as the bar draws and sends it.
  var described: TabBarEntry {
    TabBarEntry(
      id: tab.text, label: tab.choice.label, icon: tab.choice.icon,
      count: tab.choice.count,
      items: rows.map { row in
        TabBarEntryRow(
          id: row.text, label: row.choice.name,
          detail: row.choice.count ?? row.choice.hint.map(TextOrNumber.text),
          icon: row.choice.icon)
      })
  }

  init(_ tab: OfferedChoice<Value>) {
    self.tab = tab
    rows = OfferedChoice.list(tab.choice.rows)
  }
}

/// What tells an entry or row apart: two with one value and one text are the same place.
private struct TabBarPlaceName: Hashable {
  let value: AnyHashable
  let base: String

  init(_ choice: OfferedChoice<some Hashable>) {
    value = AnyHashable(choice.value)
    base = choice.base
  }
}

/// `tabs` with a text each, which a selection is sent and answered by, and what tells them
/// apart: an entry or row whose label another has is sent with a number after it, as a
/// ``Picker``'s option is. Nothing is numbered while every value or id names its own.
private func distinct<Value>(
  _ tabs: ChoiceGroup<Value>
) -> (items: [TabBarPlace<Value>], identities: [PickerIdentity]) {
  var items = OfferedChoice.list(tabs.choices).map { TabBarPlace($0) }
  guard
    items.contains(where: {
      $0.tab.isNamedByLabel || $0.rows.contains(where: \.isNamedByLabel)
    })
  else {
    return (items, [])
  }
  var places: [TabBarPlaceName] = []
  var seen: Set<TabBarPlaceName> = []
  for item in items {
    for choice in CollectionOfOne(item.tab) + item.rows {
      let place = TabBarPlaceName(choice)
      if seen.insert(place).inserted {
        places.append(place)
      }
    }
  }
  var names = PickerTexts()
  let texts = names.claim(places.map(\.base))
  let text = Dictionary(uniqueKeysWithValues: zip(places, texts))
  func rename(_ choice: inout OfferedChoice<Value>) {
    choice.text = text[TabBarPlaceName(choice)] ?? choice.base
  }
  for index in items.indices {
    rename(&items[index].tab)
    for row in items[index].rows.indices {
      rename(&items[index].rows[row])
    }
  }
  return (
    items,
    zip(places, texts).map { place, text in
      PickerIdentity(
        value: ValueKey(value: AnyHashable(place)), base: place.base, text: text)
    }
  )
}

/// The keys that choose an entry of a ``TabBar``, set with ``TabBar/keys(_:)``. They work
/// while any part of the screen has the focus, and none follows from how the bar looks.
///
/// A key that chooses is declared only while the program reads the choice, by a binding or
/// by ``TabBar/onSelect(_:)``.
public struct TabBarKeys: Hashable, Sendable {
  enum Choice: Hashable {
    case brackets
    case digits
    case none
  }

  // swiftformat:sort:begin
  /// `[` and `]` go to the place before and after the current one, past the last to the
  /// first. They stop at each row of a menu, not at the entry that opens it, and reach the
  /// entries that `More` holds.
  public static let brackets = Self(choice: .brackets)

  /// `1` to `9` go to the first nine entries, `More` or not. The digit of the current entry
  /// opens its menu and closes it again, and `0` opens `More` while there is one.
  public static let digits = Self(choice: .digits)

  /// No key: the program declares its own, or leaves the bar to the pointer.
  public static let none = Self(choice: .none)
  // swiftformat:sort:end

  let choice: Choice
}
