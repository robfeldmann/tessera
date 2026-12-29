import TesseraCore

/// The kinds of the Input page, in the reference's order.
package enum InputKinds: KindPageIndex {
  package static var kinds: [any KindView.Type] {
    [
      Editor.self, Input.self, OneTimeCodeField.self, PickerControl.self,
      CalendarView.self,
      DateView.self, Slider.self, ToggleControl.self, Button.self,
      Buttons<EmptyView>.self,
      Field<EmptyView>.self,
    ]
  }
}
