import TesseraCore

/// A button a container holds, with the tooltip it is given, as the container sees it to
/// declare its key.
///
/// A container that can leave a button out of its drawing, a button group that drops a
/// child or a strip that drops a segment, stays visible and so declares the keys of every
/// button it holds, each as a press of the button's place among them. The key of a button
/// the container still draws is declared by the button as well and the key legend leaves
/// the container's out; the key of one it dropped is declared by the container alone, and
/// the legend lists it.
struct ButtonEntry {
  var button: Button
  var help: String?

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
        KeyDeclaration(
          $0.key, label: $0.label,
          event: DescribedEvent(name: Button.click.name, value: .integer(index)),
          isListed: $0.isListed)
      }
    }
  }

  /// The key of each of `entries`, enabled or not.
  static func ownedKeys(of entries: [Self]) -> [KeyPattern] {
    entries.flatMap(\.button.ownedKeys)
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
