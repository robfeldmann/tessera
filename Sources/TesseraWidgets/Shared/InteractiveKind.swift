import TesseraCore

/// A kind a person drives from the keyboard: it may take focus, and it declares the keys it
/// handles.
///
/// A kind states the two once, here, and the graph does the rest: it puts a kind that
/// ``takesFocus`` in the focus order, routes a key to it while it is focused, holds the
/// focused view, or declares the key, and hands the declared described event to the kind's
/// `receive`, the one place the kind changes state. A kind whose `disabled` prop holds a
/// value takes no focus and declares no keys, so it is inert to the keyboard; a hidden kind
/// is left out by the graph.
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
package protocol InteractiveKind: KindView {
  /// Whether the kind takes focus while it is enabled; `false` unless the kind says so.
  var takesFocus: Bool { get }

  /// The keys the kind handles while it is enabled, each with its key legend label and the
  /// described event it sends, built from the kind's current value.
  var keys: [KeyDeclaration] { get }
}

extension InteractiveKind {
  /// A kind that takes no focus.
  package var takesFocus: Bool {
    false
  }

  /// A kind that declares no keys.
  package var keys: [KeyDeclaration] {
    []
  }

  /// Whether the kind's `disabled` prop holds a value.
  package var isDisabled: Bool {
    Self.props.first { $0.name == "disabled" }.flatMap { $0.value(self) } != nil
  }

  /// Whether the kind takes focus now: it says so and is enabled.
  package var isFocusable: Bool {
    takesFocus && !isDisabled
  }

  /// The kind's keys while it is enabled, and none while it is disabled.
  package var declaredKeys: [KeyDeclaration] {
    isDisabled ? [] : keys
  }
}
