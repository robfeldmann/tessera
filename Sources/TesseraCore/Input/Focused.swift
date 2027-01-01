/// A view with a name of its own in a value of the program that says where focus is.
///
/// The graph writes the name when focus is in the view and gives the view focus when the
/// program sets the value to the name. Such a view is no described view: layout, drawing
/// and the described tree look through it.
package protocol _FocusNaming: View {
  /// The value that stands for this view.
  var focusName: AnyHashable { get }
  /// The type of the program's value, which tells apart two values that read alike.
  var focusValueType: ObjectIdentifier { get }

  /// What the program's value is now.
  func readFocus() -> AnyHashable?
  /// Sets the program's value to `value`, a value of its type.
  func writeFocus(_ value: AnyHashable?)
}

/// The view that gives what it holds a name in the program's focus value.
struct FocusedView<Content: View, Value: Hashable>: _FocusNaming, _StructuralView {
  typealias Body = Never

  var content: Content
  var focus: Binding<Value?>
  var value: Value

  var focusName: AnyHashable {
    AnyHashable(value)
  }

  var focusValueType: ObjectIdentifier {
    ObjectIdentifier(Value.self)
  }

  func readFocus() -> AnyHashable? {
    guard let name = focus.wrappedValue else {
      return nil
    }
    return AnyHashable(name)
  }

  func writeFocus(_ value: AnyHashable?) {
    focus.wrappedValue = value?.base as? Value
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

extension View {
  /// This view named `value` in `focus`, a value of the program that says where focus is.
  ///
  /// The value works both ways. When focus comes to this view, or to a view in it, Tessera
  /// sets `focus` to `value`; when focus goes to a view that has no name in `focus`, Tessera
  /// sets it to `nil`. When the program sets `focus` to `value`, focus goes to this view, or
  /// to the default field in it: the first that prefers default focus, or else the first
  /// that takes focus. A view scrolled out of sight is scrolled to.
  ///
  /// A form that finds its first problem as it is saved gives that field focus, and one that
  /// checks a field as it is left does so when the value changes:
  ///
  /// ```swift
  /// enum FormField: Hashable { case name, email }
  ///
  /// @Observable final class SignUp {
  ///   var name = ""
  ///   var email = ""
  ///   var focus: FormField? = .name {
  ///     didSet {
  ///       if oldValue == .email, focus != .email { checkEmail() }
  ///     }
  ///   }
  ///
  ///   func save() {
  ///     if name.isEmpty {
  ///       focus = .name
  ///     } else if !email.contains("@") {
  ///       focus = .email
  ///     } else {
  ///       send()
  ///     }
  ///   }
  /// }
  ///
  /// // In a body, where `name` and `email` are bindings to the two texts:
  /// let focus = Binding(get: { signUp.focus }, set: { signUp.focus = $0 })
  /// Input(text: name).focused(focus, equals: .name)
  /// Input(text: email).focused(focus, equals: .email)
  /// Button("Save") { signUp.save() }
  /// ```
  ///
  /// The value is up to date before the next key or click is handled and before anything is
  /// drawn. A move between two views named in one value sets it once, with no `nil` between.
  /// The value the program starts with says where focus starts, before
  /// ``prefersDefaultFocus(_:)`` does.
  ///
  /// ### Setting nil
  ///
  /// While any view on screen takes focus, one has it, so setting `focus` to `nil` takes
  /// focus from no view: Tessera sets the value back to the name of the view that has focus,
  /// or leaves it `nil` when that view has no name. A name that no view on screen has, or
  /// only one that is disabled, inert or hidden, moves nothing either and is set back.
  ///
  /// ### Asking again
  ///
  /// Only a change asks. Setting `focus` to the value it already has does nothing, so a
  /// second Save does not scroll back to a field that still has focus and was scrolled out of
  /// sight. Where that matters, give the field a second name around the first. Tessera
  /// replaces the outer name with the inner one as soon as focus is there, so every Save
  /// changes the value. Both names mean that focus is in the field, so a check made as the
  /// field is left compares the field, not the name:
  ///
  /// ```swift
  /// enum FormFocus: Hashable {
  ///   case field(FormField), problem(FormField)
  ///
  ///   var formField: FormField {
  ///     switch self {
  ///     case .field(let field), .problem(let field): field
  ///     }
  ///   }
  /// }
  ///
  /// Input(text: email)
  ///   .focused(focus, equals: .field(.email))
  ///   .focused(focus, equals: .problem(.email))
  /// // In save():
  /// focus = .problem(.email)
  /// // In the didSet of focus:
  /// if oldValue?.formField == .email, focus?.formField != .email { checkEmail() }
  /// ```
  ///
  /// ### Groups, layers and screens
  ///
  /// The name of a group stands for focus anywhere inside it. Of nested views named in one
  /// value, the innermost that holds focus gives its name.
  ///
  /// A view keeps its name in the value while a layer that opened over it, such as a dialog
  /// or its own list of choices, has focus. A view under such a layer that the program names
  /// is given focus once the layer closes, unless the value changes before. A screen pushed
  /// over the view does take focus from it; coming back gives it focus and its name again.
  ///
  /// ### What to keep in mind
  ///
  /// - The setter of `focus` must take effect before it returns. A setter that keeps another
  ///   value has the last word: when that value names a view, focus goes there.
  /// - What a click runs, as a button or a row does, runs once `focus` says where the click
  ///   moves focus. A name it sets wins, also the one `focus` had before the click, so an
  ///   action gives focus back to the list with `focus = .list`. To remember where focus was
  ///   before a click, keep it as `focus` changes, not in the action.
  /// - The setter can run twice for a click that the view under it does not take, or that
  ///   leaves that view unable to take focus: with its name, then with what `focus` was.
  /// - A view that takes no focus, such as a button or a row inside a list, has no use for a
  ///   name of its own: name the list.
  /// - When a view goes away while `focus` has its name, `focus` is read and set once more
  ///   after the update, and a click before the update reads it too. A value of its own for
  ///   each row, found by index, therefore crashes when the focused row is deleted, or when
  ///   a setter or a task deletes a row. Keep one value for
  ///   the whole list instead, such as `focus: Row.ID?`, and name each row by its `id`.
  /// - Two values of one type, such as those of two forms, are told apart once they have
  ///   differed. Two that start with the same name count as one until one of them changes,
  ///   so start one of them with `nil`.
  /// - A view keeps to one value. Where one form shows one model after another, give the
  ///   form the model's `id`, as in `form(for: model).id(model.id)`, so that focus leaves
  ///   the first model's value before it comes to the next.
  ///
  /// - Parameters:
  ///   - focus: The program's value: the name of the view that has focus, or `nil` when none
  ///     of the views named in it has.
  ///   - value: The name of this view. When two views share a name, the first in document
  ///     order that can take focus is given it.
  public func focused<Value: Hashable>(
    _ focus: Binding<Value?>, equals value: Value
  ) -> some View {
    FocusedView(content: self, focus: focus, value: value)
  }
}

extension FocusedView: _SpreadableView {
  package static var _heldType: _HeldType { .type(Content.self) }

  package func _held(in environment: EnvironmentValues) -> (any View)? {
    content
  }

  package func _spread(over row: some View) -> any View {
    FocusedView<_, Value>(content: row, focus: focus, value: value)
  }
}
