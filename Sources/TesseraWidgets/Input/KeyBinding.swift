import TesseraCore

/// When the keys a program declares on a view are on offer.
public enum KeyBindingScope: Equatable, Sendable {
  /// Whenever the view is on screen, whatever has focus.
  ///
  /// ```swift
  /// Report()
  ///   .keyBinding("q", label: "quit", priority: .high, when: .always) { running = false }
  /// ```
  case always

  /// Only while the view holds the focused view, or is it.
  ///
  /// A view with nothing focusable in it never has the key on offer.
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
  /// so the legend lists a program's key only when `action` takes it.
  ///
  /// Every other view is offered a key first. A kind's or a button's key beats a program's
  /// key of the same key, whether or not that view has focus, and the legend then does not
  /// list the program's; a button's key, a busy button's included, never runs `action`.
  /// Tab and Shift-Tab move focus while any view takes it, and a key the focused view or a
  /// view that holds it takes as typed text, such as a character typed into a field, goes to
  /// that view: neither is ever a program's key, and the legend does not list one. An open
  /// menu or any view that captures input takes every key but Ctrl-C, which stays the
  /// terminal's, so `action` does not run while one is open and the legend does not list
  /// it. An open ``SearchPanel`` does too, but for the keys written on the panel itself.
  ///
  /// The keys the focused view holds are offered first, the innermost view first, then the
  /// rest, each view's keys before those of the views around it and views side by side in
  /// document order; a key two views declare is offered to the first and listed once. A
  /// view with no room on screen offers no key. A key with the same label as one a kind
  /// declares on the same view joins the kind's entry, at the kind's priority.
  ///
  /// The legend can leave a key out but never list one that does nothing: a focused view
  /// that takes a key as an event and ignores it in its handler hides the program's key
  /// from the legend, though the key still runs `action`.
  ///
  /// `first` and `more` name one key or a chord, as the `keyboardShortcut` of a button does.
  /// A key is a single character such as `"q"`, or one of `"enter"`, `"esc"`, `"tab"`,
  /// `"space"`, `"backspace"`, `"delete"`, `"up"`, `"down"`, `"left"`, `"right"`, `"home"`,
  /// `"end"`, `"pageup"`, `"pagedown"`, and `"f1"` and on. A chord has its modifiers first,
  /// of `"ctrl"`, `"alt"`, `"shift"` and `"cmd"`, as in `"cmd", "s"`. A key the terminal has
  /// no name for, or an empty name, is never on offer.
  ///
  /// In a chord with `ctrl`, `alt` or `cmd`, a letter is taken with Shift only when the
  /// chord names Shift or the capital: `"ctrl", "z"` is not `"ctrl", "shift", "z"`. A
  /// terminal without the kitty keyboard protocol sends those two alike, so bind
  /// `"ctrl", "_"` as well where a chord with Shift must work there; under the same label
  /// as another listed key of the same view, the legend leaves it out. `"ctrl", "_"` also
  /// takes Ctrl with `-`, which such a terminal sends alike, unless a view declares
  /// `"ctrl", "-"`.
  ///
  /// Ctrl-Z pauses a program that runs in a terminal of its own, unless a view declares it.
  /// A binding for it owns the key as long as the view is on screen, also while it is
  /// disabled, while the view it is scoped to has no focus, and while a dialog is open over
  /// it: there the key does nothing.
  ///
  /// ```swift
  /// VStack {
  ///   Report()
  ///   KeyLegend()
  /// }
  /// .keyBinding("q", label: "quit", priority: .high) { running = false }
  /// .keyBinding("r", label: "refresh", priority: 510, when: .focused) { reload() }
  /// ```
  ///
  /// - Parameters:
  ///   - first: The key, or the first key of a chord.
  ///   - more: The rest of a chord.
  ///   - label: What the key does, as the legend shows it: `quit`, `refresh`. The
  ///     legend leaves out a key with an empty label, for one your page shows itself.
  ///   - priority: How long the legend keeps the key as its row narrows: the larger value
  ///     is kept longer and keys of equal priority drop together.
  ///     `KeyLegendPriority` has the scale and the values of the keys of
  ///     Tessera's views.
  ///   - scope: When the key is on offer: ``KeyBindingScope/always`` by default.
  ///   - isEnabled: Whether the key is on offer at all. A key that is not is not listed and
  ///     goes on to the program's own handling of input as any key no view takes does, but
  ///     a disabled Ctrl-Z still does not pause the program.
  ///   - action: What the key does. It runs once for each press of the key that is taken.
  public func keyBinding(
    _ first: String, _ more: String..., label: String,
    priority: KeyLegendPriority = .standard,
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

  /// The event the key sends to ``receive(_:)``: the key's label is its value, or the
  /// key without one, so a trace tells the keys of one view apart.
  var press: DescribedEvent {
    DescribedEvent(
      name: "keyBinding",
      value: .string(label.isEmpty ? chord.joined(separator: "+") : label))
  }

  var content: Content
  var chord: [String]
  var label: String
  var priority: KeyLegendPriority
  var scope: KeyBindingScope
  var isEnabled: Bool
  /// Whether the key acts once a press and not again as it repeats.
  var actsOnce = false
  var action: () -> Void

  var isFocusScoped: Bool {
    scope == .focused
  }

  var programKeys: [KeyDeclaration] {
    guard isEnabled, let pattern = KeyPattern(chord: chord) else {
      return []
    }
    return [
      KeyDeclaration(
        pattern, label: label, event: press, priority: priority,
        isListed: !label.isEmpty, actsOnce: actsOnce)
    ]
  }

  var ownedKeys: [KeyPattern] {
    KeyPattern(chord: chord).map { [$0] } ?? []
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard event == press else {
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

extension KeyBindingView: _SpreadableView {
  package static var _heldType: _HeldType { .type(Content.self) }

  package func _held(in environment: EnvironmentValues) -> (any View)? {
    content
  }

  package func _spread(over row: some View) -> any View {
    KeyBindingView<_>(
      content: row, chord: chord, label: label, priority: priority, scope: scope,
      isEnabled: isEnabled, actsOnce: actsOnce, action: action)
  }
}
