import TesseraCore

/// When the keys a program declares on a view are on offer.
public enum KeyBindingScope: Equatable, Sendable {
  /// Whenever the view is on screen, whatever has focus.
  ///
  /// ```swift
  /// Dashboard()
  ///   .keyBinding("q", label: "quit", priority: 4, when: .always) { running = false }
  /// ```
  case always

  /// Only while the view holds the focused view, or is it.
  ///
  /// A view with nothing focusable in it never has the key on offer, and while no view has
  /// focus nobody holds it.
  ///
  /// ```swift
  /// LogPane()
  ///   .keyBinding("c", label: "clear", when: .focused) { log.removeAll() }
  /// ```
  case focused
}

extension View {
  /// This view declaring a key of the program's own: while it is on offer, the key runs
  /// `action`, and the ``KeyLegend`` lists it as `label`.
  ///
  /// A program writes the keys it handles itself, such as `q` to quit, on a view, usually
  /// the root, the way a kind declares its own: they join the keys the legend reads, so the
  /// legend shows what the key does, the `legend-keys-handled` check holds them to it, and
  /// they drop with the rest as the row narrows. The key and `action` are one declaration,
  /// so a key the legend lists is always one that runs.
  ///
  /// Every other view is offered a key first. A kind's or a button's key beats a program's
  /// key of the same key while that view is offered it, and the legend then lists only
  /// the kind's; a text field takes the characters typed into it before any program key. An
  /// open menu or any view that captures input takes every key, so a program's key does not
  /// run while one is open and the legend does not list it. Several views that declare
  /// the same key are offered it innermost first when they hold the focused view, then in
  /// document order.
  ///
  /// `first` and `more` name one key or a chord, as `Button`'s `keyboardShortcut`
  /// does: a single character such as `"q"`, a key's name such as `"enter"`, `"esc"` or
  /// `"f10"`, with the modifiers first in a chord, as in `"cmd", "s"`. A key the terminal
  /// has no name for, or an empty name, is never on offer.
  ///
  /// ```swift
  /// VStack {
  ///   Content()
  ///   KeyLegend()
  /// }
  /// .keyBinding("q", label: "quit", priority: 4) { running = false }
  /// .keyBinding("r", label: "refresh", priority: 1, when: .focused) { reload() }
  /// ```
  ///
  /// - Parameters:
  ///   - first: The key, or the first key of a chord.
  ///   - more: The rest of a chord.
  ///   - label: What the key does, as the legend shows it: `quit`, `refresh`.
  ///   - priority: How long the legend keeps the key as its row narrows: the larger value
  ///     is kept longer and keys of equal priority drop together. The kinds' keys use one
  ///     small scale, `move` at 5, `view` and `quit` at 4, `page`, `menus` and `pane` at 3,
  ///     the rest at 2 or 1; 0, the default, drops first.
  ///   - scope: When the key is on offer: ``KeyBindingScope/always`` by default.
  ///   - isEnabled: Whether the key is on offer at all. A key that is not is not listed and
  ///     goes on to the program's own handling of input as any key no view takes does.
  ///   - action: What the key does. It runs once for each press of the key that is taken.
  public func keyBinding(
    _ first: String, _ more: String..., label: String, priority: Double = 0,
    when scope: KeyBindingScope = .always, isEnabled: Bool = true,
    action: @escaping () -> Void
  ) -> some View {
    KeyBindingView(
      content: self, chord: [first] + more, label: label, priority: priority,
      scope: scope,
      isEnabled: isEnabled, action: action)
  }
}

/// The view that declares a program's key around the view it was written on.
///
/// It is a structural view with one child, so layout, drawing and the described tree look
/// through it as they do through an identity modifier; only routing and the key legend see
/// its key.
struct KeyBindingView<Content: View>: _ProgramKeyView, _StructuralView {
  typealias Body = Never

  /// The event the key sends to ``receive(_:)``.
  static var press: DescribedEvent {
    DescribedEvent(name: "keyBinding")
  }

  var content: Content
  var chord: [String]
  var label: String
  var priority: Double
  var scope: KeyBindingScope
  var isEnabled: Bool
  var action: () -> Void

  var isFocusScoped: Bool {
    scope == .focused
  }

  var programKeys: [KeyDeclaration] {
    guard isEnabled, let pattern = KeyPattern(chord: chord) else {
      return []
    }
    return [KeyDeclaration(pattern, label: label, event: Self.press, priority: priority)]
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard event == Self.press else {
      return .ignored
    }
    action()
    return .handled
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    visit(
      _ViewChild(
        slot: .body, view: content, environment: environment,
        environmentOverrides: environmentOverrides))
  }
}
