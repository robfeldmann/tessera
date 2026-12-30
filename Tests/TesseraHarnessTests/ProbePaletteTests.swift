import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalANSI
import TesseraTerminalInput
import Testing

@testable import TesseraHarness

/// One solid fill per foreground role, one per row, and a plain line below them.
private final class FillsApp: Application {
  static let roles = StyleRole.allCases.filter { !$0.isFill }

  var body: some View {
    EnvironmentReader { environment in
      let roles = environment.styleRoles
      VStack(spacing: 0) {
        ForEach(Array(Self.roles.enumerated()), id: \.offset) { _, role in
          TextRows("ok", style: roles.solid(role))
        }
        TextRows("plain")
      }
    }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private func report(_ statements: [String]) async throws -> ScenarioReport {
  var registry = ApplicationRegistry()
  registry.register("fills", viewports: [.desktop]) { FillsApp() }
  let source =
    "app fills\nsize 6x\(FillsApp.roles.count + 1)\n"
    + "term colors=true theme=probe\n" + statements.joined(separator: "\n") + "\n"
  let scenario = try ScenarioParser.parse(source, file: "t.scn", knownApps: ["fills"])
  return await ScenarioPlayer.run(scenario, name: "t.scn", registry: registry)
}

@MainActor
struct ProbePaletteTests {
  @Test
  func `every role maps back from its own colour to its own name`() {
    let palette = ProbePalette.shared
    let roles = ProbePalette.roles(for: ProbePalette.inputs)
    var seen: Set<String> = []
    for role in StyleRole.allCases {
      let style = roles[role]
      let color = role.isFill ? style.background : style.foreground
      guard case .rgb(let red, let green, let blue) = color else {
        Issue.record("`\(role.tokenName)` has no colour of its own: \(color)")
        continue
      }
      #expect(
        palette.name(of: .rgb(red, green, blue)) == role.tokenName,
        "`\(role.tokenName)` is not named by its own colour")
      seen.insert(role.tokenName)
      if !role.isFill, case .rgb(let r, let g, let b) = roles.faint(role).background {
        #expect(
          palette.name(of: .rgb(r, g, b)) == "faint(\(role.tokenName))",
          "`faint(\(role.tokenName))` is not named by its fill")
      }
    }
    #expect(seen.count == StyleRole.allCases.count)
    #expect(ProbePalette.names.isSuperset(of: seen))
  }

  @Test
  func `the label of a solid fill is the contrast colour for every foreground role`()
    async throws
  {
    let roles = ProbePalette.roles(for: ProbePalette.inputs)
    var statements: [String] = []
    for (row, role) in FillsApp.roles.enumerated() {
      let style = roles.solid(role)
      guard style.background != .default else { continue }
      statements.append("expect cell \(row),0 fg=contrast bg=\(role.tokenName) bold")
    }
    #expect(statements.count > 10)
    let result = try await report(statements)
    #expect(result.failures.isEmpty, "\(result.failures.map(\.message))")
  }

  @Test
  func `text in the default foreground is primary and is also the default`() async throws
  {
    let row = FillsApp.roles.count
    let result = try await report([
      "expect cell \(row),0 fg=primary",
      "expect cell \(row),0 fg=default",
      "expect cell \(row),0 bg=default",
      "expect cell \(row),0 default",
    ])
    #expect(result.failures.isEmpty, "\(result.failures.map(\.message))")
  }

  @Test
  func `a fill is not the default foreground`() async throws {
    let result = try await report(["expect cell 0,0 fg=primary"])
    #expect(result.failures.count == 1)
  }
}
