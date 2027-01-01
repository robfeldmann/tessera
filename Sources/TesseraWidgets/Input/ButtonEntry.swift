import TesseraCore
import TesseraTerminalInput

/// A button a container holds, with the tooltip it is given, as the container sees it to
/// declare its key.
///
/// A container that can leave a button out of its drawing, a button group that drops a
/// child or a strip that drops a segment, stays visible and so declares the keys of every
/// button it holds, each as a press of the button's place among them. The key of a button
/// the container still draws is declared by the button as well and the key legend leaves
/// the container's out; the key of one it dropped is declared by the container alone, and
/// the legend lists it.
///
/// A ``Menu`` is one entry for each of its rows with a key, which runs the row whether or
/// not the container draws the menu. The legend lists such a key as the menu's own.
struct ButtonEntry {
  var button: Button
  var help: String?
  /// Whether the button's key comes before the container's own keys.
  var claimsKey = false
  /// Whether the entry is a row of a menu rather than a button the container draws.
  var isMenuRow = false
  /// What a key legend lists the key of a menu's row as, `nil` for not at all.
  var legend: MenuRowLegend?

  /// The buttons `content` holds, in order, looking through the modifiers around each and
  /// into every view that holds more views, a segment among them.
  static func entries<Content: View>(in content: Content) -> [Self] {
    var found: [Self] = []
    _visitLayoutChildren(content, in: EnvironmentValues(), environmentOverrides: []) {
      collect($0.view, help: nil, into: &found)
    }
    return found
  }

  private static func collect(_ view: any View, help: String?, into found: inout [Self]) {
    let help = view.modifierProps.help ?? help
    let start = found.count
    if let button = view as? Button {
      found.append(Self(button: button, help: help))
    } else if let menu = view as? Menu {
      found += menu.keyedRows.map {
        Self(button: $0.button, isMenuRow: true, legend: $0.legend)
      }
    } else if let structural = view as? any _StructuralView {
      structural._visitChildren(in: EnvironmentValues(), environmentOverrides: []) {
        collect($0.view, help: help, into: &found)
      }
    } else if let host = view as? any ButtonHosting {
      host._visitHostedChildren { collect($0, help: help, into: &found) }
    }
    // The container is not inert, so the buttons of an inert view it holds say so here.
    if let inert = view as? any _InertView, inert.isInert {
      for index in start..<found.count {
        if inert.ownsKeys {
          found[index].button.disabled = found[index].button.disabled ?? .yes
        } else {
          found[index].button.bindsKey = false
        }
      }
    }
  }

  /// The key of each of `entries` that is enabled, as a press of the button's place.
  static func keyBindings(of entries: [Self]) -> [KeyDeclaration] {
    entries.enumerated().compactMap { index, entry in
      entry.button.keyBindings(help: entry.help, charset: .unicode).first.map {
        var declaration = KeyDeclaration(
          $0.key, label: $0.label,
          event: DescribedEvent(name: Button.click.name, value: .integer(index)),
          isListed: $0.isListed)
        if entry.isMenuRow {
          declaration.list(as: entry.legend)
        }
        return declaration
      }
    }
  }

  /// The key of each of `entries`, enabled or not.
  static func ownedKeys(of entries: [Self]) -> [KeyPattern] {
    entries.flatMap(\.button.ownedKeys)
  }

  /// The keys of the container, `own`, and those of its buttons: a button that claims its
  /// key takes it from the container, enabled or not, and any other gives way.
  static func keys(_ own: [KeyDeclaration], and entries: [Self]) -> [KeyDeclaration] {
    guard !entries.isEmpty else {
      return own
    }
    let claimed = ownedKeys(of: entries.filter(\.claimsKey))
    let kept = own.filter { !claimed.contains($0.key) }
    let taken = kept.map(\.key)
    return kept + keyBindings(of: entries).filter { !taken.contains($0.key) }
  }

  /// The press of the button that claims the key of `input`: the first that is enabled, as
  /// with the buttons of a page. When each of them is disabled the press is of the first,
  /// which answers it with nothing, and the key is then the program's and not the
  /// container's.
  static func claim(on input: InputEvent, among entries: [Self]) -> DescribedEvent? {
    guard case .key(let key) = input else {
      return nil
    }
    var disabled: Int?
    for (index, entry) in entries.enumerated()
    where entry.claimsKey && entry.button.ownedKeys.contains(where: { $0.matches(key) }) {
      if entry.button.disabled == nil {
        return DescribedEvent(name: Button.click.name, value: .integer(index))
      }
      disabled = disabled ?? index
    }
    return disabled.map { DescribedEvent(name: Button.click.name, value: .integer($0)) }
  }

  /// A press of the button `event` names among `entries`.
  static func press(_ event: DescribedEvent, in entries: [Self])
    -> EventDisposition
  {
    guard event.name == Button.click.name, case .integer(let index)? = event.value,
      entries.indices.contains(index)
    else {
      return .ignored
    }
    return entries[index].button.receive(Button.click)
  }
}

/// A view whose own content may hold buttons the container around it should find, as a
/// segment's children do.
protocol ButtonHosting: View {
  /// Visits the views the host's content holds.
  func _visitHostedChildren(_ visit: (any View) -> Void)
}

/// Visits the views `content` holds, one for each of its children.
///
/// A kind that holds its children in a `content` and draws them through a body that needs
/// the graph's environment hosts its buttons by visiting that content, as the body is not
/// evaluated outside the graph.
func visitHosted<Content: View>(_ content: Content, _ visit: (any View) -> Void) {
  _visitLayoutChildren(content, in: EnvironmentValues(), environmentOverrides: []) {
    visit($0.view)
  }
}
