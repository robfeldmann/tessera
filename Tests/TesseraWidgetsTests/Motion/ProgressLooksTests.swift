import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

private let spinner: KindLooks = {
  var looks = KindLooks()
  looks.progressIndeterminate = .spinner
  return looks
}()

private let primary: KindLooks = {
  var looks = KindLooks()
  looks.progressNeutral = .primary
  return looks
}()

private let labelFirst: KindLooks = {
  var looks = KindLooks()
  looks.progressOrder = .labelFirst
  return looks
}()

@MainActor
@Suite
struct `Progress kind with a spinner for an unknown fraction` {
  @Test
  func `draws the first frame before the label at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let picture = try await drawnPicture(
        ProgressView(nil, label: "Preparing…").environment(\.kindLooks, spinner),
        columns: columns, rows: 1)
      #expect(picture.text == "⠋ Preparing…", "\(columns) columns")
    }
  }

  @Test
  func `draws the spinner in accent and the label in secondary, and a line in ASCII`()
    async throws
  {
    let picture = try await drawnPicture(
      ProgressView(nil, label: "Preparing…").environment(\.kindLooks, spinner),
      columns: 40, rows: 1)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ⠋ Preparing…
      ── style ──
      A.BBBBBBBBBB
      ── legend ──
      .  default
      A  fg=accent
      B  fg=secondary

      """
    }
    let plain = try await drawnPicture(
      ProgressView(nil, label: "Preparing…").environment(\.kindLooks, spinner),
      columns: 40, rows: 1, profile: .noColor)
    assertInlineSnapshot(of: plain.styles, as: .lines) {
      """
      ── chars ──
      ⠋ Preparing…
      ── style ──
      A.BBBBBBBBBB
      ── legend ──
      .  default
      A  bold
      B  dim

      """
    }
    let ascii = try await drawnPicture(
      ProgressView(nil, label: "Preparing…").environment(\.kindLooks, spinner),
      columns: 40, rows: 1, profile: .ascii)
    #expect(ascii.text == "| Preparing…")
  }

  @Test
  func `starts a wrapped label two cells in and draws the spinner alone with no label`()
    async throws
  {
    let wrapped = try await drawnPicture(
      ProgressView(nil, label: "Preparing the backup archive").environment(
        \.kindLooks, spinner),
      columns: 16, rows: 3)
    assertInlineSnapshot(of: wrapped.text, as: .lines) {
      """
      ⠋ Preparing the
        backup archive

      """
    }
    let bare = try await drawnPicture(
      ProgressView().environment(\.kindLooks, spinner), columns: 40, rows: 1)
    #expect(bare.text == "⠋")
  }

  @Test
  func `keeps the bar for a known fraction`() async throws {
    let looks = try await drawnPicture(
      ProgressView(0.5, label: "half").environment(\.kindLooks, spinner), columns: 20,
      rows: 1)
    let drawn = try await drawnPicture(
      ProgressView(0.5, label: "half"), columns: 20, rows: 1)
    #expect(looks.rows == drawn.rows)
    #expect(looks.styles == drawn.styles)
  }

  @Test
  func `draws the sliding bar in the default looks`() async throws {
    let picture = try await drawnPicture(
      ProgressView(nil, label: "wait").environment(\.kindLooks, KindLooks()), columns: 20,
      rows: 1)
    #expect(picture.text == "█████░░░░░░░░░░ wait")
  }

  @Test
  func `breaks no invariant at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: { ProgressView(nil, label: "Preparing…").environment(\.kindLooks, spinner) },
        columns: columns, rows: 1)
      #expect(errors(in: found).isEmpty, "\(found)")
    }
  }
}

@MainActor
@Suite
struct `Progress kind with a neutral bar in primary` {
  private func bars() -> some View {
    VStack(alignment: .leading, spacing: 0) {
      ProgressView(0.5, label: "none")
      ProgressView(0.5, label: "neutral").tone(.neutral)
      ProgressView(0.5, label: "info").tone(.info)
    }
  }

  @Test
  func `fills a neutral bar in primary at 80 and 40 columns`() async throws {
    let wide = try await drawnPicture(
      bars().environment(\.kindLooks, primary), columns: 80, rows: 3)
    assertInlineSnapshot(of: wide.text, as: .lines) {
      """
      ██████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ none
      ████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ neutral
      ██████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ info
      """
    }
    let narrow = try await drawnPicture(
      bars().environment(\.kindLooks, primary), columns: 40, rows: 3)
    assertInlineSnapshot(of: narrow.text, as: .lines) {
      """
      ██████████████████░░░░░░░░░░░░░░░░░ none
      ████████████████░░░░░░░░░░░░░░░░ neutral
      ██████████████████░░░░░░░░░░░░░░░░░ info
      """
    }
  }

  @Test
  func `leaves a bar with no tone in accent and every other tone as it is`() async throws
  {
    let picture = try await drawnPicture(
      bars().environment(\.kindLooks, primary), columns: 20, rows: 3)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ████████░░░░░░░ none
      ██████░░░░░░ neutral
      ████████░░░░░░░ info
      ── style ──
      AAAAAAAABBBBBBB.CCCC
      DDDDDDBBBBBB.CCCCCCC
      EEEEEEEEBBBBBBB.CCCC
      ── legend ──
      .  default
      A  fg=accent
      B  fg=border
      C  fg=secondary
      D  fg=primary
      E  fg=info

      """
    }
  }

  @Test
  func `tells the neutral bar from the untoned one under NO_COLOR by its bold`()
    async throws
  {
    let picture = try await drawnPicture(
      bars().environment(\.kindLooks, primary), columns: 20, rows: 3, profile: .noColor)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ████████░░░░░░░ none
      ██████░░░░░░ neutral
      ████████░░░░░░░ info
      ── style ──
      AAAAAAAABBBBBBB.BBBB
      ......BBBBBB.BBBBBBB
      ........BBBBBBB.BBBB
      ── legend ──
      .  default
      A  bold
      B  dim

      """
    }
  }

  @Test
  func `fills a neutral bar in accent in the default looks`() async throws {
    let picture = try await drawnPicture(
      bars().environment(\.kindLooks, KindLooks()), columns: 20, rows: 3)
    #expect(picture.styles.contains("fg=primary") == false)
  }

  @Test
  func `breaks no invariant at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: { bars().environment(\.kindLooks, primary) }, columns: columns, rows: 3)
      #expect(errors(in: found).isEmpty, "\(found)")
    }
  }
}

@MainActor
@Suite
struct `Progress kind with the label first and the percent last` {
  private static func lines(_ picture: DrawnPicture) -> [String] {
    var rows = picture.rows.map { $0.trimmingSuffix() }
    while rows.count > 1, rows.last?.isEmpty == true {
      rows.removeLast()
    }
    return rows
  }

  /// The words of the label in `rows`, as drawn: without the bar's cells and the percent.
  private static func labelWords(_ rows: [String]) -> Set<String> {
    Set(
      rows.flatMap { $0.split(separator: " ").map(String.init) }
        .filter { word in !word.allSatisfy { "█░".contains($0) } && !word.hasSuffix("%") }
    )
  }

  @Test
  func `draws the label, the bar and the percent at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let picture = try await drawnPicture(
        ProgressView(0.4, label: "Downloading").environment(\.kindLooks, labelFirst),
        columns: columns, rows: 1)
      let cells = columns - "Downloading ".count - " 40%".count
      let filled = Int((0.4 * Double(cells)).rounded())
      #expect(
        picture.text
          == "Downloading " + String(repeating: "█", count: filled)
          + String(repeating: "░", count: cells - filled) + " 40%",
        "\(columns) columns")
    }
  }

  @Test
  func `draws the label in primary, the bar in accent and the percent in secondary`()
    async throws
  {
    let picture = try await drawnPicture(
      ProgressView(0.4, label: "Downloading").environment(\.kindLooks, labelFirst),
      columns: 30, rows: 1)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      Downloading ██████░░░░░░░░ 40%
      ── style ──
      AAAAAAAAAAA.BBBBBBCCCCCCCC.DDD
      ── legend ──
      .  default
      A  fg=primary
      B  fg=accent
      C  fg=border
      D  fg=secondary

      """
    }
    let ascii = try await drawnPicture(
      ProgressView(0.4, label: "Downloading").environment(\.kindLooks, labelFirst),
      columns: 30, rows: 1, profile: .ascii)
    assertInlineSnapshot(of: ascii.text, as: .lines) {
      """
      Downloading ######........ 40%
      """
    }
  }

  @Test
  func `keeps the label's own spans and rounds the percent held to 0 through 100`()
    async throws
  {
    let label = [
      TextSpan("Copy ", tokens: [.strong]), TextSpan("12 MB", tokens: [.muted]),
    ]
    let styled = try await drawnPicture(
      ProgressView(0.5, label: label).environment(\.kindLooks, labelFirst), columns: 30,
      rows: 1)
    assertInlineSnapshot(of: styled.styles, as: .lines) {
      """
      ── chars ──
      Copy 12 MB ████████░░░░░░░ 50%
      ── style ──
      AAAAABBBBB.CCCCCCCCDDDDDDD.BBB
      ── legend ──
      .  default
      A  fg=primary bold
      B  fg=secondary
      C  fg=accent
      D  fg=border

      """
    }
    for (value, percent) in [
      (0.0, "0%"), (0.375, "38%"), (1.0, "100%"), (-0.5, "0%"), (1.5, "100%"),
      (Double.nan, "0%"),
    ] {
      let picture = try await drawnPicture(
        ProgressView(value, label: "x").environment(\.kindLooks, labelFirst), columns: 20,
        rows: 1)
      #expect(picture.text.hasSuffix(" " + percent), "\(value)")
    }
  }

  @Test
  func `draws no percent for an unknown fraction and none of the label without one`()
    async throws
  {
    let unknown = try await drawnPicture(
      ProgressView(nil, label: "Preparing…").environment(\.kindLooks, labelFirst),
      columns: 30, rows: 1)
    assertInlineSnapshot(of: unknown.text, as: .lines) {
      """
      Preparing… ██████░░░░░░░░░░░░░
      """
    }
    let bare = try await drawnPicture(
      ProgressView(0.5).environment(\.kindLooks, labelFirst), columns: 20, rows: 1)
    assertInlineSnapshot(of: bare.text, as: .lines) {
      """
      ████████░░░░░░░░ 50%
      """
    }
  }

  @Test
  func `gives the bar the width a wrapped label does not use`() async throws {
    var rows: [String] = []
    for columns in [24, 22, 21, 16] {
      let picture = try await drawnPicture(
        ProgressView(0.5, label: "Copying files").environment(\.kindLooks, labelFirst),
        columns: columns, rows: 3)
      rows.append("\(columns):")
      rows += picture.rows.filter { !$0.isEmpty }
    }
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """
      24:
      Copying files ███░░░ 50%
      22:
      Copying files ██░░ 50%
      21:
      Copying █████░░░░ 50%
      files
      16:
      Copying ██░░ 50%
      files
      """
    }
  }

  @Test
  func `wraps a long label at its words, then drops the percent, then breaks the words`()
    async throws
  {
    var rows: [String] = []
    for columns in [40, 21, 12] {
      let picture = try await drawnPicture(
        ProgressView(0.5, label: "Copying the backup archive to the other server")
          .environment(\.kindLooks, labelFirst),
        columns: columns, rows: 12)
      rows.append("\(columns):")
      rows += picture.rows.filter { !$0.isEmpty }
    }
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """
      40:
      Copying the backup archive to ███░░░ 50%
      the other server
      21:
      Copying the ███░░ 50%
      backup
      archive to
      the other
      server
      12:
      Copying ██░░
      the
      backup
      archive
      to the
      other
      server
      """
    }
  }

  @Test
  func `draws no blank between label and bar and no break inside a word A keeps whole`()
    async throws
  {
    for label in ["Copying files", "Copying the backup archive to the other server"] {
      let words = Set(label.split(separator: " ").map(String.init))
      for columns in 1...40 {
        let first = try await drawnPicture(
          ProgressView(0.5, label: label).environment(\.kindLooks, labelFirst),
          columns: columns, rows: 40)
        let drawn = try await drawnPicture(
          ProgressView(0.5, label: label), columns: columns, rows: 40)
        let context = "\(columns) columns, \(label)"
        let rows = Self.lines(first)
        let labelWords = Self.labelWords(rows)
        #expect(!rows[0].hasPrefix(" "), "\(context): \(rows[0])")
        if let barStart = rows[0].firstIndex(where: { "█░".contains($0) }),
          barStart != rows[0].startIndex
        {
          let start = rows[0].distance(from: rows[0].startIndex, to: barStart)
          let widest =
            ([String(rows[0][..<barStart]).trimmingSuffix()] + rows.dropFirst())
            .map(\.count).max() ?? 0
          #expect(start == widest + 1, "\(context): \(rows[0])")
        }
        if rows[0].contains("%") {
          #expect(rows[0].hasSuffix(" 50%"), "\(context): \(rows[0])")
          #expect(
            labelWords.isSubset(of: words), "\(context): percent beside a broken word")
        }
        if Self.labelWords(Self.lines(drawn)).isSubset(of: words) {
          #expect(labelWords.isSubset(of: words), "\(context): a word A keeps whole")
        }
        if !Self.labelWords(Self.lines(drawn)).isEmpty {
          #expect(!labelWords.isEmpty, "\(context): the label A keeps")
        }
        for height in [1, 2, 40] {
          let found = try await violations(
            of: {
              ProgressView(0.5, label: label).environment(\.kindLooks, labelFirst)
            }, columns: columns, rows: height)
          #expect(errors(in: found).isEmpty, "\(context), \(height) rows: \(found)")
        }
      }
    }
  }

  @Test
  func `draws the bar first in the default looks`() async throws {
    let picture = try await drawnPicture(
      ProgressView(0.4, label: "Downloading").environment(\.kindLooks, KindLooks()),
      columns: 30, rows: 1)
    #expect(picture.text.hasPrefix("█"))
    #expect(picture.text.hasSuffix(" Downloading"))
  }

  @Test
  func `breaks no invariant at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: {
          ProgressView(0.4, label: "Copying the backup archive to the other server")
            .environment(\.kindLooks, labelFirst)
        }, columns: columns, rows: 3)
      #expect(errors(in: found).isEmpty, "\(found)")
    }
  }
}

extension String {
  fileprivate func trimmingSuffix() -> String {
    var text = self
    while text.last == " " {
      text.removeLast()
    }
    return text
  }
}
