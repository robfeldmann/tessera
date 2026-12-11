import TesseraCore

/// The kinds of the reference's El page.
package enum ElKinds: KindPageIndex {
  package static var kinds: [any KindView.Type] {
    [El<EmptyView>.self]
  }
}
