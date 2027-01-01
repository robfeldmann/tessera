// This file is intentionally ill-typed. scripts/check-isolation-fixtures.sh typechecks it as a
// program without SPI: a mode other than INSERT stops the typing in a text field, and a
// program has no way to move the cursor there, so it cannot set one. The control
// (-D CONTROL) says what the field is for with its placeholder.

import TesseraCore
import TesseraWidgets

@MainActor
func note() -> Input {
  #if CONTROL
    Input(text: "").placeholder("Draft")
  #else
    Input(text: "").mode("Draft")
  #endif
}
