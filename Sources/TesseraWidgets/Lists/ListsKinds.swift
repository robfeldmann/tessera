import TesseraCore

/// The kinds of the reference's Lists page.
package enum ListsKinds: KindPageIndex {
  package static var kinds: [any KindView.Type] {
    [
      List<String, EmptyView>.self, Item.self, Menu.self, MenuBar.self,
      TabsElement.self,
      NavElement.self, BreadcrumbControl.self, PaginationControl.self,
      SearchPanelControl<EmptyView>.self,
    ]
  }
}
