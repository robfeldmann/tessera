import TesseraCore

/// The kinds of the reference's Data page.
package enum DataKinds: KindPageIndex {
  package static var kinds: [any KindView.Type] {
    [
      KV.self,
      Stats.self,
      Table.self,
      Tree.self,
      JSON.self,
      Badge.self,
      Kbd.self,
      Icon.self,
      Avatar.self,
      Avatars.self,
      Image<EmptyView>.self,
      Carousel<EmptyView>.self,
      Media.self,
      Attachment.self,
    ]
  }
}
