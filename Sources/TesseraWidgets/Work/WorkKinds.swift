import TesseraCore

/// The kinds of the reference's Work page.
package enum WorkKinds: KindPageIndex {
  package static var kinds: [any KindView.Type] {
    [
      Stacktrace.self,
      Checklist.self,
      Message<EmptyView, EmptyView>.self,
      Questions<EmptyView>.self,
    ]
  }
}
