import InlineSnapshotTesting
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The diff as a listing: old and new numbers, the sign, and the text with its changed words
/// between `‹` and `›`.
private func listing(_ patch: DiffPatch) -> String {
  patch.files.map { file in
    var rows = [
      "\(file.oldPath ?? "none") > \(file.newPath ?? "none"): \(file.change)"
        + (file.isBinary ? ", binary" : "") + " +\(file.addedCount) -\(file.removedCount)"
    ]
    for hunk in file.hunks {
      let skipped = hunk.skippedLines.map { "\($0) skipped" } ?? "hunk"
      rows.append("  \(skipped)" + (hunk.heading.map { ": \($0)" } ?? ""))
      rows += hunk.lines.map { row(of: $0) }
    }
    return rows.joined(separator: "\n")
  }
  .joined(separator: "\n")
}

private func row(of line: DiffPatch.Line) -> String {
  let numbers = [line.oldNumber, line.newNumber].map { number in
    let digits = number.map { "\($0)" } ?? "."
    return String(repeating: " ", count: max(4 - digits.count, 0)) + digits
  }
  let sign =
    switch line.kind {
    case .added: "+"
    case .context: "|"
    case .removed: "-"
    }
  return numbers.joined() + " \(sign) " + marked(line.text, line.changed)
    + (line.partner.map { "  (with \($0))" } ?? "")
    + (line.endsWithoutNewline ? "  (no newline)" : "")
}

private func marked(_ text: String, _ ranges: [Range<Int>]) -> String {
  var bytes = Array(text.utf8)
  for range in ranges.reversed() {
    bytes.insert(contentsOf: "›".utf8, at: range.upperBound)
    bytes.insert(contentsOf: "‹".utf8, at: range.lowerBound)
  }
  // swiftlint:disable:next optional_data_string_conversion
  return String(decoding: bytes, as: UTF8.self)
}

private let timetable = """
  commit 4f1c09a
      Sail earlier
  + not a line of the diff

  diff --git a/boats/ferry.swift b/boats/ferry.swift
  index 1b2c3d4..5e6f7a8 100644
  --- a/boats/ferry.swift
  +++ b/boats/ferry.swift
  @@ -3,4 +3,5 @@ struct Ferry {
     let name: String
  -  var leaves = 9
  +  var leaves = 8
  +  var isLate = false
     let pier: Int

  @@ -20,3 +21,2 @@ func board()
     count += 1
  -  log(count)
     return count
  \\ No newline at end of file
  diff --git a/tides.txt b/old/tides.txt
  similarity index 100%
  rename from tides.txt
  rename to old/tides.txt
  diff --git a/new pier.md b/new pier.md
  new file mode 100644
  index 0000000..aa11bb2
  --- /dev/null
  +++ b/new pier.md
  @@ -0,0 +1,2 @@
  +# Pier
  +Opens in May.
  diff --git a/gone.cfg b/gone.cfg
  deleted file mode 100644
  --- a/gone.cfg
  +++ /dev/null
  @@ -1 +0,0 @@
  -lamp = off
  diff --git a/map.png b/map.png
  index 1111111..2222222 100644
  Binary files a/map.png and b/map.png differ
  diff --git "a/m\\303\\264le.txt" "b/m\\303\\264le.txt"
  old mode 100644
  new mode 100755

  """

@Suite
struct `Diff patch` {
  @Test
  func `a diff from git reads as files, hunks and numbered lines`() {
    assertInlineSnapshot(of: listing(DiffPatch(timetable)), as: .lines) {
      """
      boats/ferry.swift > boats/ferry.swift: modified +2 -2
        hunk: struct Ferry {
         3   3 |   let name: String
         4   . -   var leaves = ‹9›  (with 2)
         .   4 +   var leaves = ‹8›  (with 1)
         .   5 +   var isLate = false
         5   6 |   let pier: Int
         6   7 | 
        13 skipped: func board()
        20  21 |   count += 1
        21   . -   log(count)
        22  22 |   return count  (no newline)
      tides.txt > old/tides.txt: renamed +0 -0
      none > new pier.md: added +2 -0
        hunk
         .   1 + # Pier
         .   2 + Opens in May.
      gone.cfg > none: deleted +0 -1
        hunk
         1   . - lamp = off
      map.png > map.png: modified, binary +0 -0
      môle.txt > môle.txt: modified +0 -0
      """
    }
  }

  @Test
  func `a plain diff names its files without git's prefixes and dates`() {
    assertInlineSnapshot(
      of: listing(
        DiffPatch(
          """
          diff -u old/log.txt new/log.txt
          --- old/log.txt\t2026-03-01 10:00:00
          +++ new/log.txt\t2026-03-02 10:00:00
          @@ -1 +1 @@
          -calm
          +windy
          --- a.txt
          +++ b.txt
          @@ -8,2 +8 @@
          --- a comment
           end
          Binary files one.png and two.png differ
          """)), as: .lines
    ) {
      """
      old/log.txt > new/log.txt: modified +1 -1
        hunk
         1   . - calm  (with 1)
         .   1 + windy  (with 0)
      a.txt > b.txt: modified +0 -1
        hunk
         8   . - -- a comment
         9   8 | end
      one.png > two.png: modified, binary +0 -0
      """
    }
  }

  @Test
  func `lines without a header are one hunk from line 1`() {
    assertInlineSnapshot(
      of: listing(DiffPatch(" first\n-second\n+2nd\n\nthird\n")), as: .lines
    ) {
      """
      none > none: modified +1 -1
        hunk
         1   1 | first
         2   . - second  (with 2)
         .   2 + 2nd  (with 1)
         3   3 | 
         4   4 | third
      """
    }
    #expect(DiffPatch("").files.isEmpty)
  }

  @Test
  func `a hunk whose counts are wrong has all of its lines`() {
    assertInlineSnapshot(
      of: listing(
        DiffPatch(
          """
          --- a/x
          +++ b/x
          @@ -1,1 +1,1 @@
           one
          -two
          +2
          @@ -10,90 +10,90 @@
           ten
          --- a/y
          +++ b/y
          @@ ... @@
          +unnumbered
          --- a/z
          +++ b/z
          +no hunk header
          """)), as: .lines
    ) {
      """
      x > x: modified +1 -1
        hunk
         1   1 | one
         2   . - two  (with 2)
         .   2 + 2  (with 1)
        7 skipped
        10  10 | ten
      y > y: modified +3 -1
        hunk
         .   1 + unnumbered  (with 1)
         1   . - -- a/z  (with 0)
         .   2 + ++ b/z
         .   3 + no hunk header
      """
    }
  }

  @Test
  func `removed and added lines that look like paths stay lines`() {
    assertInlineSnapshot(
      of: listing(
        DiffPatch(
          """
          --- a/list.sql
          +++ b/list.sql
          @@ -1,2 +1,2 @@
           begin
          --- tides
          +++ tides
          @@ -9 +9 @@
          -a
          +b
          -- \n2.51.0
          """)), as: .lines
    ) {
      """
      list.sql > list.sql: modified +2 -2
        hunk
         1   1 | begin
         2   . - -- tides  (with 2)
         .   2 + ++ tides  (with 1)
        6 skipped
         9   . - a  (with 1)
         .   9 + b  (with 0)
      """
    }
  }

  @Test
  func `the diff of a merge is read against its first parent`() {
    assertInlineSnapshot(
      of: listing(
        DiffPatch(
          """
          diff --cc a/log.txt
          index 7c8c610,dd0e885..6a00352
          --- a/a/log.txt
          +++ b/a/log.txt
          @@@ -11,6 -1,7 +21,7 @@@ boats
            boat: Petrel
           -leaves: 10
           +leaves: 8
            lamp: off
           -crew: 4
            berth: 2
          - rope: 1
            flag: red
          + wind: north
          ++sail: up
          @@@ -30,1 -30,1 +40,3 @@@
          ++<<<<<<< HEAD
           +pier: 1
          ++=======
          diff --cc map.png
          index 7c8c610,dd0e885..6a00352
          Binary files differ
          """)), as: .lines
    ) {
      """
      a/log.txt > a/log.txt: modified +6 -3
        hunk: boats
        11  21 | boat: Petrel
         .   . - leaves: ‹10›  (with 2)
         .  22 + leaves: ‹8›  (with 1)
        13  23 | lamp: off
         .   . - crew: 4
        14  24 | berth: 2
        15   . - rope: 1
        16  25 | flag: red
         .  26 + wind: north
         .  27 + sail: up
        hunk
         .  40 + <<<<<<< HEAD
         .  41 + pier: 1
         .  42 + =======
      map.png > map.png: modified, binary +0 -0
      """
    }
  }

  @Test
  func `a merge without context counts the lines between its hunks`() {
    let patch = DiffPatch(
      "@@@ -3,1 -3,1 +3,1 @@@\n--c\n++C\n@@@ -6,1 -6,1 +6,0 @@@\n--f\n")
    #expect(patch.files[0].hunks.map(\.skippedLines) == [nil, 2])
  }

  @Test
  func `a merge of many parents has a sign for each`() {
    let patch = DiffPatch("@@@@ -1,2 -1,2 -1,2 +1,2 @@@@\n   calm\n  -old\n+++new\n")
    assertInlineSnapshot(of: listing(patch), as: .lines) {
      """
      none > none: modified +1 -1
        hunk
         1   1 | calm
         .   . - old  (with 2)
         .   2 + new  (with 1)
      """
    }
    let marks = String(repeating: "@", count: 200_000)
    let time = ContinuousClock().measure {
      #expect(
        DiffPatch("\(marks) -1 +1 \(marks.dropLast()) \(marks)\n a").files.count == 1)
    }
    #expect(time < .seconds(5))
  }

  @Test(
    arguments: [
      ("diff --git i/f.md w/f.md\n--- i/f.md\n+++ w/f.md", "f.md", "f.md"),
      ("diff --git w/f.md c/f.md\n--- w/f.md\n+++ c/f.md", "f.md", "f.md"),
      ("diff --git b/f.md a/f.md\n--- b/f.md\n+++ a/f.md", "f.md", "f.md"),
      (
        "diff --git c/b/n i/b/n\nnew file mode 100644\n--- /dev/null\n+++ i/b/n", nil,
        "b/n"
      ),
      ("diff --git b/n b/n\nnew file mode 100644\n--- /dev/null\n+++ b/n", nil, "b/n"),
      ("diff --git b/n a/n\ndeleted file mode 100644\n--- b/n\n+++ /dev/null", "n", nil),
      (
        "diff --git a/x b/y\nrename from a/x\nrename to b/y\n--- a/x\n+++ b/y",
        "a/x", "b/y"
      ),
      ("diff --git c/x w/y\nrename from x\nrename to y\n--- c/x\n+++ w/y", "x", "y"),
      ("--- i/one.md\n+++ w/two.md", "i/one.md", "w/two.md"),
    ] as [(String, String?, String?)])
  func `a path has none of git's prefixes, and all of its own directories`(
    header: String, old: String?, new: String?
  ) {
    let file = DiffPatch(header + "\n@@ -1 +1 @@\n-a\n+b").files.first
    #expect(file?.oldPath == old)
    #expect(file?.newPath == new)
  }

  @Test
  func `a path in quotes has the characters its escapes stand for`() {
    let patch = DiffPatch(
      #"diff --git "a/\a\b\t\n\v\f\r\"\\\033" "b/\a\b\t\n\v\f\r\"\\\033""#)
    #expect(patch.files.first?.newPath == "\u{07}\u{08}\t\n\u{0B}\u{0C}\r\"\\\u{1B}")
  }

  @Test
  func `hunks given as lines read the same way`() {
    let patch = DiffPatch(hunks: [
      DiffHunk(
        oldStart: 4, newStart: 4, lines: [" a", "-b", "+c", "\\ No newline", "", "d"]),
      DiffHunk(oldStart: 12, newStart: 12, lines: ["+e"]),
      DiffHunk(lines: ["-f"]),
      DiffHunk(oldStart: .max, newStart: .min, lines: ["-f", "+g"]),
    ])
    assertInlineSnapshot(of: listing(patch), as: .lines) {
      """
      none > none: modified +3 -3
        hunk
         4   4 | a
         5   . - b  (with 2)
         .   5 + c  (with 1)  (no newline)
         6   6 | 
         7   7 | d
        4 skipped
         .  12 + e
        hunk
         1   . - f
        hunk
      1000000000   . - f  (with 1)
         .   1 + g  (with 0)
      """
    }
    #expect(DiffPatch(hunks: []).files.isEmpty)
  }

  @Test
  func `line breaks of both kinds end a line`() {
    let patch = DiffPatch(timetable.replacing("\n", with: "\r\n"))
    #expect(patch == DiffPatch(timetable))
  }

  @Test
  func `every start of a diff reads as a start of its files`() {
    let whole = DiffPatch(timetable)
    var part = ""
    for scalar in timetable.unicodeScalars {
      part.unicodeScalars.append(scalar)
      let files = DiffPatch(part).files
      #expect(files.count <= whole.files.count)
      for line in files.flatMap(\.hunks).flatMap(\.lines) {
        #expect(line.changed.allSatisfy { $0.upperBound <= line.text.utf8.count })
      }
    }
  }

  @Test
  func `a hunk of many changes takes time in step with its length`() {
    let change = " calm\n-let berth = pier(4)\n+let berth = pier(5)\n"
    let text = "@@ -1 +1 @@\n" + String(repeating: change, count: 60_000)
    let time = ContinuousClock().measure { _ = DiffPatch(text) }
    #expect(time < .seconds(10))
  }

  @Test
  func `numbers beyond counting are held`() {
    let patch = DiffPatch("@@ -9223372036854775807,2 +1,99999999999999999999 @@\n-a\n+b")
    #expect(patch.files.first?.hunks.first?.lines.count == 2)
    #expect(DiffPatch("@@ -9223372036854775807 +1 @@\n-a").files.first?.removedCount == 1)
  }
}

@Suite
struct `Changed words` {
  private func words(_ old: String, _ new: String) -> [String] {
    let words = ChangedWords(old: old, new: new)
    return [marked(old, words.old), marked(new, words.new)]
  }

  @Test
  func `only the words that differ are marked`() {
    #expect(
      words("  dock(ship, 5 - tide)", "  dock(ship, 8 - tide)")
        == ["  dock(ship, ‹5› - tide)", "  dock(ship, ‹8› - tide)"]
    )
    #expect(
      words("let berth = harbour.pier(4)", "let quay = await harbour.pier(4)")
        == ["let ‹berth› = harbour.pier(4)", "let ‹quay› =‹ await› harbour.pier(4)"]
    )
    #expect(words("船は九時に出る", "船は八時に出る") == ["船は‹九›時に出る", "船は‹八›時に出る"])
  }

  @Test
  func `a word counts once, however long it is`() {
    #expect(
      words("x = f(a, configurationManager)", "x = f(a, z)")
        == ["x = f(a, ‹configurationManager›)", "x = f(a, ‹z›)"]
    )
    #expect(
      words("return a + b", "return a + configurationManagerDefault")
        == ["return a + ‹b›", "return a + ‹configurationManagerDefault›"]
    )
    #expect(words("-- tides", "++ tides") == ["-- tides", "++ tides"])
  }

  @Test
  func `a line that shares less than half of its words has no marks`() {
    let old = #"        light(berth["mast"]["shade"])"#
    let new = #"        if berth["mast"]:"#
    #expect(words(old, new) == [old, new])
    #expect(words("calm", "windy") == ["calm", "windy"])
    #expect(words("same", "same") == ["same", "same"])
  }

  @Test
  func `a line too long to compare has no marks`() {
    let long = String(repeating: "a ", count: 500)
    #expect(ChangedWords(old: long + "b", new: long + "c").old.isEmpty)
    #expect(ChangedWords(old: String(long.dropLast()), new: long).new == [999..<1_000])
  }
}
