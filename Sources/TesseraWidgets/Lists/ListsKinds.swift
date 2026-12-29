import TesseraCore

/// The kinds of the reference's Lists page.
package enum ListsKinds: KindPageIndex {
  package static var kinds: [any KindView.Type] {
    [
      List<EmptyView>.self, Item.self, Menu.self, Menubar.self,
      TabBarControl<TabsElement>.self,
      TabBarControl<NavElement>.self, Breadcrumb.self, Pager.self,
      PickerSheet<EmptyView>.self,
    ]
  }
}
