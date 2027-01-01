/// A view for each element of a collection, identified by stable hashable keys.
///
/// A key must stay the same from one update to the next and differ between elements: focus
/// and scroll position follow it. The views are arranged by the container around them.
public struct ForEach<Data: RandomAccessCollection, ID: Hashable, Content: View>: View,
  _StructuralView, _ViewList
{
  public typealias Body = Never

  package let data: Data
  package let keyPath: KeyPath<Data.Element, ID>
  package let content: (Data.Element) -> Content

  /// Creates keyed children from `data` using `id` for each element's stable identity.
  public init(
    _ data: Data,
    id: KeyPath<Data.Element, ID>,
    @ViewBuilder content: @escaping (Data.Element) -> Content
  ) {
    self.data = data
    keyPath = id
    self.content = content
  }

  /// Keyed children whose `content` another builder than the views' makes, for a
  /// `ForEach` of rows that are described rather than drawn.
  package init(
    data: Data, keyPath: KeyPath<Data.Element, ID>,
    content: @escaping (Data.Element) -> Content
  ) {
    self.data = data
    self.keyPath = keyPath
    self.content = content
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    for element in data {
      visit(
        _ViewChild(
          slot: .id(AnyHashable(element[keyPath: keyPath])),
          view: content(element),
          environment: environment,
          environmentOverrides: environmentOverrides
        )
      )
    }
  }
}

extension ForEach where Data.Element: Identifiable, ID == Data.Element.ID {
  /// Creates keyed children using each identifiable element's `id`.
  public init(
    _ data: Data,
    @ViewBuilder content: @escaping (Data.Element) -> Content
  ) {
    self.init(data, id: \.id, content: content)
  }
}

extension ForEach: _KeyedViewList {
  package static var _keyType: Any.Type { ID.self }

  package static var _elementCount: _HeldCount {
    TesseraCore._heldCount(of: Content.self)
  }

  package var _count: Int { data.count }

  package var _isEmpty: Bool { data.isEmpty }

  package static func _holdsKeyedViews(
    passing passed: inout Set<ObjectIdentifier>
  ) -> Bool {
    true
  }

  package func _key(at offset: Int) -> AnyHashable {
    AnyHashable(element(at: offset)[keyPath: keyPath])
  }

  package func _offset(ofKey key: AnyHashable, near hint: Int) -> Int? {
    guard let key = key.base as? ID, !data.isEmpty else {
      return nil
    }
    let count = data.count
    var after = data.index(data.startIndex, offsetBy: min(max(hint, 0), count - 1))
    var before = after
    while true {
      if after != data.endIndex {
        if data[after][keyPath: keyPath] == key {
          return data.distance(from: data.startIndex, to: after)
        }
        data.formIndex(after: &after)
      }
      if before != data.startIndex {
        data.formIndex(before: &before)
        if data[before][keyPath: keyPath] == key {
          return data.distance(from: data.startIndex, to: before)
        }
      } else if after == data.endIndex {
        return nil
      }
    }
  }

  package func _element(at offset: Int) -> any View {
    content(element(at: offset))
  }

  private func element(at offset: Int) -> Data.Element {
    data[data.index(data.startIndex, offsetBy: offset)]
  }
}
