// This file is intentionally ill-typed. scripts/check-isolation-fixtures.sh typechecks it as a
// program without SPI: a text field draws its buttons itself, so their builder takes
// buttons and no other view. The control (-D CONTROL) writes a button.

import TesseraCore
import TesseraWidgets

@MainActor
func note() -> Editor {
  #if CONTROL
    Editor(text: "").buttons { Button("Send") {}.help("Send it") }
  #else
    Editor(text: "").buttons { Text("Send") }
  #endif
}
