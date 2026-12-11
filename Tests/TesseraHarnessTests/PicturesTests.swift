import Foundation
import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalInput
import Testing

@testable import TesseraHarness

/// Two lines in two roles, so a cell's colour names the role that drew it.
private final class VerdictApp: Application {
  var body: some View {
    EnvironmentReader { environment in
      let roles = environment.styleRoles
      VStack(spacing: 0) {
        Text("+ ok", style: roles[.success])
        Text("x no", style: roles[.error])
      }
    }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private func registry() -> ApplicationRegistry {
  var registry = ApplicationRegistry()
  registry.register("verdict", viewports: [.desktop]) { VerdictApp() }
  return registry
}

@MainActor
private func play(
  _ source: String, onPicture: (@MainActor (ShotPicture) -> Void)? = nil
) async throws -> ScenarioReport {
  let scenario = try ScenarioParser.parse(source, file: "t.scn", knownApps: ["verdict"])
  return await ScenarioPlayer.run(
    scenario, name: "t.scn", registry: registry(), onPicture: onPicture)
}

private let probeHeader = "app verdict\nsize 8x2\nterm colors=true theme=probe\n"

/// A page with two wireframes, written to a temporary directory.
private func writePage(_ text: String, named name: String = "page.md") throws -> String {
  let directory = FileManager.default.temporaryDirectory
    .appendingPathComponent("pictures-\(UUID().uuidString)")
  try FileManager.default.createDirectory(
    at: directory, withIntermediateDirectories: true)
  let file = directory.appendingPathComponent(name)
  try text.write(to: file, atomically: true, encoding: .utf8)
  return file.path
}

private let page = """
  ---
  status: implemented
  ---

  ```wireframe 8x2 id=verdict-8
  + ok
  x no
  ```

  ```wireframe 8x2
  + ok
  x NO
  ```
  """

@MainActor
struct PicturesTests {
  // MARK: Roles

  @Test
  func `a cell asserted with the role that drew it passes`() async throws {
    let report = try await play(
      probeHeader + "expect cell 0,0 fg=success\nexpect cell 1,0 fg=error\n")

    #expect(report.failures.isEmpty)
  }

  @Test
  func `a cell asserted with the wrong role fails and names both roles`() async throws {
    let report = try await play(probeHeader + "expect cell 0,0 fg=error\n")

    #expect(report.failures.count == 1)
    let message = report.failures.first?.message ?? ""
    #expect(message.contains("fg=error"))
    #expect(message.contains("fg=success"))
  }

  @Test
  func `a colour assertion needs the probe theme and the probe needs true colour`() {
    #expect(
      throws: ScenarioParseError.self,
      performing: {
        try ScenarioParser.parse(
          "app verdict\nterm colors=true theme=dark\nexpect cell 0,0 fg=success\n",
          file: "t.scn", knownApps: ["verdict"])
      })
    #expect(
      throws: ScenarioParseError.self,
      performing: {
        try ScenarioParser.parse(
          "app verdict\nterm theme=probe\n", file: "t.scn", knownApps: ["verdict"])
      })
  }

  // MARK: Wireframes

  @Test
  func `a wireframe fence is read by id or by position`() throws {
    let parsed = Wireframe.parse(page, path: "page.md")

    #expect(parsed.status == "implemented")
    #expect(parsed.wireframes.map(\.id) == ["verdict-8", nil])
    #expect(try parsed.wireframe("verdict-8").rows == ["+ ok", "x no"])
    #expect(try parsed.wireframe("1").rows == ["+ ok", "x NO"])
    #expect(throws: Wireframe.Failure.self) { try parsed.wireframe("nope") }
  }

  @Test
  func `a screen that is the wireframe passes and one cell off fails with the row`()
    async throws
  {
    let path = try writePage(
      page)

    let passing = try await play(
      "app verdict\nsize 8x2\nexpect wireframe \(path) verdict-8\n")
    #expect(passing.failures.isEmpty)

    let failing = try await play("app verdict\nsize 8x2\nexpect wireframe \(path) 1\n")
    #expect(failing.failures.count == 1)
    #expect(failing.failures.first?.expected == "|x NO|")
    #expect(failing.failures.first?.actual == "|x no|")
    #expect(
      failing.failures.first?.message.contains("differs at row 1, column 2") == true)
  }

  // MARK: SVG

  @Test
  func `the same screen is drawn as the same SVG bytes`() async throws {
    let source = probeHeader + "shot verdict\n"
    var first: [ShotPicture] = []
    var second: [ShotPicture] = []
    _ = try await play(source) { first.append($0) }
    _ = try await play(source) { second.append($0) }

    #expect(first.count == 1)
    #expect(first == second)
    let svg = first[0].svg
    #expect(svg.hasPrefix("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"80\""))
    #expect(
      Digest.sha256Hex(of: svg)
        == "005721c5b882152659080a83c76781fff9ca26f7c0707f4701fa5131ef5d936a")
  }

  // MARK: Conformance

  @Test
  func `an implemented page that holds a fence fails and a pin releases it`() throws {
    let path = try writePage(
      page)
    let empty = FileManager.default.temporaryDirectory
      .appendingPathComponent("pins-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: empty, withIntermediateDirectories: true)

    let held = Conformance.report(pages: [path], pinRoots: [empty.path])
    #expect(held.exitCode == 1)
    #expect(held.pages.first?.held == ["verdict-8", "1"])

    let scenario = "expect wireframe \(path) verdict-8\nexpect wireframe \(path) 1\n"
    try scenario.write(
      to: empty.appendingPathComponent("a.scn"), atomically: true, encoding: .utf8)
    let pinned = Conformance.report(pages: [path], pinRoots: [empty.path])
    #expect(pinned.exitCode == 0)
    #expect(pinned.pages.first?.pinned == ["verdict-8", "1"])

    try "expect wireframe \(path) ghost\n".write(
      to: empty.appendingPathComponent("b.scn"), atomically: true, encoding: .utf8)
    let dangling = Conformance.report(pages: [path], pinRoots: [empty.path])
    #expect(dangling.exitCode == 1)
    #expect(dangling.dangling.map(\.fence) == ["ghost"])
  }

  @Test
  func `a wireframed page may hold fences`() throws {
    let path = try writePage(
      page.replacingOccurrences(of: "status: implemented", with: "status: wireframed"))

    let report = Conformance.report(pages: [path], pinRoots: [])

    #expect(report.exitCode == 0)
    #expect(report.pages.first?.held.count == 2)
  }
}

/// SHA-256, so a test can pin a picture's hash without CryptoKit, which Linux lacks.
private enum Digest {
  static func sha256Hex(of text: String) -> String {
    let k: [UInt32] = [
      0x428a_2f98, 0x7137_4491, 0xb5c0_fbcf, 0xe9b5_dba5, 0x3956_c25b, 0x59f1_11f1,
      0x923f_82a4,
      0xab1c_5ed5, 0xd807_aa98, 0x1283_5b01, 0x2431_85be, 0x550c_7dc3, 0x72be_5d74,
      0x80de_b1fe,
      0x9bdc_06a7, 0xc19b_f174, 0xe49b_69c1, 0xefbe_4786, 0x0fc1_9dc6, 0x240c_a1cc,
      0x2de9_2c6f,
      0x4a74_84aa, 0x5cb0_a9dc, 0x76f9_88da, 0x983e_5152, 0xa831_c66d, 0xb003_27c8,
      0xbf59_7fc7,
      0xc6e0_0bf3, 0xd5a7_9147, 0x06ca_6351, 0x1429_2967, 0x27b7_0a85, 0x2e1b_2138,
      0x4d2c_6dfc,
      0x5338_0d13, 0x650a_7354, 0x766a_0abb, 0x81c2_c92e, 0x9272_2c85, 0xa2bf_e8a1,
      0xa81a_664b,
      0xc24b_8b70, 0xc76c_51a3, 0xd192_e819, 0xd699_0624, 0xf40e_3585, 0x106a_a070,
      0x19a4_c116,
      0x1e37_6c08, 0x2748_774c, 0x34b0_bcb5, 0x391c_0cb3, 0x4ed8_aa4a, 0x5b9c_ca4f,
      0x682e_6ff3,
      0x748f_82ee, 0x78a5_636f, 0x84c8_7814, 0x8cc7_0208, 0x90be_fffa, 0xa450_6ceb,
      0xbef9_a3f7,
      0xc671_78f2,
    ]
    var h: [UInt32] = [
      0x6a09_e667, 0xbb67_ae85, 0x3c6e_f372, 0xa54f_f53a, 0x510e_527f, 0x9b05_688c,
      0x1f83_d9ab,
      0x5be0_cd19,
    ]
    var bytes = Array(text.utf8)
    let bitLength = UInt64(bytes.count) * 8
    bytes.append(0x80)
    while bytes.count % 64 != 56 {
      bytes.append(0)
    }
    for shift in stride(from: 56, through: 0, by: -8) {
      bytes.append(UInt8((bitLength >> UInt64(shift)) & 0xFF))
    }
    func rotate(_ value: UInt32, _ count: UInt32) -> UInt32 {
      (value >> count) | (value << (32 - count))
    }
    for start in stride(from: 0, to: bytes.count, by: 64) {
      var w = [UInt32](repeating: 0, count: 64)
      for i in 0..<16 {
        let base = start + i * 4
        w[i] =
          UInt32(bytes[base]) << 24 | UInt32(bytes[base + 1]) << 16
          | UInt32(bytes[base + 2]) << 8 | UInt32(bytes[base + 3])
      }
      for i in 16..<64 {
        let s0 = rotate(w[i - 15], 7) ^ rotate(w[i - 15], 18) ^ (w[i - 15] >> 3)
        let s1 = rotate(w[i - 2], 17) ^ rotate(w[i - 2], 19) ^ (w[i - 2] >> 10)
        w[i] = w[i - 16] &+ s0 &+ w[i - 7] &+ s1
      }
      var v = h
      for i in 0..<64 {
        let s1 = rotate(v[4], 6) ^ rotate(v[4], 11) ^ rotate(v[4], 25)
        let choice = (v[4] & v[5]) ^ (~v[4] & v[6])
        let t1 = v[7] &+ s1 &+ choice &+ k[i] &+ w[i]
        let s0 = rotate(v[0], 2) ^ rotate(v[0], 13) ^ rotate(v[0], 22)
        let majority = (v[0] & v[1]) ^ (v[0] & v[2]) ^ (v[1] & v[2])
        let t2 = s0 &+ majority
        v = [t1 &+ t2, v[0], v[1], v[2], v[3] &+ t1, v[4], v[5], v[6]]
      }
      for i in 0..<8 {
        h[i] = h[i] &+ v[i]
      }
    }
    return h.map { String($0, radix: 16).leftPadded(to: 8) }.joined()
  }
}

extension String {
  fileprivate func leftPadded(to width: Int) -> String {
    String(repeating: "0", count: max(0, width - count)) + self
  }
}
