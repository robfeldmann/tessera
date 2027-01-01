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
struct `Gauge kind` {
  @Test(arguments: [80, 40], glyphSets)
  fileprivate func `draws a bar filling round(value × cells) cells and clamps the value`(
    columns: Int, glyphs: Glyphs
  ) async throws {
    for (value, fraction) in values {
      let bare = try await drawnPicture(
        Gauge(value: value), columns: columns, rows: 1, profile: glyphs.profile)
      #expect(
        bare.text == bar(columns, fraction, fill: glyphs.fill, track: glyphs.track),
        "\(value) of \(columns)")
      let labelled = try await drawnPicture(
        Gauge(value: value).currentValueLabel("40%").total("512G"), columns: columns,
        rows: 1,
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
        Gauge(value: value).controlSize(.sm).currentValueLabel("sm"), columns: columns,
        rows: 1,
        profile: glyphs.profile)
      #expect(
        small.text
          == row(
            columns: columns, fraction: fraction, fill: glyphs.slimFill,
            track: glyphs.slimTrack, ["sm"]))
      let large = try await drawnPicture(
        Gauge(value: value).controlSize(.lg).currentValueLabel("lg"), columns: columns,
        rows: 2,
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
        Gauge(value: value).thresholds(thresholds).currentValueLabel("q"),
        columns: columns, rows: 1,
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
        Gauge(value: 0.4).thresholds(thresholds)
        Gauge(value: 0.6).thresholds(thresholds)
        Gauge(value: 0.95).thresholds(thresholds)
        Gauge(value: 0.95).thresholds(thresholds).tone(.success)
      },
      columns: 8, rows: 4)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ███░░░░░
      ████░░ ⚠
      ██████ ✘
      ████████
      ── style ──
      AAABBBBB
      CCCCBB.C
      DDDDDD.D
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
      Gauge(value: 0.93).thresholds(Thresholds(warn: 0.5, bad: 0.9)).currentValueLabel(
        "q"
      ).tone(
        .success),
      columns: 12, rows: 1)
    #expect(picture.text == "█████████░ q")
  }

  @Test
  func `rounds stacked parts cumulatively so they sum to the rounded total`() async throws
  {
    let parts = [
      GaugePart(0.33, token: .success), GaugePart(0.33, token: .warning),
      GaugePart(0.34, token: .error),
    ]
    let picture = try await drawnPicture(Gauge(parts: parts), columns: 10, rows: 1)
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
    let parts = [GaugePart(0.6, token: .success), GaugePart(0.6, token: .error)]
    let picture = try await drawnPicture(Gauge(parts: parts), columns: 10, rows: 1)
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
      GaugePart(0.3, token: .success), GaugePart(0.2, token: "track"),
      GaugePart(0.2, token: .warning, hatch: true),
    ]
    for glyphs in glyphSets {
      let picture = try await drawnPicture(
        Gauge(parts: parts), columns: 10, rows: 1, profile: glyphs.profile)
      #expect(
        picture.text
          == String(repeating: glyphs.fill, count: 3)
          + String(repeating: glyphs.track, count: 2)
          + String(repeating: glyphs.hatch, count: 2)
          + String(repeating: glyphs.track, count: 3))
    }
    let picture = try await drawnPicture(Gauge(parts: parts), columns: 10, rows: 1)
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
        Gauge(value: value).marks([GaugeMark(at: at)]), columns: 10, rows: 1,
        profile: glyphs.profile)
      #expect(picture.text == expected, "\(at)")
    }
  }

  @Test
  func `draws a tick in the mark's tone, and in secondary without one`() async throws {
    let picture = try await drawnPicture(
      Gauge(value: 0).marks([GaugeMark(at: 0.2, tone: .error), GaugeMark(at: 0.7)]),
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
      Gauge(value: 0.5).marks([GaugeMark(at: 0.5, icon: .bolt)]), columns: 10, rows: 1,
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
      Gauge(value: nil).currentValueLabel("waiting"), columns: columns, rows: 1,
      profile: glyphs.profile)
    #expect(
      picture.text
        == String(repeating: glyphs.unknown, count: columns - 8) + " waiting")
  }

  @Test(arguments: [80, 40], glyphSets)
  fileprivate func `draws a ring as one quarter glyph at every size`(
    columns: Int, glyphs: Glyphs
  ) async throws {
    for size in [ControlSize.xs, .sm, .md, .lg] {
      for (value, quarters) in [
        (0.0, 0), (1.0, 4), (0.37, 1), (0.62, 2), (-0.5, 0), (1.5, 4), (0.75, 3),
      ] as [(Double, Int)] {
        let picture = try await drawnPicture(
          Gauge(value: value).controlSize(size).currentValueLabel("r").gaugeStyle(.ring),
          columns: columns, rows: 1,
          profile: glyphs.profile)
        #expect(picture.text == "\(glyphs.rings[quarters]) r", "\(value) \(size)")
      }
    }
  }

  @Test
  func `draws a ring with no marks in the largest part's role`() async throws {
    let parts = [GaugePart(0.2, token: .success), GaugePart(0.5, token: .error)]
    let picture = try await drawnPicture(
      Gauge(parts: parts).marks([GaugeMark(at: 0.5)]).gaugeStyle(.ring), columns: 3,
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
    for (size, rows) in [(ControlSize.sm, 2), (.md, 5), (.lg, 10)] {
      for (value, fraction) in values {
        let picture = try await drawnPicture(
          Gauge(value: value).controlSize(size).currentValueLabel("b").gaugeStyle(
            .blocks),
          columns: columns,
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
          Gauge(value: value).steps(steps).currentValueLabel("s").gaugeStyle(.blocks),
          columns: columns,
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
  func `measures the level, parts, thresholds and marks in the units of its range`()
    async throws
  {
    let thresholds = Thresholds(warn: 6, bad: 7)
    let ranged = try await drawnPicture(
      Gauge(value: 6.5, in: 4...9)
        .thresholds(thresholds)
        .marks([GaugeMark(at: 8)]),
      columns: 20, rows: 1)
    let same = try await drawnPicture(
      Gauge(value: 0.5)
        .thresholds(Thresholds(warn: 0.4, bad: 0.6))
        .marks([GaugeMark(at: 0.8)]),
      columns: 20, rows: 1)
    #expect(ranged.text == same.text)
    #expect(ranged.styles == same.styles)

    let parts = try await drawnPicture(
      Gauge(parts: [GaugePart(2), .gap(1), GaugePart(1)], in: 0...4)
        .thresholds(Thresholds(warn: 3)),
      columns: 20, rows: 1)
    let fractions = try await drawnPicture(
      Gauge(parts: [GaugePart(0.5), .gap(0.25), GaugePart(0.25)])
        .thresholds(Thresholds(warn: 0.75)),
      columns: 20, rows: 1)
    #expect(parts.text == fractions.text)
    #expect(parts.styles == fractions.styles)
  }

  @Test
  func `draws something for any level and range`() async throws {
    let cases: [(Gauge, String)] = [
      (Gauge(value: -3, in: 0...8), "░░░░░░░░"),
      (Gauge(value: 30, in: 0...8), "████████"),
      (Gauge(value: .nan), "░░░░░░░░"),
      (Gauge(value: .infinity), "████████"),
      (Gauge(value: -.infinity), "░░░░░░░░"),
      (Gauge(value: 4, in: 5...5), "░░░░░░░░"),
      (Gauge(value: 5, in: 5...5), "░░░░░░░░"),
      (Gauge(value: 6, in: 5...5), "████████"),
      (Gauge(value: 1, in: 0...Double.infinity), "░░░░░░░░"),
      (Gauge(parts: [GaugePart(.nan), GaugePart(.infinity)]), "████████"),
      (
        Gauge(value: 0.5)
          .thresholds(Thresholds(warn: .nan, bad: .infinity))
          .marks([GaugeMark(at: .nan)]),
        "│███░░░░"
      ),
    ]
    for (index, (gauge, drawn)) in cases.enumerated() {
      let picture = try await drawnPicture(gauge, columns: 8, rows: 1)
      #expect(picture.text == drawn, "case \(index)")
    }
  }

  @Test
  func `writes its title after the shape, as its label`() async throws {
    let titled = try await drawnPicture(
      Gauge("Memory", value: 2, in: 0...4), columns: 20, rows: 1)
    let labelled = try await drawnPicture(
      Gauge(value: 0.5).currentValueLabel("Memory"), columns: 20, rows: 1)
    #expect(titled.text == labelled.text)
    let parts = try await drawnPicture(
      Gauge("Disk", parts: [GaugePart(0.5)]), columns: 20, rows: 1)
    #expect(parts.text.hasSuffix(" Disk"))
  }

  @Test
  func `keeps a bar at least 8 cells wide and measures it with its texts`() {
    #expect(
      measuredSize(Gauge(value: 0.5), ProposedSize(width: 0, height: nil)).columns == 8)
    #expect(
      measuredSize(Gauge(value: 0.5), ProposedSize(width: nil, height: nil)).columns == 8)
    #expect(
      measuredSize(
        Gauge(value: 0.5).currentValueLabel("ab"), ProposedSize(width: nil, height: nil)
      )
      .columns
        == 11)
    #expect(
      measuredSize(
        Gauge(value: 0.5).currentValueLabel("ab"), ProposedSize(width: 40, height: nil)
      )
      .columns
        == 40)
    #expect(
      measuredSize(
        Gauge(value: 0.5).controlSize(.lg), ProposedSize(width: 40, height: nil)
      ).rows == 2)
  }

  @Test
  func `draws a ring where a bar has too few cells to show the level`() async throws {
    for (value, glyph) in [(0.0, "○"), (0.5, "◑"), (1.0, "●"), (-1.0, "○")] {
      let picture = try await drawnPicture(
        Gauge(value: value).currentValueLabel("x"), columns: 1, rows: 1)
      #expect(picture.text == glyph, "\(value)")
    }
    // An unknown level has no share to cut off, so its track stays.
    let unknown = try await drawnPicture(Gauge(value: nil), columns: 1, rows: 1)
    #expect(unknown.text == "╌")
  }

  @Test
  func `sends its level, parts, thresholds and marks as fractions of its range`() {
    let gauge = Gauge(parts: [GaugePart(1), .gap(2)], value: 6.5, in: 4...9)
      .thresholds(Thresholds(warn: 6, bad: 8))
      .marks([GaugeMark(at: 7)])
    #expect(gauge.value == 0.5)
    #expect(gauge.parts.map(\.value) == [0.2, 0.4])
    #expect(gauge.thresholds?.warn == 0.4)
    #expect(gauge.thresholds?.bad == 0.8)
    #expect(gauge.marks.map(\.at) == [0.6])
  }

  @Test
  func `takes the middle of a range wider than a number holds as half`() {
    let widest = Double.greatestFiniteMagnitude
    #expect(Gauge(value: 0, in: -widest...widest).value == 0.5)
  }

  @Test
  func `never reaches a threshold that is not a finite number`() async throws {
    let gauges = [
      Gauge(value: 0.5).thresholds(Thresholds(warn: -.infinity, bad: -.infinity)),
      Gauge(value: .infinity).thresholds(Thresholds(warn: .infinity, bad: .infinity)),
    ]
    for gauge in gauges {
      #expect(gauge.thresholds?.warn == nil)
      #expect(gauge.thresholds?.bad == nil)
      let picture = try await drawnPicture(gauge, columns: 12, rows: 1)
      #expect(
        !picture.text.contains("⚠") && !picture.text.contains("✘"), "\(picture.text)")
    }
  }

  @Test
  func `counts a part that is negative or not a number as nothing`() async throws {
    for (parts, level) in [
      ([GaugePart(.nan), GaugePart(7)], 0.875),
      ([GaugePart(6), GaugePart(-6), GaugePart(1)], 0.875),
    ] {
      let gauge = Gauge(parts: parts, in: 0...8).thresholds(Thresholds(warn: 5))
      #expect(gauge.parts.map(\.value).reduce(0, +) == level)
      let bar = try await drawnPicture(gauge, columns: 10, rows: 1)
      #expect(bar.text == "███████░ ⚠")
      let ring = try await drawnPicture(gauge.gaugeStyle(.ring), columns: 10, rows: 1)
      #expect(ring.text == "● ⚠", "\(level)")
    }
  }

  @Test
  func `draws its marks over the dashes of an unknown level`() async throws {
    let picture = try await drawnPicture(
      Gauge(value: nil).marks([GaugeMark(at: 0.5)]), columns: 10, rows: 1)
    #expect(picture.text == "╌╌╌╌╌│╌╌╌╌")
  }

  @Test
  func `writes every line of a title where there are rows for them`() async throws {
    let picture = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) { Gauge("two\nlines", value: 0.5) },
      columns: 30, rows: 2)
    #expect(
      picture.text == "████████████░░░░░░░░░░░░ two\n                         lines")
  }

  @Test
  func `keeps a ring beside a title that wraps`() async throws {
    let picture = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        Gauge("A rather long title for a gauge", value: 0.5).gaugeStyle(.ring)
      },
      columns: 20, rows: 2)
    #expect(picture.text == "◑ A rather long\n  title for a gauge")
  }

  @Test
  func `draws a grid cut below four cells as a ring`() async throws {
    let picture = try await drawnPicture(
      Gauge(value: 0.5).gaugeStyle(.blocks), columns: 3, rows: 1)
    #expect(picture.text == "◑")
  }

  @Test
  func `gives a grid in one row the cells its text leaves`() async throws {
    let picture = try await drawnPicture(
      Gauge(value: 0.5).currentValueLabel("abc").gaugeStyle(.blocks),
      columns: 15, rows: 1)
    #expect(picture.text == "■ ■ ■ □ □ □ abc")
  }

  @Test
  func `leaves no blank row under a large bar drawn as a ring`() async throws {
    let picture = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        Gauge("Hay", value: 0.5).controlSize(.lg).thresholds(Thresholds(warn: 0.4))
      },
      columns: 2, rows: 3)
    #expect(picture.text == "◑\n⚠\nH…")
  }

  @Test
  func `writes its title, its current value and its total in that order`() async throws {
    let gauge = Gauge("Hay", value: 0.5).currentValueLabel("4 kg").total("of 8 kg")
    #expect(gauge.label.map { $0.runs.map(\.content).joined() } == "Hay 4 kg")
    let picture = try await drawnPicture(gauge, columns: 30, rows: 1)
    #expect(picture.text.hasSuffix("░ Hay 4 kg of 8 kg"), "\(picture.text)")
  }

  /// At every width from 1 to 30, in one row and with rows to spare: the warning mark stays,
  /// the texts are whole or end in an ellipsis, and the lit part of the shape is the level.
  /// Under 5 columns, one row or two have room for the shape and the mark alone.
  @Test(arguments: [PictureProfile.unicode, .noColor], [1, 2, 3, 12])
  func `loses no text or level without a mark at any width`(
    profile: PictureProfile, rows: Int
  ) async throws {
    let gauge = Gauge("Hay", value: 0.5).currentValueLabel("4 kg").total("of 8 kg")
      .thresholds(Thresholds(warn: 0.4))
    let styles = [
      ("bar", AnyView(gauge)), ("blocks", AnyView(gauge.gaugeStyle(.blocks))),
      ("steps", AnyView(gauge.steps(20).gaugeStyle(.blocks))),
      ("ring", AnyView(gauge.gaugeStyle(.ring))),
      ("large bar", AnyView(gauge.controlSize(.lg))),
      ("large blocks", AnyView(gauge.controlSize(.lg).gaugeStyle(.blocks))),
    ]
    for (name, style) in styles {
      for columns in 1...30 {
        // In a stack, so that rows to spare are offered and not filled.
        let picture = try await drawnPicture(
          VStack(alignment: .leading, spacing: 0) { style }, columns: columns, rows: rows,
          profile: profile)
        let drawn = picture.text.filter { !$0.isWhitespace }
        let context: Comment = "\(name) at \(columns): \(picture.text)"
        #expect(drawn.contains("⚠"), context)
        if rows > 2 || columns >= 5 {
          #expect(drawn.contains("Hay4kgof8kg") || drawn.contains("…"), context)
        }
        // The rows of a large bar are alike: one of them shows the level.
        let level = Set(
          picture.text.split(separator: "\n").map { $0.filter { "█■▮░□▯".contains($0) } }
        ).joined()
        let lit = level.count { "█■▮".contains($0) }
        let unlit = level.count { "░□▯".contains($0) }
        // Half, to the nearest cell; a ring is one glyph.
        #expect(
          abs(lit - unlit) <= 1 || (lit + unlit == 0 && drawn.contains("◑")), context)
        #expect(lit + unlit > 0 || drawn.contains("◑") || columns < 3, context)
      }
    }
  }

  @Test
  func `draws the label and the total in secondary after one blank cell each`()
    async throws
  {
    let picture = try await drawnPicture(
      Gauge(value: 0.5).currentValueLabel("84%").total("512G"), columns: 20, rows: 1)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ██████░░░░░ 84% 512G
      ── style ──
      AAAAAABBBBB.CCCDCCCC
      ── legend ──
      .  default
      A  fg=accent
      B  fg=border
      C  fg=secondary
      D  fg=primary

      """
    }
  }

  @Test
  func `leaves a track part out of the ring's turn and out of its role`() async throws {
    let parts = [GaugePart(0.5, token: .info), GaugePart(0.5, token: "track")]
    let half = try await drawnPicture(
      Gauge(parts: parts).gaugeStyle(.ring), columns: 1, rows: 1)
    #expect(half.text == "◑")
    let wide = [GaugePart(0.3, token: .success), GaugePart(0.6, token: "track")]
    let role = try await drawnPicture(
      Gauge(parts: wide).gaugeStyle(.ring), columns: 1, rows: 1)
    #expect(role.text == "◔")
    #expect(role.styles.contains("fg=success"))
  }

  @Test
  func `leaves a track part out of the level the thresholds read`() async throws {
    let parts = [GaugePart(0.5, token: .success), GaugePart(0.5, token: "track")]
    for columns in [80, 40] {
      let picture = try await drawnPicture(
        Gauge(parts: parts).thresholds(Thresholds(warn: 0.8, bad: 0.95)),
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
        Gauge(value: value).thresholds(thresholds), columns: columns, rows: 1,
        profile: glyphs.profile)
      #expect(
        bar.text
          == row(
            columns: columns, fraction: fraction, fill: glyphs.fill, track: glyphs.track,
            mark.map { [$0] } ?? []),
        "\(value)")
      let ring = try await drawnPicture(
        Gauge(value: value).gaugeStyle(.ring), columns: 1, rows: 1,
        profile: glyphs.profile)
      #expect(ring.text == String(glyphs.rings[fraction == 1 ? 4 : 0]), "\(value)")
    }
  }
}
