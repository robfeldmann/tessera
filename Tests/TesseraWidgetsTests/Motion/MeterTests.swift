import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A glyph set a shape draws in: `NO_COLOR` keeps the Unicode glyphs.
private struct Glyphs: CustomTestStringConvertible, Sendable {
  var testDescription: String { "\(profile)" }
  var profile: PictureProfile
  var fill: Character
  var track: Character
  var slimFill: Character
  var slimTrack: Character
  var tick: Character
  var unknown: Character
  var lit: Character
  var unlit: Character
  var hatch: Character
  var step: Character
  var unstep: Character
  var rings: [Character]
  var warn: String
  var bad: String
}

private let glyphSets = [
  Glyphs(
    profile: .unicode, fill: "█", track: "░", slimFill: "━", slimTrack: "─", tick: "│",
    unknown: "╌", lit: "■", unlit: "□", hatch: "▒", step: "▮", unstep: "▯",
    rings: ["○", "◔", "◑", "◕", "●"], warn: "⚠", bad: "✘"),
  Glyphs(
    profile: .noColor, fill: "█", track: "░", slimFill: "━", slimTrack: "─", tick: "│",
    unknown: "╌", lit: "■", unlit: "□", hatch: "▒", step: "▮", unstep: "▯",
    rings: ["○", "◔", "◑", "◕", "●"], warn: "⚠", bad: "✘"),
  Glyphs(
    profile: .ascii, fill: "#", track: ".", slimFill: "=", slimTrack: "-", tick: "|",
    unknown: "-", lit: "#", unlit: ".", hatch: "/", step: "#", unstep: ".",
    rings: [".", ":", "o", "O", "@"], warn: "[!]", bad: "[!!]"),
]

/// A value, and the fraction a shape shows for it: 0 and 1, a fraction between cells, and
/// a value below 0 and one above 1, which clamp.
private let values: [(value: Double, fraction: Double)] = [
  (0, 0), (1, 1), (0.37, 0.37), (-0.5, 0), (1.5, 1),
]

private func cells(_ fraction: Double, of count: Int) -> Int {
  Int((min(max(fraction, 0), 1) * Double(count)).rounded())
}

/// A bar `width` cells wide, filling `round(fraction × width)` of them.
private func bar(_ width: Int, _ fraction: Double, fill: Character, track: Character)
  -> String
{
  let filled = cells(fraction, of: width)
  return String(repeating: fill, count: filled)
    + String(repeating: track, count: width - filled)
}

/// A row of `columns` cells: a bar, then each of `texts` after one blank cell.
private func row(
  columns: Int, fraction: Double, fill: Character, track: Character, _ texts: [String]
) -> String {
  let used = texts.reduce(0) { $0 + $1.count + 1 }
  return ([bar(columns - used, fraction, fill: fill, track: track)] + texts).joined(
    separator: " ")
}

@MainActor
@Suite
struct `Meter kind` {
  @Test(arguments: [80, 40], glyphSets)
  fileprivate func `draws a bar filling round(value × cells) cells and clamps the value`(
    columns: Int, glyphs: Glyphs
  ) async throws {
    for (value, fraction) in values {
      let bare = try await drawnPicture(
        Meter(value), columns: columns, rows: 1, profile: glyphs.profile)
      #expect(
        bare.text == bar(columns, fraction, fill: glyphs.fill, track: glyphs.track),
        "\(value) of \(columns)")
      let labelled = try await drawnPicture(
        Meter(value).label("40%").total("512G"), columns: columns, rows: 1,
        profile: glyphs.profile)
      #expect(
        labelled.text
          == row(
            columns: columns, fraction: fraction, fill: glyphs.fill, track: glyphs.track,
            ["40%", "512G"]),
        "\(value) of \(columns)")
    }
  }

  @Test(arguments: [80, 40], glyphSets)
  fileprivate func `draws a small bar by glyph and a large bar two rows tall`(
    columns: Int, glyphs: Glyphs
  ) async throws {
    for (value, fraction) in values {
      let small = try await drawnPicture(
        Meter(value).size(.sm).label("sm"), columns: columns, rows: 1,
        profile: glyphs.profile)
      #expect(
        small.text
          == row(
            columns: columns, fraction: fraction, fill: glyphs.slimFill,
            track: glyphs.slimTrack, ["sm"]))
      let large = try await drawnPicture(
        Meter(value).size(.lg).label("lg"), columns: columns, rows: 2,
        profile: glyphs.profile)
      let width = columns - 3
      #expect(
        large.rows == [
          bar(width, fraction, fill: glyphs.fill, track: glyphs.track) + " lg",
          bar(width, fraction, fill: glyphs.fill, track: glyphs.track),
        ], "\(value) of \(columns)")
    }
  }

  @Test(arguments: [80, 40], glyphSets)
  fileprivate func `draws the level mark before the label in every tier`(
    columns: Int, glyphs: Glyphs
  ) async throws {
    let thresholds = Thresholds(warn: 0.8, bad: 0.95)
    for (value, mark) in [
      (0.79, nil), (0.8, glyphs.warn), (0.94, glyphs.warn), (0.95, glyphs.bad),
      (1.5, glyphs.bad),
    ] as [(Double, String?)] {
      let picture = try await drawnPicture(
        Meter(value).thresholds(thresholds).label("q"), columns: columns, rows: 1,
        profile: glyphs.profile)
      #expect(
        picture.text
          == row(
            columns: columns, fraction: value, fill: glyphs.fill, track: glyphs.track,
            (mark.map { [$0] } ?? []) + ["q"]),
        "\(value) of \(columns)")
    }
  }

  @Test
  func `draws the fill in the level's role and a tone over it`() async throws {
    let thresholds = Thresholds(warn: 0.5, bad: 0.9)
    let picture = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        Meter(0.4).thresholds(thresholds)
        Meter(0.6).thresholds(thresholds)
        Meter(0.95).thresholds(thresholds)
        Meter(0.95).thresholds(thresholds).tone(.success)
      },
      columns: 8, rows: 4)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ███░░░░░
      █████░░░
      ████████
      ████████
      ── style ──
      AAABBBBB
      CCCCCBBB
      DDDDDDDD
      EEEEEEEE
      ── legend ──
      .  default
      A  fg=accent
      B  fg=border
      C  fg=warning
      D  fg=error
      E  fg=success

      """
    }
  }

  @Test
  func `draws no level mark when a tone overrides the level`() async throws {
    let picture = try await drawnPicture(
      Meter(0.93).thresholds(Thresholds(warn: 0.5, bad: 0.9)).label("q").tone(.success),
      columns: 12, rows: 1)
    #expect(picture.text == "█████████░ q")
  }

  @Test
  func `rounds stacked parts cumulatively so they sum to the rounded total`() async throws
  {
    let parts = [
      MeterPart(0.33, token: .success), MeterPart(0.33, token: .warning),
      MeterPart(0.34, token: .error),
    ]
    let picture = try await drawnPicture(Meter(parts: parts), columns: 10, rows: 1)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ██████████
      ── style ──
      AAABBBBCCC
      ── legend ──
      .  default
      A  fg=success
      B  fg=warning
      C  fg=error

      """
    }
  }

  @Test
  func `cuts a part that would pass the whole`() async throws {
    let parts = [MeterPart(0.6, token: .success), MeterPart(0.6, token: .error)]
    let picture = try await drawnPicture(Meter(parts: parts), columns: 10, rows: 1)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ██████████
      ── style ──
      AAAAAABBBB
      ── legend ──
      .  default
      A  fg=success
      B  fg=error

      """
    }
  }

  @Test
  func `draws a part with the track token as a gap and a hatched part in its role`()
    async throws
  {
    let parts = [
      MeterPart(0.3, token: .success), MeterPart(0.2, token: "track"),
      MeterPart(0.2, token: .warning, hatch: true),
    ]
    for glyphs in glyphSets {
      let picture = try await drawnPicture(
        Meter(parts: parts), columns: 10, rows: 1, profile: glyphs.profile)
      #expect(
        picture.text
          == String(repeating: glyphs.fill, count: 3)
          + String(repeating: glyphs.track, count: 2)
          + String(repeating: glyphs.hatch, count: 2)
          + String(repeating: glyphs.track, count: 3))
    }
    let picture = try await drawnPicture(Meter(parts: parts), columns: 10, rows: 1)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ███░░▒▒░░░
      ── style ──
      AAABBCCBBB
      ── legend ──
      .  default
      A  fg=success
      B  fg=border
      C  fg=warning

      """
    }
  }

  @Test(arguments: glyphSets)
  fileprivate func `draws a tick at floor(at × cells) over the track or the fill`(
    glyphs: Glyphs
  ) async throws {
    let f = glyphs.fill
    let t = glyphs.track
    let k = glyphs.tick
    // value, mark position, and the ten cells: the tick takes cell floor(at × 10).
    let cases: [(Double, Double, String)] = [
      (0.5, 0.5, "\(f)\(f)\(f)\(f)\(f)\(k)\(t)\(t)\(t)\(t)"),
      (0.5, 0.27, "\(f)\(f)\(k)\(f)\(f)\(t)\(t)\(t)\(t)\(t)"),
      (0, 0.99, "\(t)\(t)\(t)\(t)\(t)\(t)\(t)\(t)\(t)\(k)"),
      (0, 0, "\(k)\(t)\(t)\(t)\(t)\(t)\(t)\(t)\(t)\(t)"),
    ]
    for (value, at, expected) in cases {
      let picture = try await drawnPicture(
        Meter(value).marks([MeterMark(at: at)]), columns: 10, rows: 1,
        profile: glyphs.profile)
      #expect(picture.text == expected, "\(at)")
    }
  }

  @Test
  func `draws a tick in the mark's tone, and in secondary without one`() async throws {
    let picture = try await drawnPicture(
      Meter(0).marks([MeterMark(at: 0.2, tone: .error), MeterMark(at: 0.7)]),
      columns: 10, rows: 1)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ░░│░░░░│░░
      ── style ──
      AABAAAACAA
      ── legend ──
      .  default
      A  fg=border
      B  fg=error
      C  fg=secondary

      """
    }
  }

  @Test(arguments: glyphSets)
  fileprivate func `draws a mark's icon with a blank cell either side`(glyphs: Glyphs)
    async throws
  {
    let icon = glyphs.profile == .ascii ? "!" : "ϟ"
    let picture = try await drawnPicture(
      Meter(0.5).marks([MeterMark(at: 0.5, icon: .bolt)]), columns: 10, rows: 1,
      profile: glyphs.profile)
    #expect(
      picture.text
        == String(repeating: glyphs.fill, count: 4) + " \(icon) "
        + String(repeating: glyphs.track, count: 3))
  }

  @Test(arguments: [80, 40], glyphSets)
  fileprivate func `draws an unknown level as a dashed track and the label`(
    columns: Int, glyphs: Glyphs
  ) async throws {
    let picture = try await drawnPicture(
      Meter().label("waiting"), columns: columns, rows: 1, profile: glyphs.profile)
    #expect(
      picture.text
        == String(repeating: glyphs.unknown, count: columns - 8) + " waiting")
  }

  @Test(arguments: [80, 40], glyphSets)
  fileprivate func `draws a ring as one quarter glyph at every size`(
    columns: Int, glyphs: Glyphs
  ) async throws {
    for size in [MeterSize.sm, .md, .lg] {
      for (value, quarters) in [
        (0.0, 0), (1.0, 4), (0.37, 1), (0.62, 2), (-0.5, 0), (1.5, 4), (0.75, 3),
      ] as [(Double, Int)] {
        let picture = try await drawnPicture(
          Meter(value).size(size).label("r").meterStyle(.ring), columns: columns, rows: 1,
          profile: glyphs.profile)
        #expect(picture.text == "\(glyphs.rings[quarters]) r", "\(value) \(size)")
      }
    }
  }

  @Test
  func `draws a ring with no marks in the largest part's role`() async throws {
    let parts = [MeterPart(0.2, token: .success), MeterPart(0.5, token: .error)]
    let picture = try await drawnPicture(
      Meter(parts: parts).marks([MeterMark(at: 0.5)]).meterStyle(.ring), columns: 3,
      rows: 1)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ◕
      ── style ──
      A
      ── legend ──
      .  default
      A  fg=error

      """
    }
  }

  @Test(arguments: [80, 40], glyphSets)
  fileprivate func `draws blocks as a grid of 2, 5 or 10 rows lit row by row`(
    columns: Int, glyphs: Glyphs
  ) async throws {
    for (size, rows) in [(MeterSize.sm, 2), (.md, 5), (.lg, 10)] {
      for (value, fraction) in values {
        let picture = try await drawnPicture(
          Meter(value).size(size).label("b").meterStyle(.blocks), columns: columns,
          rows: rows,
          profile: glyphs.profile)
        let lit = cells(fraction, of: rows * 10)
        var expected: [String] = []
        for r in 0..<rows {
          let line = (0..<10).map { c in
            r * 10 + c < lit ? String(glyphs.lit) : String(glyphs.unlit)
          }.joined(separator: " ")
          expected.append(r == 0 ? line + " b" : line)
        }
        #expect(picture.rows == expected, "\(value) \(size)")
      }
    }
  }

  @Test(arguments: [80, 40], glyphSets)
  fileprivate func `draws steps as one row of exactly that many slim cells`(
    columns: Int, glyphs: Glyphs
  ) async throws {
    for steps in [1, 5, 20, 0, 30] {
      let count = min(max(steps, 1), 20)
      for (value, fraction) in values {
        let picture = try await drawnPicture(
          Meter(value).steps(steps).label("s").meterStyle(.blocks), columns: columns,
          rows: 1,
          profile: glyphs.profile)
        let lit = cells(fraction, of: count)
        #expect(
          picture.text
            == String(repeating: glyphs.step, count: lit)
            + String(repeating: glyphs.unstep, count: count - lit) + " s",
          "\(value) steps \(steps)")
      }
    }
  }

  @Test
  func `keeps a bar at least 8 cells wide and measures it with its texts`() {
    #expect(measuredSize(Meter(0.5), ProposedSize(width: 0, height: nil)).columns == 8)
    #expect(measuredSize(Meter(0.5), ProposedSize(width: nil, height: nil)).columns == 8)
    #expect(
      measuredSize(Meter(0.5).label("ab"), ProposedSize(width: nil, height: nil)).columns
        == 11)
    #expect(
      measuredSize(Meter(0.5).label("ab"), ProposedSize(width: 40, height: nil)).columns
        == 40)
    #expect(
      measuredSize(Meter(0.5).size(.lg), ProposedSize(width: 40, height: nil)).rows == 2)
  }

  @Test
  func `draws the first cells of a bar and a ring at a width of 1`() async throws {
    for (value, expected) in [(0.0, "░"), (1.0, "█"), (-1.0, "░")] {
      let picture = try await drawnPicture(Meter(value).label("x"), columns: 1, rows: 1)
      #expect(picture.text == expected, "\(value)")
    }
    let ring = try await drawnPicture(Meter(0.5).meterStyle(.ring), columns: 1, rows: 1)
    #expect(ring.text == "◑")
    let unknown = try await drawnPicture(Meter(), columns: 1, rows: 1)
    #expect(unknown.text == "╌")
  }

  @Test
  func `draws the label and the total in secondary after one blank cell each`()
    async throws
  {
    let picture = try await drawnPicture(
      Meter(0.5).label("84%").total("512G"), columns: 20, rows: 1)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ██████░░░░░ 84% 512G
      ── style ──
      AAAAAABBBBB.CCC.CCCC
      ── legend ──
      .  default
      A  fg=accent
      B  fg=border
      C  fg=secondary

      """
    }
  }

  @Test
  func `leaves a track part out of the ring's turn and out of its role`() async throws {
    let parts = [MeterPart(0.5, token: .info), MeterPart(0.5, token: "track")]
    let half = try await drawnPicture(
      Meter(parts: parts).meterStyle(.ring), columns: 1, rows: 1)
    #expect(half.text == "◑")
    let wide = [MeterPart(0.3, token: .success), MeterPart(0.6, token: "track")]
    let role = try await drawnPicture(
      Meter(parts: wide).meterStyle(.ring), columns: 1, rows: 1)
    #expect(role.text == "◔")
    #expect(role.styles.contains("fg=success"))
  }

  @Test
  func `leaves a track part out of the level the thresholds read`() async throws {
    let parts = [MeterPart(0.5, token: .success), MeterPart(0.5, token: "track")]
    for columns in [80, 40] {
      let picture = try await drawnPicture(
        Meter(parts: parts).thresholds(Thresholds(warn: 0.8, bad: 0.95)),
        columns: columns,
        rows: 1)
      #expect(
        picture.text
          == String(repeating: "█", count: columns / 2)
          + String(repeating: "░", count: columns - columns / 2))
    }
  }

  @Test(arguments: [80, 40], glyphSets)
  fileprivate func `NaN fills nothing and infinity fills everything`(
    columns: Int, glyphs: Glyphs
  ) async throws {
    let thresholds = Thresholds(warn: 0.5, bad: 0.9)
    for (value, fraction, mark) in [
      (Double.nan, 0.0, nil), (.infinity, 1.0, glyphs.bad), (-.infinity, 0.0, nil),
    ] as [(Double, Double, String?)] {
      let bar = try await drawnPicture(
        Meter(value).thresholds(thresholds), columns: columns, rows: 1,
        profile: glyphs.profile)
      #expect(
        bar.text
          == row(
            columns: columns, fraction: fraction, fill: glyphs.fill, track: glyphs.track,
            mark.map { [$0] } ?? []),
        "\(value)")
      let ring = try await drawnPicture(
        Meter(value).meterStyle(.ring), columns: 1, rows: 1, profile: glyphs.profile)
      #expect(ring.text == String(glyphs.rings[fraction == 1 ? 4 : 0]), "\(value)")
    }
  }
}
