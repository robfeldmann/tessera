// This file is intentionally ill-typed. scripts/check-isolation-fixtures.sh typechecks it as a
// program without SPI: a `Toasts` belongs to the code that draws the screen, so another task
// cannot be handed it. The control (-D CONTROL) hands the task its sender.

import TesseraWidgets

final class Index {
  let toasts = Toasts()

  func rebuild() {
    #if CONTROL
      let sender = toasts.sender
      Task.detached { sender.show("Indexed") }
    #else
      let toasts = self.toasts
      Task.detached { toasts.show("Indexed") }
    #endif
  }
}
