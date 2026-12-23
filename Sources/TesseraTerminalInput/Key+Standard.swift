extension Key {
  /// The key this one stands for, which is this one for most keys. Routing offers it to a
  /// view where no view takes the key as it was reported.
  ///
  /// A number pad key stands for the key of the main block that does what it does, so a
  /// digit is typed and an arrow moves. Ctrl with a character outside ASCII stands for the
  /// character in that place on a US layout, which is what the legacy byte named. A
  /// character in ASCII stands for itself, whatever the layout has there, and so does every
  /// key without Ctrl.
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
      !character.isASCII,
      let baseLayoutCode
    {
      return Key(code: baseLayoutCode, modifiers: modifiers, kind: kind)
    }
    return self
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
