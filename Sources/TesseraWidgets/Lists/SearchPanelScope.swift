import TesseraCore

/// One of the parts a ``SearchPanel`` divides its rows into, in the column beside them.
///
/// ```swift
/// SearchPanelScope("Soups", value: Course.soup).icon(.leaf).count(12)
/// ```
public struct SearchPanelScope<Scope: Hashable> {
  let value: Scope
  private(set) var record: SearchPanelScopeRecord

  /// A scope that reads `label` and stands for `value`.
  public init(_ label: some SpansConvertible, value: Scope) {
    self.value = value
    record = SearchPanelScopeRecord(label, id: "")
  }

  /// This scope with `icon` before its label.
  public func icon(_ icon: IconName) -> Self {
    setting(\.icon, icon)
  }

  /// This scope with `count` after its label, as for the rows in it.
  public func count(_ count: Int) -> Self {
    setting(\.count, count)
  }

  /// This scope under the header `title`, which it shares with the scopes next to it that
  /// name the same one.
  public func section(_ title: String) -> Self {
    setting(\.group, title)
  }

  /// This scope dimmed and not to be chosen when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? .yes : nil)
  }

  /// This scope dimmed and not to be chosen, with `reason` as its tooltip in a terminal that
  /// draws its own controls.
  public func disabled(reason: String) -> Self {
    setting(\.disabled, .reason(reason))
  }

  private func setting<Setting>(
    _ keyPath: WritableKeyPath<SearchPanelScopeRecord, Setting>, _ value: Setting
  ) -> Self {
    var copy = self
    copy.record[keyPath: keyPath] = value
    return copy
  }
}

/// A tab over the rows of a ``SearchPanel``.
///
/// ```swift
/// SearchPanelTab("Pinned", value: Shelf.pinned).count(3)
/// ```
public struct SearchPanelTab<Tab: Hashable> {
  let value: Tab
  private(set) var record: SearchPanelTabRecord

  /// A tab that reads `label` and stands for `value`.
  public init(_ label: some SpansConvertible, value: Tab) {
    self.value = value
    record = SearchPanelTabRecord(label, id: "")
  }

  /// This tab with `count` after its label, as for the rows in it.
  public func count(_ count: Int) -> Self {
    var copy = self
    copy.record.count = count
    return copy
  }
}

extension SearchPanelScope: Sendable where Scope: Sendable {}

extension SearchPanelTab: Sendable where Tab: Sendable {}

// MARK: - The choice of one

/// The scopes or the tabs of a program with the type of their values erased, by the ids they
/// are drawn and sent with.
struct SearchPanelChoice {
  let ids: [String]
  /// Whether the program's choice never changes.
  let isConstant: Bool
  /// Reads anew which one the program has chosen, `nil` when that is none of them.
  let read: () -> String?
  let write: (String) -> Void

  init<Value: Hashable>(
    _ values: [Value], labels: [Spans], selection: Binding<Value>
  ) {
    var names = PickerTexts()
    let ids = names.claim(
      zip(values, labels).map { value, label in
        value as? String ?? (value as? any RawRepresentable)?.rawValue as? String
          ?? label.plainText
      })
    self.ids = ids
    isConstant = selection.isConstant
    read = {
      values.firstIndex(of: selection.wrappedValue).map { ids[$0] }
    }
    write = { id in
      if let place = ids.firstIndex(of: id) {
        selection.wrappedValue = values[place]
      }
    }
  }
}
