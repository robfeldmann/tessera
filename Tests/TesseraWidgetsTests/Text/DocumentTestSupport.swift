@_spi(Kinds) import TesseraWidgets

/// The fields a description sets, for tests whose program keeps what it hears itself.
extension DocumentView {
  /// This document, or not, entered into for editing without a binding.
  func editable(_ isEditable: Bool = true) -> Self {
    var copy = self
    copy.isEditable = isEditable
    return copy
  }

  /// This document, or not, with comments to write and to delete.
  func commentable(_ isCommentable: Bool = true) -> Self {
    isCommentable
      ? onComment { _, _ in }.onDeleteComment { _ in }
      : onComment(nil).onDeleteComment(nil)
  }
}
