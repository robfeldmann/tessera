import TesseraCore

/// A kind a person drives from the keyboard and the pointer: it may take focus, it declares
/// the keys it handles, and it says which pointer input it wants.
///
/// A kind states these once, here, and the graph does the rest: it puts a kind that
/// ``takesFocus`` in the focus order, routes a key to it while it is focused, holds the
/// focused view, or declares the key, and hands the declared described event to the kind's
/// `receive`, the one place the kind changes state. A kind whose `disabled` prop holds a
/// value takes no focus, declares no keys, and wants no pointer input, so it is inert; a
/// hidden kind is left out by the graph.
///
/// For the pointer, a kind lists the input it wants in ``pointerEvents`` and turns each
/// pointer event into a described event in `describedEvent(for:)`, from the position the
/// event carries relative to the kind's top-left cell, so a click on a row and the key that
/// selects it send the same event to `receive`. A press on a kind that takes focus focuses
/// it first.
///
/// Fields, lists and panes take focus. A button does not: it declares the key that
/// presses it, and the key legend shows that key. A kind draws its focused form by reading
/// `isFocused` from the environment in its body:
///
/// ```swift
/// EnvironmentReader { environment in
///   Glyphs(rows, focused: environment.isFocused)
/// }
/// ```
///
/// A kind that holds state of its own, such as a cursor or the rows it opened, also
/// conforms to `StatefulView`: the graph keeps that state for the kind's node, its body,
/// keys and described events read it as `viewState`, and `receive(_:state:)` changes it.
package protocol InteractiveKind: KindView {
  /// Whether the kind takes focus while it is enabled; `false` unless the kind says so.
  var takesFocus: Bool { get }

  /// Whether the kind is inert: its `disabled` prop holds a value. Looked up among the
  /// kind's props unless the kind says so itself.
  var isDisabled: Bool { get }

  /// The keys the kind handles while it is enabled, each with its key legend label and the
  /// described event it sends, built from the kind's current value.
  var keyBindings: [KeyDeclaration] { get }

  /// The pointer input the kind wants while it is enabled; none unless the kind says so.
  var pointerEvents: PointerInterest { get }

  /// Whether the kind takes every key and paste while it is enabled and visible, as an open
  /// menu does, built from the kind's current value; `false` unless the kind says so. The
  /// input captured is every key and every paste, so the name stands for both.
  var capturesKeys: Bool { get }
}

extension InteractiveKind {
  /// A kind that takes no focus.
  package var takesFocus: Bool {
    false
  }

  /// A kind that declares no keys.
  package var keyBindings: [KeyDeclaration] {
    []
  }

  /// A kind that wants no pointer input.
  package var pointerEvents: PointerInterest {
    []
  }

  /// A kind that captures no keys.
  package var capturesKeys: Bool {
    false
  }

  /// Whether the kind's `disabled` prop holds a value.
  package var isDisabled: Bool {
    Self.props.first { $0.name == "disabled" }.flatMap { $0.value(self) } != nil
  }

  /// Whether the kind takes focus now: it says so and is enabled.
  package var isFocusable: Bool {
    takesFocus && !isDisabled
  }

  /// Whether the kind takes focus or presses, or would were it enabled. A kind that states
  /// ``isFocusable`` or ``pointerInterest`` itself is asked those.
  package var isControl: Bool {
    isDisabled || isFocusable || pointerInterest.contains(.presses)
  }

  /// The kind's keys while it is enabled, and none while it is disabled.
  package var declaredKeys: [KeyDeclaration] {
    isDisabled ? [] : keyBindings
  }

  /// The kind's keys, disabled or not.
  package var ownedKeys: [KeyPattern] {
    keyBindings.map(\.key)
  }

  /// Whether the kind captures input now: it says so and is enabled.
  package var capturesInput: Bool {
    capturesKeys && !isDisabled
  }

  /// The pointer input the kind wants while it is enabled, and none while it is disabled.
  package var pointerInterest: PointerInterest {
    isDisabled ? [] : pointerEvents
  }
}
