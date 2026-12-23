#if os(macOS) || os(Linux)
  import Foundation
  import TesseraTerminalIO
  import Testing

  /// The programs built with the tests, which stand beside the tests' own binary.
  enum TestProducts {
    /// The path of the program `name`.
    static func path(of name: String) throws -> String {
      var directory = URL(fileURLWithPath: try binary())
      // On a Mac the binary is inside a bundle.
      while directory.pathExtension != "xctest", directory.pathComponents.count > 1 {
        directory.deleteLastPathComponent()
      }
      let path = directory.deletingLastPathComponent().appendingPathComponent(name).path
      try #require(
        FileManager.default.isExecutableFile(atPath: path), "No program at \(path)")
      return path
    }

    private static func binary() throws -> String {
      #if os(Linux)
        return try FileManager.default.destinationOfSymbolicLink(atPath: "/proc/self/exe")
      #else
        var info = Dl_info()
        try #require(dladdr(#dsohandle, &info) != 0)
        return String(cString: info.dli_fname)
      #endif
    }
  }
#endif
