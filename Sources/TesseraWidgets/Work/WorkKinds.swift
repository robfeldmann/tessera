import TesseraCore

/// The kinds of the reference's Work page.
package enum WorkKinds: KindPageIndex {
  package static var kinds: [any KindView.Type] {
    [
      Tool<EmptyView>.self,
      Agent<EmptyView>.self,
      Trace<EmptyView>.self,
      Stacktrace.self,
      Checklist.self,
      Message<EmptyView, EmptyView>.self,
      Suggestions.self,
      Questions<EmptyView>.self,
      Block<EmptyView>.self,
      Prefs<EmptyView>.self,
    ]
  }
}
