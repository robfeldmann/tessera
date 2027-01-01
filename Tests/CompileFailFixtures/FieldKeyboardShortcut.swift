// This file is intentionally ill-typed. scripts/check-isolation-fixtures.sh typechecks it as a
// program without SPI: a text field only draws the keys written on it, so it takes
// `keyCaps` and has no `keyboardShortcut`. The control (-D CONTROL) writes `keyCaps`.

import TesseraCore
import TesseraWidgets

@MainActor
func search() -> Input {
  #if CONTROL
    Input(text: "").keyCaps("/")
  #else
    Input(text: "").keyboardShortcut("/")
  #endif
}
