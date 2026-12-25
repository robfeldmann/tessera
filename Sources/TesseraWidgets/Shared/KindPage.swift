/// A page of the Tern element reference, which groups the kinds this module holds.
///
/// Each page's kinds live in `Sources/TesseraWidgets/<Page>/`, listed by an enum named
/// `<Page>Kinds` that conforms to ``KindPageIndex``. A page is found by that name at run time,
/// so a page with no kinds yet reads as missing instead of failing to compile.
package enum KindPage: String, CaseIterable, Sendable {
  case chrome = "Chrome"
  case data = "Data"
  case el = "El"
  case input = "Input"
  case layout = "Layout"
  case lists = "Lists"
  case motion = "Motion"
  case text = "Text"
  case work = "Work"

  /// The name of the enum that lists this page's kinds, such as `LayoutKinds`.
  package var indexName: String {
    "\(rawValue)Kinds"
  }

  /// The enum that lists this page's kinds, or `nil` while the page has none.
  package var index: (any KindPageIndex.Type)? {
    let module = "TesseraWidgets"
    let mangled = "\(module.utf8.count)\(module)\(indexName.utf8.count)\(indexName)O"
    return _typeByName(mangled) as? any KindPageIndex.Type
  }
}

/// The list of one reference page's kinds.
package protocol KindPageIndex {
  /// The page's kinds that this module holds, in the order the reference lists them.
  static var kinds: [any KindView.Type] { get }
}
