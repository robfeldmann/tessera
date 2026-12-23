extension Key {
  /// The key this one stands for, without the lock keys: what an application applies and a
  /// trace records, so that a replay gives an application the keys the session gave it.
  package var applied: Key {
    var key = standard
    key.modifiers.subtract([.capsLock, .numLock])
    return key
  }

  /// The key this one stands for, which is this one for most keys. Routing offers it to a
  /// view where no view takes the key as it was reported.
  ///
  /// A number pad key stands for the key of the main block that does what it does, so a
  /// digit is typed and an arrow moves. Ctrl with a character of a script other than Latin
  /// stands for the character in that place on a US layout, which is what the legacy byte
  /// named. A character of a Latin layout stands for itself, whatever a US layout has there,
  /// and so does every key without Ctrl.
  package var standard: Key {
    if case .keypad(let keypad) = code {
      guard let code = Self.mainCode(of: keypad) else {
        return self
      }
      // The lock keys change no key's meaning, and a typed character carries none.
      return Key(
        code: code, modifiers: modifiers.subtracting([.capsLock, .numLock]), kind: kind,
        associatedText: associatedText)
    }
    if modifiers.contains(.control), case .character(let character) = code,
      Self.isOfAnotherScript(character),
      let baseLayoutCode
    {
      return Key(code: baseLayoutCode, modifiers: modifiers, kind: kind)
    }
    return self
  }

  /// Whether `character` is of a script other than Latin.
  ///
  /// The letters, signs and dead keys of a Latin layout are what its keys show, so they
  /// are what a chord names. Taken by place, Ctrl-ç would quit on a Spanish layout, whose
  /// ç is where a US layout has the backslash.
  private static func isOfAnotherScript(_ character: Character) -> Bool {
    // Greek starts at U+0370. Below it is Latin, with the signs and dead keys that go
    // with it, and U+1E00 to U+1EFF are more Latin letters.
    guard let scalar = character.unicodeScalars.first?.value else {
      return false
    }
    return scalar >= 0x370 && !(0x1E00...0x1EFF).contains(scalar)
      && !character.isSymbol && !character.isPunctuation
  }

  /// The code of the main block for a number pad key, or `nil` for the one with none: the
  /// key in the middle with Num Lock off.
  private static func mainCode(of keypad: KeyCode.Keypad) -> KeyCode? {
    switch keypad {
    case .zero: .character("0")
    case .one: .character("1")
    case .two: .character("2")
    case .three: .character("3")
    case .four: .character("4")
    case .five: .character("5")
    case .six: .character("6")
    case .seven: .character("7")
    case .eight: .character("8")
    case .nine: .character("9")
    case .decimal: .character(".")
    case .separator: .character(",")
    case .add: .character("+")
    case .subtract: .character("-")
    case .multiply: .character("*")
    case .divide: .character("/")
    case .equal: .character("=")
    case .enter: .enter
    case .up: .up
    case .down: .down
    case .left: .left
    case .right: .right
    case .pageUp: .pageUp
    case .pageDown: .pageDown
    case .home: .home
    case .end: .end
    case .insert: .insert
    case .delete: .delete
    case .begin: nil
    }
  }
}
