import Tessera
import Testing

@testable import DemoSupport

struct TaleDemoTests {
  /// The forms show one program: what the changes say it is now is what it is, at the lines
  /// they number.
  @Test
  func `the changes lead to the program that is shown`() throws {
    let program = Tale.program.split(separator: "\n", omittingEmptySubsequences: false)
    var line = 0
    var compared = 0
    for change in Tale.changes.split(separator: "\n", omittingEmptySubsequences: false)
      .dropFirst(2)
    {
      if let hunk = change.firstMatch(of: /^@@ -[0-9]+,[0-9]+ \+([0-9]+),/) {
        line = try #require(Int(hunk.output.1)) - 1
      } else if change.first != "-" {
        #expect(change.dropFirst() == program[line])
        line += 1
        compared += 1
      }
    }
    #expect(compared == 29)
  }

  @Test
  func `every comment is on words of the letter`() {
    let words = Tale.letter.filter { $0 != "*" }
    for comment in Tale.comments {
      #expect(words.contains(comment.quote), "\(comment.quote)")
    }
  }

  /// `ANSIText` shows a line in as many rows as it needs, so a line too long breaks the
  /// picture.
  @Test(arguments: [40, 60, 80, 100, 120])
  func `a printed line fits its terminal`(columns: Int) {
    let pieces = TaleRun.pieces(TerminalSize(columns: columns, rows: 18))
    for line in pieces.joined().split(whereSeparator: { $0 == "\n" || $0 == "\r" }) {
      let plain = line.replacing(
        /\u{1B}\[[0-9;]*[A-Za-z]|\u{1B}\]8;[^\u{1B}]*\u{1B}\\/, with: "")
      #expect(plain.count < columns, "\(plain)")
    }
  }
}
