// This file is intentionally ill-typed. scripts/check-isolation-fixtures.sh typechecks it as a
// program without SPI: what a picker and a tab bar offer is a text with a tag. Without one it
// stands for no value, and a tag of another type than the selection could never be chosen. The
// control (-D CONTROL) tags each text with a value of the selection.

import TesseraCore
import TesseraWidgets

@MainActor
func themes(_ selection: Binding<Int>) -> some View {
  #if CONTROL
    Picker(selection: selection) {
      Text("Light").tag(1)
      Text("Dark").tag(2)
    }
  #else
    Picker(selection: selection) {
      Text("Light")
      Text("Dark").tag("dark")
    }
  #endif
}
