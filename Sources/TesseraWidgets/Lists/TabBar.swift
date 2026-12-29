@_spi(Kinds) import TesseraCore
import TesseraLayout

/// A row of the places of an app or of a page, one of them current.
///
/// ```swift
/// TabBar(
///   selection: $page,
///   items: [
///     TabBarItem("Deploys", value: .deploys).count(48),
///     TabBarItem("Pods", value: .pods),
///     TabBarItem("Settings", value: .hooks).menu([
///       TabBarMenuItem("Hooks", value: .hooks),
///       TabBarMenuItem("Secrets", value: .secrets),
///     ]),
///   ])
/// ```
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
/// A terminal that draws its own controls is sent one of two elements: its navigation when
/// the bar is ``TabBarStyle/filled`` or an entry has an icon or a menu, and its tabs
/// otherwise.
@_spi(Kinds) public struct TabBar<Value: Hashable>: View {
  private let selection: Binding<Value?>
  /// Whether nothing the bar asks for can change what it shows.
  private let isConstant: Bool
  /// Whether the program gave a binding that keeps what is written to it.
  private let isBound: Bool
  private let items: [TabBarItem<Value>]
  private var openValue: Value?
  private var keys = TabBarKeys.brackets
  private var selectAction: ((Value) -> Void)?

  public var body: some View {
    EnvironmentReader { environment in
      TabBarControl(contents(style: environment.tabBarStyle), choose: choose)
    }
  }

  private var choose: ((String) -> Void)? {
    isBound || selectAction != nil ? { select(text: $0) } : nil
  }

  /// A bar of `items` with the one of `selection` current, or none for `nil`. The program
  /// answers what a person chooses in ``onSelect(_:)``.
  public init(selection: Value?, items: [TabBarItem<Value>]) {
    self.selection = Binding(get: { selection }, set: { _ in })
    isConstant = false
    isBound = false
    self.items = items
  }

  /// A bar of `items` that shows and changes the value of `selection`.
  public init(selection: Binding<Value>, items: [TabBarItem<Value>]) {
    self.selection = Binding(
      get: { selection.wrappedValue },
      set: { asked in
        if let asked {
          selection.wrappedValue = asked
        }
      })
    isConstant = selection.isConstant
    isBound = !selection.isConstant
    self.items = items
  }

  /// A bar of `items` that shows and changes the value of `selection`, which is `nil` while
  /// no entry is current. Nothing in the bar sets it back to `nil`.
  public init(selection: Binding<Value?>, items: [TabBarItem<Value>]) {
    self.selection = selection
    isConstant = selection.isConstant
    isBound = !selection.isConstant
    self.items = items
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
  public func open(_ value: Value?) -> Self {
    setting(\.openValue, value)
  }

  private func contents(style: TabBarStyle) -> TabBarContents {
    TabBarContents(
      entries: items.map(\.described), selection: text(of: selection.wrappedValue),
      open: isConstant ? nil : items.first { $0.value == openValue }?.text,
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
      if item.value == value {
        return item.text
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
      if item.text == text {
        return item.value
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

/// An entry of a ``TabBar``: a place to go, or the head of a menu of places.
///
/// A terminal that draws its own controls is sent a text for each entry and answers with
/// it. That is the entry's `id` if it has one, else a value that is a `String`, else a
/// `String` raw value, else the label. The entries and menu rows of one bar need a text
/// each: give an `id` to two with the same label, and to one whose label changes while the
/// bar is on screen.
@_spi(Kinds) public struct TabBarItem<Value: Hashable> {
  let value: Value
  /// What the entry is sent as and answered with.
  let text: String
  private let label: Spans
  private var icon: IconName?
  private var count: TextOrNumber?
  private(set) var rows: [TabBarMenuItem<Value>] = []

  /// The entry as the bar draws and sends it.
  var described: TabBarEntry {
    TabBarEntry(
      id: text, label: label, icon: icon, count: count, items: rows.map(\.described))
  }

  /// The entry for `value`, shown as `label`.
  public init(_ label: some SpansConvertible, value: Value) {
    let label = label.spans
    self.init(
      label: label, value: value,
      text: value as? String ?? (value as? any RawRepresentable)?.rawValue as? String
        ?? label.labelText ?? "")
  }

  /// The entry for `value`, shown as `label` and sent as `id`.
  public init(_ label: some SpansConvertible, value: Value, id: String) {
    self.init(label: label.spans, value: value, text: id)
  }

  private init(label: Spans, value: Value, text: String) {
    self.label = label
    self.value = value
    self.text = text
  }

  /// This entry with the number `count` after its label.
  public func count(_ count: Int) -> Self {
    setting(\.count, .number(count))
  }

  /// This entry with the text `count` after its label, such as `"99+"` or `"new"`.
  public func count(_ count: String) -> Self {
    setting(\.count, .text(count))
  }

  /// This entry with `icon` before its label.
  public func icon(_ icon: IconName) -> Self {
    setting(\.icon, icon)
  }

  /// This entry opening a menu of `rows`. A key that chooses the entry selects its own
  /// value, so let that value show the first of the rows or a page about them all.
  public func menu(_ rows: [TabBarMenuItem<Value>]) -> Self {
    setting(\.rows, rows)
  }

  private func setting<Setting>(
    _ keyPath: WritableKeyPath<Self, Setting>, _ value: Setting
  ) -> Self {
    var copy = self
    copy[keyPath: keyPath] = value
    return copy
  }
}

/// A row of the menu of a ``TabBarItem``: a place to go. It is sent as an entry is.
@_spi(Kinds) public struct TabBarMenuItem<Value: Hashable> {
  let value: Value
  /// What the row is sent as and answered with.
  let text: String
  private let label: String
  private var detail: TextOrNumber?
  private var icon: IconName?

  /// The row as the bar draws and sends it.
  var described: TabBarEntryRow {
    TabBarEntryRow(id: text, label: label, detail: detail, icon: icon)
  }

  /// The row for `value`, shown as `label`.
  public init(_ label: String, value: Value) {
    self.init(
      label, value: value,
      id: value as? String ?? (value as? any RawRepresentable)?.rawValue as? String
        ?? label)
  }

  /// The row for `value`, shown as `label` and sent as `id`.
  public init(_ label: String, value: Value, id: String) {
    self.label = label
    self.value = value
    text = id
  }

  /// This row with the number `detail` at its far end.
  public func detail(_ detail: Int) -> Self {
    setting(\.detail, .number(detail))
  }

  /// This row with `detail`, a few quiet words about it, at its far end.
  public func detail(_ detail: String) -> Self {
    setting(\.detail, .text(detail))
  }

  /// This row with `icon` before its label.
  public func icon(_ icon: IconName) -> Self {
    setting(\.icon, icon)
  }

  private func setting<Setting>(
    _ keyPath: WritableKeyPath<Self, Setting>, _ value: Setting
  ) -> Self {
    var copy = self
    copy[keyPath: keyPath] = value
    return copy
  }
}

extension TabBarItem: Sendable where Value: Sendable {}

extension TabBarMenuItem: Sendable where Value: Sendable {}

/// The keys that choose an entry of a ``TabBar``, set with ``TabBar/keys(_:)``. They work
/// while any part of the screen has the focus, and none follows from how the bar looks.
///
/// A key that chooses is declared only while the program reads the choice, by a binding or
/// by ``TabBar/onSelect(_:)``.
@_spi(Kinds) public struct TabBarKeys: Equatable, Sendable {
  enum Choice {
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
