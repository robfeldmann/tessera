import TesseraCore

/// The kinds of the reference's Chrome page.
package enum ChromeKinds: KindPageIndex {
  package static var kinds: [any KindView.Type] {
    [
      Status<EmptyView>.self,
      StatusItem<EmptyView>.self,
      Toast.self,
      Overlay<EmptyView, EmptyView, EmptyView>.self,
    ]
  }
}
