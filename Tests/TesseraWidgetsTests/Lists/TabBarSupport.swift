import TesseraCore

@testable import TesseraWidgets

/// What a tab bar of `items` is made of.
func tabBarContents(
  _ items: [Choice<String>], selection: String?, open: String? = nil,
  look: TabBarStyle.Look = .automatic, keys: TabBarKeys = .digits
) -> TabBarContents {
  TabBarContents(
    entries: items.map { TabBarPlace(OfferedChoice($0)).described },
    selection: selection, open: open, look: look,
    keys: keys)
}

/// The control a tab bar of `items` is, whose program reads the choice.
func tabBarControl(
  _ items: [Choice<String>], selection: String?, open: String? = nil,
  look: TabBarStyle.Look = .automatic, keys: TabBarKeys = .digits
) -> TabBarControl {
  TabBarControl(
    tabBarContents(items, selection: selection, open: open, look: look, keys: keys),
    identities: []
  ) { _ in }
}
