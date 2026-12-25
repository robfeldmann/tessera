import CustomDump
import Foundation
import Testing

@testable import SecondDraft

private struct Harbours: Decodable {
  struct Harbour: Decodable {
    struct Lamp: Decodable {
      var colour: String
    }

    var name: String
    var lamp: Lamp?
    var tide: Double
  }

  var harbours: [Harbour]
}

private func harbours() throws -> [Harbours.Harbour] {
  try JSONDecoder().decode(Harbours.self, from: Data(Content.harbours.utf8)).harbours
}

/// The line `tell` in `picture.py` prints for a harbour.
private func told(_ harbour: Harbours.Harbour) -> String {
  let codes = ["green": 32, "red": 31, "amber": 33]
  let word = harbour.lamp?.colour ?? "no"
  let lamp = codes[word].map { "\u{1B}[\($0)m\(word)\u{1B}[0m" } ?? word
  let name = harbour.name.padding(toLength: 14, withPad: " ", startingAt: 0)
  let gap = String(repeating: " ", count: 6 - word.count)
  return "\u{1B}[32m✓\u{1B}[0m \(name) \(lamp) lamp\(gap)tide \(harbour.tide) m"
}

private func lines(of text: String) -> [String] {
  text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
}

/// The indices of a hunk's side, from its range such as `-8,3`.
private func indices(_ range: Substring) throws -> Range<Int> {
  let numbers = range.dropFirst().split(separator: ",").compactMap { Int($0) }
  try #require(numbers.count == 2)
  return numbers[0] - 1..<numbers[0] - 1 + numbers[1]
}

struct ContentTests {
  @Test
  func `the changes turn the first try into the second`() throws {
    let old = lines(of: Content.firstTry)
    let new = lines(of: Content.secondTry)
    var patched = old

    // From the last hunk, so that the numbers of those before it still hold.
    for hunk in Content.changes.components(separatedBy: "\n@@ ").dropFirst().reversed() {
      var body = lines(of: hunk)
      let header = body.removeFirst().split(separator: " ")
      let (before, after) = try (indices(header[0]), indices(header[1]))
      let oldSide = body.filter { !$0.hasPrefix("+") }.map { String($0.dropFirst()) }
      let newSide = body.filter { !$0.hasPrefix("-") }.map { String($0.dropFirst()) }

      expectNoDifference(oldSide, Array(old[before]))
      expectNoDifference(newSide, Array(new[after]))
      patched.replaceSubrange(before, with: newSide)
    }

    expectNoDifference(patched, new)
  }

  @Test
  func `the second run prints a line for each harbour of the data`() throws {
    let harbours = try harbours()

    expectNoDifference(
      Content.endedOutput,
      ["Reading harbours.json: \(harbours.count) harbours"]
        + harbours.map(told)
        + ["Drew \(harbours.count) pictures"]
    )
  }

  @Test
  func `the first run stops at the one harbour with no lamp`() throws {
    let harbours = try harbours()
    let dark = try #require(harbours.firstIndex { $0.lamp == nil })

    expectNoDifference(dark, Content.givenHarbour)
    expectNoDifference(harbours.count { $0.lamp == nil }, 1)
    expectNoDifference(
      Content.stoppedOutput,
      ["Reading harbours.json: \(harbours.count) harbours"]
        + harbours.prefix(dark).map(told)
        + [
          "\u{1B}[31m✗\u{1B}[0m \(harbours[dark].name)",
          "\u{1B}[31m\(Content.trace.type): \(Content.trace.message)\u{1B}[0m",
          "\u{1B}[1mStopped after \(dark) of \(harbours.count) pictures\u{1B}[0m",
        ]
    )
  }

  @Test
  func `the frames of the trace are lines of the first try`() {
    let program = Content.firstTry.split(
      separator: "\n", omittingEmptySubsequences: false
    )
    .map(String.init)

    for frame in Content.trace.frames {
      let first = frame.firstSourceLine - 1
      expectNoDifference(
        frame.source,
        Array(program[first..<first + frame.source.count])
      )
    }
    expectNoDifference(
      Content.trace.frames.map {
        program[$0.line - 1].trimmingCharacters(in: .whitespaces)
      },
      [#"lamp(harbour["lamp"]["colour"])"#, "main()"]
    )
  }

  @Test
  func `the second try asks whether there is a lamp before it draws one`() {
    #expect(Content.firstTry.contains(#"if harbour["lamp"]"#) == false)
    #expect(Content.secondTry.contains(#"if harbour["lamp"]:"#))
  }

  @Test
  func `each picture is 28 pixels by 14`() {
    for picture in [Picture.harbour, .unfinished, .skerryPoint] {
      expectNoDifference(picture.rows.map(\.utf8.count), Array(repeating: 28, count: 14))
      expectNoDifference(picture.rgba.count, 28 * 14 * 4)
    }
  }
}
