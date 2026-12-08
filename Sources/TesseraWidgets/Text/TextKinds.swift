/// The kinds of the reference's Text page.
package enum TextKinds: KindPageIndex {
  package static var kinds: [any KindView.Type] {
    [
      Text.self,
      Md.self,
      Code.self,
      Diff.self,
      Ansi.self,
      Rows.self,
      Math.self,
    ]
  }
}
