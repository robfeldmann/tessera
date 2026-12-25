import TesseraTerminalCore

/// A semantic terminal operation that can be encoded as ANSI/VT bytes.
public enum ControlSequence: Equatable, Sendable {
  /// Ring the terminal bell using the C0 BEL control character.
  case bell

  /// Close the current OSC 8 hyperlink.
  case closeHyperlink

  /// Write bytes to a terminal clipboard selection using OSC 52.
  case copyToClipboard(ClipboardWrite)

  /// Move the cursor backward using ECMA-48 CUB (`CSI Ps D`).
  case cursorBack(Int)

  /// Move the cursor down using ECMA-48 CUD (`CSI Ps B`).
  case cursorDown(Int)

  /// Move the cursor forward using ECMA-48 CUF (`CSI Ps C`).
  case cursorForward(Int)

  /// Move the cursor to a zero-based position using ECMA-48 CUP (`CSI row;column H`).
  case cursorPosition(TerminalPosition)

  /// Restore the cursor with DEC DECRC (`ESC 8`).
  case cursorRestore

  /// Save the cursor with DEC DECSC (`ESC 7`).
  case cursorSave

  /// Move the cursor up using ECMA-48 CUU (`CSI Ps A`).
  case cursorUp(Int)

  /// Show or hide the cursor using DEC private mode 25 (`CSI ? 25 h/l`).
  case cursorVisible(Bool)

  /// Disable all SGR mouse tracking modes defensively.
  case disableMouseTracking

  /// Enable or disable bracketed paste using DEC private mode 2004.
  case enableBracketedPaste(Bool)

  /// Enable or disable color-scheme change notifications using DEC private mode 2031.
  case enableColorSchemeNotifications(Bool)

  /// Enable or disable focus event reports using DEC private mode 1004.
  case enableFocusTracking(Bool)

  /// Enable or disable grapheme clustering using DEC private mode 2027.
  case enableGraphemeClustering(Bool)

  /// Enable or disable automatic line wrap using DEC private mode 7.
  case enableLineWrap(Bool)

  /// Enable SGR mouse tracking at the requested granularity.
  case enableMouseTracking(MouseTracking)

  /// Enter the alternate screen buffer using DEC private mode 1049.
  case enterAltScreen

  /// Begin synchronized output using DEC private mode 2026.
  case enterSynchronizedOutput

  /// Erase characters from the cursor on, without moving it, using ECMA-48 ECH (`CSI Ps X`).
  case eraseCharacters(Int)

  /// Erase part or all of the display using ECMA-48 ED (`CSI Ps J`).
  case eraseInDisplay(EraseMode)

  /// Erase part or all of the current line using ECMA-48 EL (`CSI Ps K`).
  case eraseInLine(LineEraseMode)

  /// Leave the alternate screen buffer using DEC private mode 1049.
  case exitAltScreen

  /// End synchronized output using DEC private mode 2026.
  case exitSynchronizedOutput

  /// Sends a Kitty Graphics Protocol command as an APC-wrapped sequence.
  case kittyGraphics(KittyGraphicsCommand)

  /// Open an OSC 8 hyperlink.
  case openHyperlink(Hyperlink)

  /// Pop one Kitty keyboard protocol level.
  case popKittyKeyboard

  /// Push one Kitty keyboard protocol level with the requested flags.
  case pushKittyKeyboard(KittyKeyboardFlags)

  /// Append explicit raw bytes Tessera does not semantically model yet.
  case raw(RawTerminalPayload)

  /// Reset all graphic rendition attributes using ECMA-48 SGR 0.
  case resetAttributes

  /// Reset the text cursor color to the terminal default using OSC 112.
  case resetCursorColor

  /// Set the background color using ECMA-48 SGR color parameters.
  case setBackground(Color)

  /// Enable or disable bold/intense text using ECMA-48 SGR 1/22.
  case setBold(Bool)

  /// Set the text cursor color using OSC 12.
  case setCursorColor(CursorColor)

  /// Set the cursor shape using DECSCUSR (`CSI Ps SP q`).
  case setCursorShape(CursorShape)

  /// Enable or disable dim/faint text using ECMA-48 SGR 2/22.
  case setDim(Bool)

  /// Set the foreground color using ECMA-48 SGR color parameters.
  case setForeground(Color)

  /// Enable or disable italic text using ECMA-48 SGR 3/23.
  case setItalic(Bool)

  /// Enable or disable inverse video using ECMA-48 SGR 7/27.
  case setReverse(Bool)

  /// Enable or disable crossed-out text using ECMA-48 SGR 9/29.
  case setStrikethrough(Bool)

  /// Set the underline color using ECMA-48 SGR 58 or reset it with SGR 59.
  case setUnderlineColor(Color)

  /// Set the semantic underline style using ECMA-48 SGR 4 variants or SGR 24.
  case setUnderlineStyle(UnderlineStyle)

  /// Set the terminal window title using OSC 2 terminated by BEL.
  case setWindowTitle(String)

  /// Append literal UTF-8 text bytes.
  case text(String)

  /// The bytes for this sequence.
  public var bytes: [UInt8] {
    var bytes: [UInt8] = []
    self.encode(into: &bytes)
    return bytes
  }

  /// Appends the bytes for this sequence to `buffer`.
  public func encode(into buffer: inout [UInt8]) {
    switch self {
    case .bell, .raw, .text:
      self.encodePayload(into: &buffer)

    case .cursorBack,
      .cursorDown,
      .cursorForward,
      .cursorPosition,
      .cursorRestore,
      .cursorSave,
      .cursorUp,
      .cursorVisible,
      .setCursorShape:
      self.encodeCursor(into: &buffer)

    case .eraseCharacters, .eraseInDisplay, .eraseInLine:
      self.encodeErase(into: &buffer)

    case .resetAttributes,
      .setBackground,
      .setBold,
      .setDim,
      .setForeground,
      .setItalic,
      .setReverse,
      .setStrikethrough,
      .setUnderlineColor,
      .setUnderlineStyle:
      self.encodeSGR(into: &buffer)

    case .disableMouseTracking,
      .enableBracketedPaste,
      .enableColorSchemeNotifications,
      .enableFocusTracking,
      .enableGraphemeClustering,
      .enableLineWrap,
      .enableMouseTracking,
      .enterAltScreen,
      .enterSynchronizedOutput,
      .exitAltScreen,
      .exitSynchronizedOutput,
      .popKittyKeyboard,
      .pushKittyKeyboard:
      self.encodeMode(into: &buffer)

    case .kittyGraphics:
      self.encodeKittyGraphics(into: &buffer)

    case .closeHyperlink,
      .copyToClipboard,
      .openHyperlink,
      .resetCursorColor,
      .setCursorColor,
      .setWindowTitle:
      self.encodeOSC(into: &buffer)
    }
  }

  /// Encodes cursor sequences using ECMA-48 cursor movement, DEC save/restore,
  /// and DEC private mode 25 for cursor visibility.
  private func encodeCursor(into buffer: inout [UInt8]) {
    switch self {
    case .cursorBack(let columns):
      // ECMA-48 CUB: cursor backward, `CSI Ps D`.
      ANSIByteEncoding.appendCSI("\(columns)D", into: &buffer)

    case .cursorDown(let rows):
      // ECMA-48 CUD: cursor down, `CSI Ps B`.
      ANSIByteEncoding.appendCSI("\(rows)B", into: &buffer)

    case .cursorForward(let columns):
      // ECMA-48 CUF: cursor forward, `CSI Ps C`.
      ANSIByteEncoding.appendCSI("\(columns)C", into: &buffer)

    case .cursorPosition(let position):
      // ECMA-48 CUP: cursor position, `CSI row;column H`, with 1-based wire
      // coordinates.
      ANSIByteEncoding.appendCSI(
        "\(position.row + 1);\(position.column + 1)H",
        into: &buffer
      )

    case .cursorRestore:
      // DEC private DECRC: restore cursor, `ESC 8`.
      buffer.append(ANSIByteEncoding.escape)
      buffer.append(0x38)

    case .cursorSave:
      // DEC private DECSC: save cursor, `ESC 7`.
      buffer.append(ANSIByteEncoding.escape)
      buffer.append(0x37)

    case .cursorUp(let rows):
      // ECMA-48 CUU: cursor up, `CSI Ps A`.
      ANSIByteEncoding.appendCSI("\(rows)A", into: &buffer)

    case .cursorVisible(let isVisible):
      // DEC private mode 25: show/hide cursor, `CSI ? 25 h/l`.
      ANSIByteEncoding.appendCSI(isVisible ? "?25h" : "?25l", into: &buffer)

    case .setCursorShape(let shape):
      // DECSCUSR: set cursor style, `CSI Ps SP q`.
      let parameter =
        switch shape {
        case .defaultUserShape:
          0
        case .blinkingBlock:
          1
        case .steadyBlock:
          2
        case .blinkingUnderline:
          3
        case .steadyUnderline:
          4
        case .blinkingBar:
          5
        case .steadyBar:
          6
        }
      ANSIByteEncoding.appendCSI("\(parameter) q", into: &buffer)

    case .bell,
      .closeHyperlink,
      .copyToClipboard,
      .disableMouseTracking,
      .enableBracketedPaste,
      .enableColorSchemeNotifications,
      .enableFocusTracking,
      .enableGraphemeClustering,
      .enableLineWrap,
      .enableMouseTracking,
      .enterAltScreen,
      .enterSynchronizedOutput,
      .eraseCharacters,
      .eraseInDisplay,
      .eraseInLine,
      .exitAltScreen,
      .exitSynchronizedOutput,
      .kittyGraphics,
      .openHyperlink,
      .popKittyKeyboard,
      .pushKittyKeyboard,
      .raw,
      .resetAttributes,
      .resetCursorColor,
      .setBackground,
      .setBold,
      .setCursorColor,
      .setDim,
      .setForeground,
      .setItalic,
      .setReverse,
      .setStrikethrough,
      .setUnderlineColor,
      .setUnderlineStyle,
      .setWindowTitle,
      .text:
      break
    }
  }

  /// Encodes ECMA-48 erase sequences: erase-character (`CSI Ps X`), erase-in-display
  /// (`CSI Ps J`), and erase-in-line (`CSI Ps K`).
  private func encodeErase(into buffer: inout [UInt8]) {
    switch self {
    case .eraseCharacters(let count):
      ANSIByteEncoding.appendCSI("\(count)X", into: &buffer)

    case .eraseInDisplay(let mode):
      ANSIByteEncoding.appendCSI(mode.displayEraseParameter + "J", into: &buffer)

    case .eraseInLine(let mode):
      ANSIByteEncoding.appendCSI(mode.lineEraseParameter + "K", into: &buffer)

    case .bell,
      .closeHyperlink,
      .copyToClipboard,
      .cursorBack,
      .cursorDown,
      .cursorForward,
      .cursorPosition,
      .cursorRestore,
      .cursorSave,
      .cursorUp,
      .cursorVisible,
      .disableMouseTracking,
      .enableBracketedPaste,
      .enableColorSchemeNotifications,
      .enableFocusTracking,
      .enableGraphemeClustering,
      .enableLineWrap,
      .enableMouseTracking,
      .enterAltScreen,
      .enterSynchronizedOutput,
      .exitAltScreen,
      .exitSynchronizedOutput,
      .kittyGraphics,
      .openHyperlink,
      .popKittyKeyboard,
      .pushKittyKeyboard,
      .raw,
      .resetAttributes,
      .resetCursorColor,
      .setBackground,
      .setBold,
      .setCursorColor,
      .setCursorShape,
      .setDim,
      .setForeground,
      .setItalic,
      .setReverse,
      .setStrikethrough,
      .setUnderlineColor,
      .setUnderlineStyle,
      .setWindowTitle,
      .text:
      break
    }
  }

  /// Encodes ECMA-48 Select Graphic Rendition (`CSI Ps ... m`) sequences for
  /// color and text attributes.
  private func encodeSGR(into buffer: inout [UInt8]) {
    switch self {
    case .resetAttributes:
      // ECMA-48 SGR 0: reset all graphic rendition attributes.
      ANSIByteEncoding.appendSGR([0], into: &buffer)

    case .setBackground(let color):
      ANSIByteEncoding.appendSGR(color.backgroundSGRParameters, into: &buffer)

    case .setBold(let isEnabled):
      // ECMA-48 SGR 1 enables bold/intense; SGR 22 returns to normal intensity.
      ANSIByteEncoding.appendSGR([isEnabled ? 1 : 22], into: &buffer)

    case .setDim(let isEnabled):
      // ECMA-48 SGR 2 enables faint/dim; SGR 22 returns to normal intensity.
      // Bold and dim share the same off code, so reapply policy belongs above.
      ANSIByteEncoding.appendSGR([isEnabled ? 2 : 22], into: &buffer)

    case .setForeground(let color):
      ANSIByteEncoding.appendSGR(color.foregroundSGRParameters, into: &buffer)

    case .setItalic(let isEnabled):
      // ECMA-48 SGR 3 enables italic; SGR 23 disables italic/fraktur.
      ANSIByteEncoding.appendSGR([isEnabled ? 3 : 23], into: &buffer)

    case .setReverse(let isEnabled):
      // ECMA-48 SGR 7 enables inverse video; SGR 27 disables it.
      ANSIByteEncoding.appendSGR([isEnabled ? 7 : 27], into: &buffer)

    case .setStrikethrough(let isEnabled):
      // ECMA-48 SGR 9 enables crossed-out text; SGR 29 disables it.
      ANSIByteEncoding.appendSGR([isEnabled ? 9 : 29], into: &buffer)

    case .setUnderlineColor(let color):
      ANSIByteEncoding.appendCSI(color.underlineSGRBody + "m", into: &buffer)

    case .setUnderlineStyle(let style):
      switch style {
      case .none:
        // ECMA-48 SGR 24 disables every underline style.
        ANSIByteEncoding.appendSGR([24], into: &buffer)
      case .single:
        // SGR 4 remains the interoperable spelling for a single underline.
        ANSIByteEncoding.appendSGR([4], into: &buffer)
      case .double:
        ANSIByteEncoding.appendCSI("4:2m", into: &buffer)
      case .curly:
        ANSIByteEncoding.appendCSI("4:3m", into: &buffer)
      case .dotted:
        ANSIByteEncoding.appendCSI("4:4m", into: &buffer)
      case .dashed:
        ANSIByteEncoding.appendCSI("4:5m", into: &buffer)
      }

    case .bell,
      .closeHyperlink,
      .copyToClipboard,
      .cursorBack,
      .cursorDown,
      .cursorForward,
      .cursorPosition,
      .cursorRestore,
      .cursorSave,
      .cursorUp,
      .cursorVisible,
      .disableMouseTracking,
      .enableBracketedPaste,
      .enableColorSchemeNotifications,
      .enableFocusTracking,
      .enableGraphemeClustering,
      .enableLineWrap,
      .enableMouseTracking,
      .enterAltScreen,
      .enterSynchronizedOutput,
      .eraseCharacters,
      .eraseInDisplay,
      .eraseInLine,
      .exitAltScreen,
      .exitSynchronizedOutput,
      .kittyGraphics,
      .openHyperlink,
      .popKittyKeyboard,
      .pushKittyKeyboard,
      .raw,
      .resetCursorColor,
      .setCursorColor,
      .setCursorShape,
      .setWindowTitle,
      .text:
      break
    }
  }

  /// Encodes terminal modes using DEC private mode set/reset (`CSI ? Ps h/l`).
  private func encodeMode(into buffer: inout [UInt8]) {
    switch self {
    case .disableMouseTracking:
      // SGR mouse teardown is deliberately defensive and idempotent: reset
      // any-event tracking, button-event tracking, then SGR encoding.
      ANSIByteEncoding.appendCSI("?1003l", into: &buffer)
      ANSIByteEncoding.appendCSI("?1002l", into: &buffer)
      ANSIByteEncoding.appendCSI("?1006l", into: &buffer)

    case .enableBracketedPaste(let isEnabled):
      // DEC private mode 2004: bracketed paste, `CSI ? 2004 h/l`.
      ANSIByteEncoding.appendCSI(isEnabled ? "?2004h" : "?2004l", into: &buffer)

    case .enableColorSchemeNotifications(let isEnabled):
      // DEC private mode 2031: color-scheme change notifications, `CSI ? 2031 h/l`.
      ANSIByteEncoding.appendCSI(isEnabled ? "?2031h" : "?2031l", into: &buffer)

    case .enableFocusTracking(let isEnabled):
      // DEC private mode 1004: focus event reports, `CSI ? 1004 h/l`.
      ANSIByteEncoding.appendCSI(isEnabled ? "?1004h" : "?1004l", into: &buffer)

    case .enableGraphemeClustering(let isEnabled):
      // DEC private mode 2027: grapheme clustering, `CSI ? 2027 h/l`.
      ANSIByteEncoding.appendCSI(isEnabled ? "?2027h" : "?2027l", into: &buffer)

    case .enableMouseTracking(let granularity):
      switch granularity {
      case .anyEvent:
        // DEC private mode 1003: any-event mouse tracking.
        ANSIByteEncoding.appendCSI("?1003h", into: &buffer)

      case .buttonEvents:
        // DEC private mode 1002: button-event mouse tracking.
        ANSIByteEncoding.appendCSI("?1002h", into: &buffer)
      }
      // DEC private mode 1006: SGR mouse report encoding.
      ANSIByteEncoding.appendCSI("?1006h", into: &buffer)

    case .enableLineWrap(let isEnabled):
      // DEC private mode 7 (DECAWM): automatic line wrap, `CSI ? 7 h/l`.
      ANSIByteEncoding.appendCSI(isEnabled ? "?7h" : "?7l", into: &buffer)

    case .popKittyKeyboard:
      // Kitty keyboard protocol: pop one flags level, `CSI < u`.
      ANSIByteEncoding.appendCSI("<u", into: &buffer)

    case .pushKittyKeyboard(let flags):
      // Kitty keyboard protocol: push requested flags, `CSI > Ps u`.
      ANSIByteEncoding.appendCSI(">\(flags.rawValue)u", into: &buffer)

    case .enterAltScreen:
      // DEC private mode 1049: enter alternate screen, `CSI ? 1049 h`.
      ANSIByteEncoding.appendCSI("?1049h", into: &buffer)

    case .enterSynchronizedOutput:
      // DEC private mode 2026: begin synchronized output, `CSI ? 2026 h`.
      ANSIByteEncoding.appendCSI("?2026h", into: &buffer)

    case .exitAltScreen:
      // DEC private mode 1049: leave alternate screen, `CSI ? 1049 l`.
      ANSIByteEncoding.appendCSI("?1049l", into: &buffer)

    case .exitSynchronizedOutput:
      // DEC private mode 2026: end synchronized output, `CSI ? 2026 l`.
      ANSIByteEncoding.appendCSI("?2026l", into: &buffer)

    case .bell,
      .closeHyperlink,
      .copyToClipboard,
      .cursorBack,
      .cursorDown,
      .cursorForward,
      .cursorPosition,
      .cursorRestore,
      .cursorSave,
      .cursorUp,
      .cursorVisible,
      .eraseCharacters,
      .eraseInDisplay,
      .eraseInLine,
      .kittyGraphics,
      .openHyperlink,
      .raw,
      .resetAttributes,
      .resetCursorColor,
      .setBackground,
      .setBold,
      .setCursorColor,
      .setCursorShape,
      .setDim,
      .setForeground,
      .setItalic,
      .setReverse,
      .setStrikethrough,
      .setUnderlineColor,
      .setUnderlineStyle,
      .setWindowTitle,
      .text:
      break
    }
  }

  /// Encodes Kitty Graphics Protocol commands as APC-wrapped, base64-chunked bytes.
  private func encodeKittyGraphics(into buffer: inout [UInt8]) {
    switch self {
    case .kittyGraphics(let command):
      command.encode(into: &buffer)

    case .bell,
      .closeHyperlink,
      .copyToClipboard,
      .cursorBack,
      .cursorDown,
      .cursorForward,
      .cursorPosition,
      .cursorRestore,
      .cursorSave,
      .cursorUp,
      .cursorVisible,
      .disableMouseTracking,
      .enableBracketedPaste,
      .enableColorSchemeNotifications,
      .enableFocusTracking,
      .enableGraphemeClustering,
      .enableLineWrap,
      .enableMouseTracking,
      .enterAltScreen,
      .enterSynchronizedOutput,
      .eraseCharacters,
      .eraseInDisplay,
      .eraseInLine,
      .exitAltScreen,
      .exitSynchronizedOutput,
      .openHyperlink,
      .popKittyKeyboard,
      .pushKittyKeyboard,
      .raw,
      .resetAttributes,
      .resetCursorColor,
      .setBackground,
      .setBold,
      .setCursorColor,
      .setCursorShape,
      .setDim,
      .setForeground,
      .setItalic,
      .setReverse,
      .setStrikethrough,
      .setUnderlineColor,
      .setUnderlineStyle,
      .setWindowTitle,
      .text:
      break
    }
  }

  /// Encodes operating system commands.
  private func encodeOSC(into buffer: inout [UInt8]) {
    switch self {
    case .closeHyperlink:
      // OSC 8 close: ESC ] 8 ; ; ESC \.
      ANSIByteEncoding.appendOSC("8;;", terminator: .stringTerminator, into: &buffer)

    case .copyToClipboard(let write):
      // OSC 52 clipboard write: ESC ] 52 ; Pc ; base64 ESC \.
      ANSIByteEncoding.appendOSC(
        write.oscBody,
        terminator: .stringTerminator,
        into: &buffer
      )

    case .openHyperlink(let hyperlink):
      // OSC 8 open: ESC ] 8 ; params ; uri ESC \.
      let params = hyperlink.id.map { "id=\($0)" } ?? ""
      ANSIByteEncoding.appendOSC(
        "8;\(params);\(hyperlink.uri)",
        terminator: .stringTerminator,
        into: &buffer
      )

    case .resetCursorColor:
      // OSC 112 resets the text cursor color to the terminal default.
      ANSIByteEncoding.appendOSC("112", terminator: .stringTerminator, into: &buffer)

    case .setCursorColor(let color):
      // OSC 12 sets the text cursor color. Tessera owns RGB serialization and
      // terminates with ST (`ESC \`) to match OSC 8 hyperlink handling.
      ANSIByteEncoding.appendOSC(
        "12;\(color.hexString)",
        terminator: .stringTerminator,
        into: &buffer
      )

    case .setWindowTitle(let title):
      // OSC 2 sets the window title. BEL terminates the OSC; embedded C0 controls, delete,
      // and C1 controls are stripped so title text cannot terminate or branch the sequence.
      ANSIByteEncoding.appendOSC(
        "2;" + title.oscSafeTitle,
        terminator: .bell,
        into: &buffer
      )

    case .bell,
      .cursorBack,
      .cursorDown,
      .cursorForward,
      .cursorPosition,
      .cursorRestore,
      .cursorSave,
      .cursorUp,
      .cursorVisible,
      .disableMouseTracking,
      .enableBracketedPaste,
      .enableColorSchemeNotifications,
      .enableFocusTracking,
      .enableGraphemeClustering,
      .enableLineWrap,
      .enableMouseTracking,
      .enterAltScreen,
      .enterSynchronizedOutput,
      .eraseCharacters,
      .eraseInDisplay,
      .eraseInLine,
      .exitAltScreen,
      .exitSynchronizedOutput,
      .kittyGraphics,
      .popKittyKeyboard,
      .pushKittyKeyboard,
      .raw,
      .resetAttributes,
      .setBackground,
      .setBold,
      .setCursorShape,
      .setDim,
      .setForeground,
      .setItalic,
      .setReverse,
      .setStrikethrough,
      .setUnderlineColor,
      .setUnderlineStyle,
      .text:
      break
    }
  }

  /// Encodes literal payloads. Text and raw payloads are appended exactly; the
  /// encoder does not escape, sanitize, or interpret them.
  private func encodePayload(into buffer: inout [UInt8]) {
    switch self {
    case .bell:
      // C0 BEL control character.
      buffer.append(ANSIByteEncoding.bell)

    case .raw(let payload):
      // Raw payloads are an explicit byte-for-byte escape hatch.
      buffer.append(contentsOf: payload.bytes)

    case .text(let text):
      // Crossterm's Print analogue: append the string's UTF-8 bytes directly.
      buffer.append(contentsOf: text.utf8)

    case .closeHyperlink,
      .copyToClipboard,
      .cursorBack,
      .cursorDown,
      .cursorForward,
      .cursorPosition,
      .cursorRestore,
      .cursorSave,
      .cursorUp,
      .cursorVisible,
      .disableMouseTracking,
      .enableBracketedPaste,
      .enableColorSchemeNotifications,
      .enableFocusTracking,
      .enableGraphemeClustering,
      .enableLineWrap,
      .enableMouseTracking,
      .enterAltScreen,
      .enterSynchronizedOutput,
      .eraseCharacters,
      .eraseInDisplay,
      .eraseInLine,
      .exitAltScreen,
      .exitSynchronizedOutput,
      .kittyGraphics,
      .openHyperlink,
      .popKittyKeyboard,
      .pushKittyKeyboard,
      .resetAttributes,
      .resetCursorColor,
      .setBackground,
      .setBold,
      .setCursorColor,
      .setCursorShape,
      .setDim,
      .setForeground,
      .setItalic,
      .setReverse,
      .setStrikethrough,
      .setUnderlineColor,
      .setUnderlineStyle,
      .setWindowTitle:
      break
    }
  }
}

extension String {
  /// Returns an OSC-safe title by stripping the controls that can terminate or branch an OSC.
  fileprivate var oscSafeTitle: String {
    String(unicodeScalars.filter { !$0.isOSCControl })
  }
}
