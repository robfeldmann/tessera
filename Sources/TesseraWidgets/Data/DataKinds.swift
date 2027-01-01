import TesseraCore

/// The kinds of the reference's Data page.
package enum DataKinds: KindPageIndex {
  package static var kinds: [any KindView.Type] {
    [
      KeyValueView.self,
      Stats.self,
      TableControl.self,
      TreeControl.self,
      JSON.self,
      Badge.self,
      KeyCaps.self,
      Icon.self,
      Avatar.self,
      Avatars.self,
      Image<EmptyView>.self,
      CarouselControl<EmptyView>.self,
      Attachment.self,
    ]
  }
}
