import TesseraCore
import TesseraTerminalInput

extension KeyPattern {
  /// The key a menu row shows at its right, read from the names of its chord: any
  /// modifiers, then the key. A row shows a letter as a capital whatever key it names, so
  /// a letter is the lower case key unless `shift` is part of the chord, which the
  /// terminal reports as the upper case one. `nil` when the names spell no key.
  init?(menuRowChord names: [String]) {
    guard let last = names.last else {
      return nil
    }
    let isShifted = names.dropLast().contains {
      ["shift", "⇧"].contains($0.lowercased())
    }
    var named = names
    if last.count == 1 {
      named[named.count - 1] = isShifted ? last.uppercased() : last.lowercased()
    }
    self.init(chord: named)
  }
}
