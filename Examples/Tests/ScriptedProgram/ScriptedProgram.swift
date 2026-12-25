#if os(macOS) || os(Linux)
  import Foundation
  import TernWire

  /// A program that plays the messages of a recording to its terminal, as the program that was
  /// recorded did, and says on its way out what the terminal sent back.
  ///
  /// It is given the recording and the file it writes to. It asks for `hello`, sends the frames
  /// up to the recording's first `x`, waits for what it is told to wait for, and ends with
  /// status 0 once a line of its input is `q`. Every message the terminal sends is a line of the
  /// file, as JSON, with a line of the terminal's `size` behind it; every key a line of `key` and
  /// its bytes in hexadecimal.
  @main
  enum ScriptedProgram {
    static func main() throws {
      let arguments = CommandLine.arguments
      let messages = try String(contentsOfFile: arguments[1], encoding: .utf8)
        .split(separator: "\n").map { try JSONValue(parsing: Array($0.utf8)) }
      _ = FileManager.default.createFile(atPath: arguments[2], contents: nil)
      guard let report = FileHandle(forWritingAtPath: arguments[2]) else {
        exit(2)
      }

      var attributes = termios()
      tcgetattr(0, &attributes)
      cfmakeraw(&attributes)
      tcsetattr(0, TCSANOW, &attributes)

      write("hello from the program\r\n")
      for message in messages {
        guard case .object(let fields) = message,
          case .string(let verb)? = fields["verb"],
          let body = fields["body"], verb != "r"
        else { continue }
        if verb == "x" { break }
        write(
          // swiftlint:disable:next optional_data_string_conversion
          "\u{1B}_tsp;\(verb);\(String(decoding: body.encoded(), as: UTF8.self))\u{1B}\\")
        // The query is followed by the request every terminal answers, as programs do.
        if verb == "q" { write("\u{1B}[c") }
      }

      var decoder = TerminalStreamDecoder()
      var buffer = [UInt8](repeating: 0, count: 4_096)
      while true {
        let count = read(0, &buffer, buffer.count)
        guard count > 0 else {
          return
        }
        for item in decoder.feed(Array(buffer[..<count])) {
          switch item {
          case .message(let message):
            var size = winsize()
            _ = ioctl(0, UInt(TIOCGWINSZ), &size)
            report.write(
              Data(message.encoded() + "\nsize \(size.ws_col)x\(size.ws_row)\n".utf8))
          case .deviceAttributes:
            report.write(Data("device attributes\n".utf8))
          case .bytes(let bytes):
            let hexadecimal = bytes.map { String($0, radix: 16) }.joined(separator: " ")
            report.write(Data("key \(hexadecimal)\n".utf8))
            if bytes == [UInt8(ascii: "q")] {
              return
            }
          default:
            report.write(Data("unread\n".utf8))
          }
        }
      }
    }

    private static func write(_ text: String) {
      FileHandle.standardOutput.write(Data(text.utf8))
    }
  }
#else
  /// There is no terminal to play to.
  @main
  enum ScriptedProgram {
    static func main() {}
  }
#endif
