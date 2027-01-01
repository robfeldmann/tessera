import TesseraCore
@_spi(Kinds) import TesseraWidgets

extension View {
  /// `disabled(_:)` as any view takes it, from around. Written on a control, `disabled(_:)` is
  /// the control's own setting; called from here, where the view's type is not known, it is
  /// the modifier of every view.
  func disabledAround(_ disabled: Bool = true) -> some View {
    self.disabled(disabled)
  }
}
