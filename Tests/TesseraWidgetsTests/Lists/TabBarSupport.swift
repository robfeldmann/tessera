import TesseraCore

@_spi(Kinds) @testable import TesseraWidgets

/// What a tab bar of `items` is made of.
func tabBarContents(
  _ items: [TabBarItem<String>], selection: String?, open: String? = nil,
  look: TabBarStyle.Look = .automatic, keys: TabBarKeys = .digits
) -> TabBarContents {
  TabBarContents(
    entries: items.map(\.described), selection: selection, open: open, look: look,
    keys: keys)
}

/// The control a tab bar of `items` is, whose program reads the choice.
func tabBarControl(
  _ items: [TabBarItem<String>], selection: String?, open: String? = nil,
  look: TabBarStyle.Look = .automatic, keys: TabBarKeys = .digits
) -> TabBarControl {
  TabBarControl(
    tabBarContents(items, selection: selection, open: open, look: look, keys: keys),
    identities: []
  ) { _ in }
}
