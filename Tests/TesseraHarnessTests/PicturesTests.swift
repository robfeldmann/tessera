import Foundation
import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminal
import TesseraTerminalInput
import Testing

@testable import TesseraHarness

/// Two lines in two roles, so a cell's colour names the role that drew it.
private final class VerdictApp: Application {
  var body: some View {
    EnvironmentReader { environment in
      let roles = environment.styleRoles
      VStack(spacing: 0) {
        TextRows("+ ok", style: roles[.success])
        TextRows("x no", style: roles[.error])
      }
    }
  }

  func apply(_ event: InputEvent) {}
}

/// A colour the program names itself, a toned word, and a label on the accent's fill.
private final class OwnColorApp: Application {
  var body: some View {
    EnvironmentReader { environment in
      let roles = environment.styleRoles
      VStack(spacing: 0) {
        TextRows("mine", style: Style(foreground: .rgb(205, 0, 0)))
        TextRows("bad", style: roles[.error])
        TextRows("go", style: Style(background: roles[.accent].foreground))
      }
    }
  }

  func apply(_ event: InputEvent) {}
}

/// Plain text, a toned status word, and a label on the accent's fill, as a dashboard
/// draws them.
private final class TonesApp: Application {
  var body: some View {
    EnvironmentReader { environment in
      let roles = environment.styleRoles
      VStack(spacing: 0) {
        TextRows("plain")
        TextRows("live", style: roles[.success])
        TextRows("go", style: Style(background: roles[.accent].foreground))
      }
    }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private func registry() -> ApplicationRegistry {
  var registry = ApplicationRegistry()
  registry.register("verdict", viewports: [.desktop]) { VerdictApp() }
  registry.register("own", viewports: [.desktop]) { OwnColorApp() }
  registry.register("tones", viewports: [.desktop]) { TonesApp() }
  return registry
}

@MainActor
private func play(
  _ source: String, onPicture: (@MainActor (ShotPicture) -> Void)? = nil
) async throws -> ScenarioReport {
  let scenario = try ScenarioParser.parse(
    source, file: "t.scn", knownApps: ["own", "verdict"])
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
  private static let styledPage = """
    ```wireframe 8x2 id=roles
    + ok
    x no
    ```

    ```text
    ── chars ──
    + ok
    x no
    ── style ──
    gggg
    eeee
    ── legend ──
    g fg=success
    e fg=error
    ```

    ```wireframe 8x2 id=swapped
    + ok
    x no
    ```

    ```text
    ── chars ──
    + ok
    x no
    ── style ──
    eeee
    gggg
    ── legend ──
    g fg=success
    e fg=error
    ```
    """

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

  @Test
  func `a region at a node passes at its own size and fails at another`() async throws {
    let path = try writePage(
      """
      ```wireframe 4x1 id=ok
      + ok
      ```

      ```wireframe 4x1 id=wrong
      + OK
      ```

      ```wireframe 8x1 id=wide
      + ok    
      ```
      """)

    let passing = try await play(
      "app verdict\nsize 8x2\nexpect wireframe \(path) ok at type=Text text=\"+ ok\"\n")
    #expect(passing.failures.isEmpty)

    let size = try await play(
      "app verdict\nsize 8x2\nexpect wireframe \(path) wide at type=Text text=\"+ ok\"\n")
    #expect(size.failures.count == 1)
    #expect(size.failures.first?.message.contains("not the size of") == true)
    #expect(size.failures.first?.expected == "8x1")
    #expect(size.failures.first?.actual == "4x1")

    let cells = try await play(
      "app verdict\nsize 8x2\nexpect wireframe \(path) wrong at type=Text text=\"+ ok\"\n"
    )
    #expect(cells.failures.first?.message.contains("differs at row 0, column 2") == true)
  }

  @Test
  func `a screen with something outside the wireframe fails and the region does not`()
    async throws
  {
    let path = try writePage(
      """
      ```wireframe 4x1 id=ok
      + ok
      ```
      """)

    let whole = try await play("app verdict\nsize 8x2\nexpect wireframe \(path) ok\n")
    #expect(whole.failures.count == 1)
    #expect(
      whole.failures.first?.message.contains("row 1, column 0 is outside the wireframe")
        == true)

    let region = try await play(
      "app verdict\nsize 8x2\nexpect wireframe \(path) ok at type=Text text=\"+ ok\"\n")
    #expect(region.failures.isEmpty)
  }

  @Test
  func `a styled grid is checked cell by cell under the probe theme`() async throws {
    let path = try writePage(Self.styledPage)

    let passing = try await play(
      probeHeader + "expect wireframe \(path) roles\n")
    #expect(passing.failures.isEmpty)

    let failing = try await play(
      probeHeader + "expect wireframe \(path) swapped\n")
    #expect(failing.failures.count == 1)
    #expect(
      failing.failures.first?.message.contains("style differs at row 0, column 0") == true
    )
    #expect(failing.failures.first?.expected == "fg=error")
    #expect(failing.failures.first?.actual == "fg=success")
  }

  @Test
  func `a styled grid is refused where the roles cannot be read`() async throws {
    let path = try writePage(Self.styledPage)

    let report = try await play(
      "app verdict\nsize 8x2\nexpect wireframe \(path) roles\n")

    #expect(report.failures.count == 1)
    #expect(report.failures.first?.message.contains("theme=probe") == true)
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
        == "b9f3ed46135fdaf9b8ef4f161074c772d0885b9b8b6890f5d52a534c33e0e4e0")
  }

  @Test
  func `a listed theme gives every colour but the program's own`() async throws {
    // Each slot is a colour of its own, and none is a colour of xterm's palette.
    let slots = (0..<16).map {
      "#" + String(0x40_4000 + 0x08_0800 * $0 + 0x11, radix: 16)
    }
    let theme = (["#302820", "#e0e8f0"] + slots).joined(separator: ",")
    func fills(_ theme: String) async throws -> [String] {
      var svg = ""
      let source = "app own\nsize 6x3\nterm colors=true theme=\(theme)\nshot own\n"
      _ = try await play(source) { svg = $0.svg }
      return svg.matches(of: /fill="(#[0-9a-f]{6})"/).map { String($0.1) }
    }
    let listed = try await fills(theme)
    let light = try await fills("light")

    #expect(listed.first == "#e0e8f0")
    #expect(listed.contains("#302820"))
    #expect(Set(listed).intersection(light) == ["#cd0000"])
    #expect(listed.contains(slots[1]))
  }

  @Test
  func `shot draws a toned word and an accent fill apart from plain text`() async throws {
    let scratch = try ScratchDirectory()
    let file = scratch.appending("tones.svg")

    let output = await HarnessCLI.run(
      arguments: ["shot", "tones", "8x3", "--svg", file, "--pretty"],
      registry: registry(), inputIsTerminal: false, outputIsTerminal: false,
      configuration: .default)
    let lines = try String(contentsOfFile: file, encoding: .utf8)
      .split(separator: "\n").map(String.init)
    func fill(of line: String?) -> String? {
      line?.firstMatch(of: /fill="(#[0-9a-f]{6})"/).map { String($0.1) }
    }
    let plain = fill(of: lines.first { $0.contains(">plain") })
    let live = fill(of: lines.first { $0.contains(">live") })
    let page = fill(of: lines.first { $0.hasPrefix("<rect width=") })
    let accent = fill(of: lines.first { $0.hasPrefix("<rect x=\"0\" y=\"40\"") })

    #expect(output.stdout == "plain\nlive\ngo\n")
    #expect(
      lines.first?.contains("width=\"80\" height=\"60\" viewBox=\"0 0 80 60\"") == true)
    #expect(plain == "#d4d4d4")
    #expect(live != nil && live != plain)
    #expect(accent != nil && accent != plain && accent != page && accent != live)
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
