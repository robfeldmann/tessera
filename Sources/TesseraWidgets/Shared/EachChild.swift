import TesseraCore

/// The place of a view inside a list among a container's children.
private struct NestedChildSlot: Hashable {
  var outer: _ViewSlot
  var inner: _ViewSlot
}

/// Visits the views `content` holds, one for each of them that a list among them holds, so
/// that a `ForEach` is as many children as it has elements.
func visitEachChild<Content: View>(
  of content: Content, in environment: EnvironmentValues,
  environmentOverrides: [EnvironmentOverride], _ visit: (_ViewChild) -> Void
) {
  func emit(_ child: _ViewChild, slot: _ViewSlot) {
    guard let list = child.view as? any _ViewList else {
      visit(
        _ViewChild(
          slot: slot, view: child.view, environment: child.environment,
          environmentOverrides: child.environmentOverrides))
      return
    }
    list._visitChildren(
      in: child.environment, environmentOverrides: child.environmentOverrides
    ) { inner in
      emit(
        inner, slot: .id(AnyHashable(NestedChildSlot(outer: slot, inner: inner.slot))))
    }
  }
  _visitLayoutChildren(
    content, in: environment, environmentOverrides: environmentOverrides
  ) { child in
    emit(child, slot: child.slot)
  }
}
