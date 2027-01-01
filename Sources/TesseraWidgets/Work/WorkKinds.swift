import TesseraCore

/// The kinds of the reference's Work page.
package enum WorkKinds: KindPageIndex {
  package static var kinds: [any KindView.Type] {
    [
      Stacktrace.self,
      ChecklistControl.self,
      Message<EmptyView, EmptyView>.self,
      QuestionsControl<EmptyView>.self,
    ]
  }
}
