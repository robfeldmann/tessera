import TesseraCore

/// The kinds of the reference's Layout page.
package enum LayoutKinds: KindPageIndex {
  package static var kinds: [any KindView.Type] {
    [
      Col<EmptyView>.self,
      Row<EmptyView>.self,
      Card<EmptyView, EmptyView, EmptyView>.self,
      Section<EmptyView, EmptyView>.self,
      SplitView<EmptyView>.self,
      ScrollView<EmptyView>.self,
      Empty<EmptyView>.self,
      Rule<EmptyView>.self,
      SpacerView.self,
    ]
  }
}
