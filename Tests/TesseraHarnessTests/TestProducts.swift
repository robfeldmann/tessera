#if os(macOS) || os(Linux)
  import Foundation
  import TesseraTerminalIO
  import Testing

  /// The programs built with the tests, which stand beside the tests' own binary or the
  /// bundle that holds it.
  enum TestProducts {
    /// The path of the program `name`.
    static func path(of name: String) throws -> String {
      let binary = try Self.binary()
      // How deep the binary lies below the products differs by platform and build system.
      var directory = URL(fileURLWithPath: binary).deletingLastPathComponent()
      while directory.pathComponents.count > 1 {
        let path = directory.appendingPathComponent(name).path
        var isDirectory: ObjCBool = false
        if FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory),
          !isDirectory.boolValue, FileManager.default.isExecutableFile(atPath: path)
        {
          return path
        }
        directory.deleteLastPathComponent()
      }
      return try #require(nil, "No program \(name) beside \(binary) or above it")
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
