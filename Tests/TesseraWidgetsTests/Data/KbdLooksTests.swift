import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

private let spelledOut: KindLooks = {
  var looks = KindLooks()
  looks.kbdAsciiWords = .spelledOut
  return looks
}()

/// Every key the key table spells with an abbreviation, and the ones it does not.
@MainActor
private func keys() -> some View {
  VStack(alignment: .leading, spacing: 0) {
    Kbd("ctrl", "backspace")
    Kbd("cmd", "delete")
    Kbd("pageup", "pagedown")
    Kbd("alt", "shift", "enter", "tab")
    Kbd("esc", "space", "home", "end", "up", "left")
  }
}

@MainActor
@Suite
struct `Kbd kind with ASCII key words spelled out` {
  @Test
  func `spells every abbreviated key in full under ASCII at 80 and 40 columns`()
    async throws
  {
    let picture = try await drawnPicture(
      keys().environment(\.kindLooks, spelledOut), columns: 80, rows: 5,
      profile: .ascii)
    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
       control   backspace
       command   delete
       pageup   pagedown
       alt   shift   enter   tab
       escape   space   home   end   ^   <
      """
    }
    let narrow = try await drawnPicture(
      keys().environment(\.kindLooks, spelledOut), columns: 40, rows: 5,
      profile: .ascii)
    assertInlineSnapshot(of: narrow.text, as: .lines) {
      """
       control   backspace
       command   delete
       pageup   pagedown
       alt   shift   enter   tab
       escape   space   home   end   ^   <
      """
    }
  }

  @Test
  func `spells out every abbreviated ASCII key word and no other`() {
    var spelled: [String: String] = [:]
    for id in KeyGlyph.ids {
      let short = KeyGlyph.label(id, in: .ascii)
      let full = KeyGlyph.label(id, in: .ascii, asciiWords: .spelledOut)
      if short != full {
        spelled[short] = full
      }
    }
    #expect(
      spelled == [
        "ctrl": "control", "cmd": "command", "esc": "escape", "bksp": "backspace",
        "del": "delete", "pgup": "pageup", "pgdn": "pagedown",
      ])
  }

  @Test
  func `spells the keys of a text's key span in full, and keeps the chord's plus`()
    async throws
  {
    let picture = try await drawnPicture(
      TesseraWidgets.Text([TextSpan("ctrl+backspace", tokens: [.key])])
        .environment(\.kindLooks, spelledOut),
      columns: 40, rows: 1, profile: .ascii)
    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
       control+backspace
      """
    }
  }

  @Test
  func `draws the key glyphs as before under Unicode and without colour`() async throws {
    let coloured = try await drawnPicture(
      keys().environment(\.kindLooks, spelledOut), columns: 40, rows: 5)
    let plain = try await drawnPicture(
      keys().environment(\.kindLooks, spelledOut), columns: 40, rows: 5, profile: .noColor
    )
    let standard = try await drawnPicture(
      keys().environment(\.kindLooks, KindLooks()), columns: 40, rows: 5)
    #expect(coloured.rows == standard.rows)
    #expect(plain.rows == standard.rows)
  }

  @Test
  func `breaks no invariant under ASCII at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: { keys().environment(\.kindLooks, spelledOut).kindLooksDrawing(.ascii) },
        columns: columns, rows: 5)
      #expect(errors(in: found).isEmpty, "\(found)")
    }
  }

  @Test
  func `keeps the short words in the default looks`() async throws {
    let picture = try await drawnPicture(
      keys().environment(\.kindLooks, KindLooks()), columns: 80, rows: 5, profile: .ascii)
    #expect(picture.rows[0] == " ctrl   bksp")
    #expect(picture.rows[2] == " pgup   pgdn")
  }
}
