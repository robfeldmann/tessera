import TesseraCore

/// The kinds of the reference's Lists page.
package enum ListsKinds: KindPageIndex {
  package static var kinds: [any KindView.Type] {
    [
      List<EmptyView>.self, Item.self, Menu.self, MenuBar.self,
      TabsElement.self,
      NavElement.self, Breadcrumb.self, Pagination.self,
      SearchPanel<EmptyView>.self,
    ]
  }
}
