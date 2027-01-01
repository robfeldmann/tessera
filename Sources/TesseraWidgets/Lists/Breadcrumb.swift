@_spi(Kinds) import TesseraCore

/// The path to where the user is, the current place last.
///
/// ```swift
/// Breadcrumb([
///   BreadcrumbItem("Zoo", value: Place.zoo),
///   BreadcrumbItem("Aviary", value: .aviary),
///   BreadcrumbItem("Barn owl", value: .owl),
/// ])
/// .onSelect { place in model.go(to: place) }
/// ```
///
/// Choosing a crumb other than the last reports its value to ``onSelect(_:)``. Going there,
/// and giving the trail its shorter path, is the program's part.
///
/// A trail with a parent and an ``onSelect(_:)`` is one stop of the Tab order. In it, Left and Right (or `h` and
/// `l`) move over the parents and the fold, and Enter or Space does what a click does there.
/// The first stop is the nearest parent. A key with nowhere to go is left to the views
/// around.
///
/// A trail with no room for every crumb folds the ones in the middle behind a mark, and a
/// press on the mark opens a menu of them. ``max(_:)`` folds them sooner. The menu is drawn
/// over the page and takes no room in the layout. ``TesseraCore/View/breadcrumbStyle(_:)``
/// sets how the trail looks; a ``BreadcrumbStyle/path`` trail shows the mark and opens no
/// menu.
///
/// Without ``onSelect(_:)`` a trail only says where the person is: it takes no focus, key
/// or press, and its fold does not open.
///
/// A focused trail walked up to its first crumb keeps the focus and shows it there, taking
/// no key. Once focus moves on, it is no stop of the Tab order.
///
/// Inside `disabled()` a trail takes no focus, key or press. It is not drawn dimmed.
public struct Breadcrumb<Value: Hashable>: View {
  private let items: [BreadcrumbItem<Value>]
  private var crumbs: Int?
  private var openFlag: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  private var activeID: String?
  private var selectAction: ((Value) -> Void)?

  public var body: some View {
    let trail = identified()
    var control = BreadcrumbControl(trail).max(crumbs).active(activeID)
    if let openFlag {
      control = control.open(openFlag)
    }
    guard let selectAction else {
      return control
    }
    return control.onSelect { [items] id in
      if let index = trail.firstIndex(where: { $0.id == id }) {
        selectAction(items[index].value)
      }
    }
  }

  /// A trail of `items`, root first, the last the current place.
  public init(_ items: [BreadcrumbItem<Value>]) {
    self.items = items
  }

  /// This trail showing at most `crumbs` crumbs, the first and the last `crumbs - 1`, with
  /// the ones between folded into a menu. The least it folds to is 2, the first and the
  /// last, so 1 reads as 2. Without it, or at `0`, a trail folds only what it has no room
  /// for.
  public func max(_ crumbs: Int?) -> Self {
    setting(\.crumbs, crumbs)
  }

  /// This trail with the menu of its folded crumbs open when `open` is true.
  @_spi(Kinds) public func open(_ open: Bool = true) -> Self {
    setting(\.openFlag, open)
  }

  /// This trail with the row whose id is `active` highlighted in the open menu.
  @_spi(Kinds) public func active(_ active: String?) -> Self {
    setting(\.activeID, active)
  }

  /// This trail calling `perform` with a crumb's value when a person chooses it: a click on
  /// a parent crumb, Enter on it, or a row of the open fold.
  public func onSelect(_ perform: @escaping (_ value: Value) -> Void) -> Self {
    setting(\.selectAction, perform)
  }

  /// The crumbs under the ids they are sent as, no two the same, so the keys reach each
  /// and a choice names one: a crumb whose name another has taken is numbered after it.
  func identified() -> [BreadcrumbCrumb] {
    // The names the values give are claimed first, so a crumb named only by its label is
    // the one numbered when both ask for a name.
    var order = items.indices.filter { items[$0].given != nil }
    order += items.indices.filter { items[$0].given == nil }
    var texts = PickerTexts()
    let claimed = texts.claim(
      order.map { items[$0].given?.text ?? items[$0].label ?? "" })
    var ids = [BreadcrumbID](repeating: .number(0), count: items.count)
    for (index, text) in zip(order, claimed) {
      let given = items[index].given
      ids[index] = given.flatMap { $0.text == text ? $0 : nil } ?? .string(text)
    }
    return zip(items, ids).map { item, id in item.crumb(id) }
  }

  private func setting<Setting>(
    _ keyPath: WritableKeyPath<Self, Setting>, _ value: Setting
  ) -> Self {
    var copy = self
    copy[keyPath: keyPath] = value
    return copy
  }
}

/// A crumb of a ``Breadcrumb``: a place on the path.
///
/// A terminal that draws its own controls is sent a name for each crumb and answers with
/// it: a value that is a `String` or an `Int`, else a `String` raw value, else the label.
/// Two crumbs with one name are told apart by a number after it, and each still shows its
/// label.
public struct BreadcrumbItem<Value: Hashable> {
  let value: Value
  /// The label, `nil` to show the id.
  let label: String?
  /// The id the value names, `nil` when only the label can name the crumb.
  let given: BreadcrumbID?
  private var iconName: IconName?
  private var link: String?

  /// The crumb for `value`, shown as `label`.
  public init(_ label: String, value: Value) {
    self.label = label
    self.value = value
    given =
      value as? BreadcrumbID ?? (value as? Int).map(BreadcrumbID.number)
      ?? (value as? String ?? (value as? any RawRepresentable)?.rawValue as? String)
      .map(BreadcrumbID.string)
  }

  /// A crumb as a recording writes one: `id` is its value, and it shows `label`, or `id`
  /// when `nil`.
  @_spi(Kinds) public init(
    _ label: String?, id: BreadcrumbID, icon: IconName? = nil, href: String? = nil
  ) where Value == BreadcrumbID {
    self.label = label
    value = id
    given = id
    iconName = icon
    link = href
  }

  /// This crumb with `icon` before its label, which the chevron look shows.
  public func icon(_ icon: IconName) -> Self {
    var copy = self
    copy.iconName = icon
    return copy
  }

  /// This crumb with a link a modified click opens.
  @_spi(Kinds) public func href(_ href: String) -> Self {
    var copy = self
    copy.link = href
    return copy
  }

  /// The crumb as the trail draws and sends it, under `id`.
  func crumb(_ id: BreadcrumbID) -> BreadcrumbCrumb {
    // A crumb with no label of its own shows the id its value gave, not the number after it.
    let shown = label ?? given.flatMap { $0 == id ? nil : $0.text }
    return BreadcrumbCrumb(id: id, label: shown, icon: iconName, href: link)
  }
}

extension BreadcrumbItem: Sendable where Value: Sendable {}
