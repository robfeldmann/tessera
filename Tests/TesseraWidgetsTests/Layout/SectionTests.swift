import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The core text view, which the Text page's kind of the same name would hide.
private typealias Text = TesseraCore.Text

@MainActor
@Suite
struct `Section drawing` {
  /// The page's default state: open with a styled head, collapsed, a head given as a view,
  /// and one with no fold.
  @ViewBuilder
  private var sections: some View {
    Col(spacing: .md) {
      Section([
        TextSpan("Environment", tokens: [.strong]), TextSpan(" 2", tokens: [.muted]),
      ]) {
        Text("PATH /usr/bin")
        Text("HOME /Users/dev")
      }
      .collapsible()
      .collapsed(false)
      Section("Collapsed section") { Text("hidden while collapsed") }
        .collapsible()
        .collapsed()
      Section {
        Text("the head child is a node")
      } header: {
        Text("Head as a node")
      }
      .collapsible()
      Section("Plain section") { Text("a section with no fold") }
    }
  }

  @Test
  func `the states draw as the page draws them at 80 columns`() throws {
    #expect(
      drawnText(sections, columns: 80, rows: 11)
        == """
        ▾ Environment 2
        │ PATH /usr/bin
        │ HOME /Users/dev

        ▸ Collapsed section

        ▾ Head as a node
        │ the head child is a node

        ▾ Plain section
        │ a section with no fold
        """)
  }

  @Test
  func `the states draw the same at 40 columns`() throws {
    #expect(
      drawnText(sections, columns: 40, rows: 11)
        == drawnText(sections, columns: 80, rows: 11))
  }

  @Test
  func `a body wraps inside the rule`() {
    let section = Section("Notes") {
      Text("A section's body is set in past a rule.")
    }
    #expect(
      drawnText(section, columns: 40, rows: 3)
        == """
        ▾ Notes
        │ A section's body is set in past a
        │ rule.
        """)
    #expect(
      drawnText(section, columns: 80, rows: 2)
        == """
        ▾ Notes
        │ A section's body is set in past a rule.
        """)
  }

  @Test
  func `a body fills the width past the rule`() {
    let section = Section("Status") {
      Col(alignment: .stretch) {
        Row {
          Text("api")
          Text("up")
        }
        .justify(.between)
      }
    }
    #expect(
      drawnText(section, columns: 20, rows: 2)
        == """
        ▾ Status
        │ api             up
        """)
  }

  @Test
  func `a folded section draws its head alone and the next one follows at once`() {
    let view = Col(spacing: .none) {
      Section("Notes") { Text("body") }
      Section("Thinking…") { Text("hidden") }.collapsible().collapsed()
      Text("after")
    }
    #expect(
      drawnText(view, columns: 30, rows: 4)
        == """
        ▾ Notes
        │ body
        ▸ Thinking…
        after
        """)
  }

  @Test
  func `no colour keeps the glyphs and the styles carry the roles`() async throws {
    let picture = try await drawnPicture(
      Section([
        TextSpan("Environment", tokens: [.strong]), TextSpan(" 2", tokens: [.muted]),
      ]) {
        Text("PATH /usr/bin")
      }
      .collapsible(),
      columns: 30, rows: 3, profile: .noColor)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ▾ Environment 2
      │ PATH /usr/bin
      ── style ──
      A.BBBBBBBBBBBAA
      A
      ── legend ──
      .  default
      A  dim
      B  bold

      """
    }
  }

  @Test
  func `the colour tier draws the chevron muted and the rule in the border role`()
    async throws
  {
    let picture = try await drawnPicture(
      Section([
        TextSpan("Environment", tokens: [.strong]), TextSpan(" 2", tokens: [.muted]),
      ]) {
        Text("PATH /usr/bin")
      }
      .collapsible(),
      columns: 30, rows: 3, profile: .roles)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ▾ Environment 2
      │ PATH /usr/bin
      ── style ──
      A.BBBBBBBBBBBAA
      C
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=primary bold
      C  fg=border

      """
    }
  }

  @Test
  func `ascii folds the chevron to a sign and the rule to a bar`() async throws {
    let picture = try await drawnPicture(
      Col(spacing: .none) {
        Section("Open") { Text("body") }.collapsible()
        Section("Folded") { Text("hidden") }.collapsible().collapsed()
      },
      columns: 30, rows: 4, profile: .ascii)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      - Open
      | body
      + Folded
      ── style ──
      A
      B
      A
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=border

      """
    }
  }
}
