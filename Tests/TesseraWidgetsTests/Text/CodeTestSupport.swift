import TesseraCore

@_spi(Kinds) @testable import TesseraWidgets

/// `draw.py`, the file the design page of `code` shows: it draws the harbours of a map.
enum DrawFile {
  static let path = "labs/noor/draw.py"

  // The Python shown prints.
  // swiftlint:disable no_print
  static let lines = [
    "import json",
    "",
    "def lamp(colour):",
    "    for step in range(5):",
    "        width = 5 - step",
    "        left = \" \" * step",
    "        beam = \"-\" * width",
    "        print(left, beam, colour)",
    "",
    "def water(tide):",
    "    print(\"~\" * tide)",
    "",
    "def sky(weather):",
    "    print(weather)",
    "",
    "",
    "def main():",
    "    with open(\"harbours.json\") as file:",
    "        harbours = json.load(file)[\"harbours\"]",
    "    print(\"Reading harbours.json:\", len(harbours), \"harbours\")",
    "    for harbour in harbours:",
    "        sky(harbour[\"weather\"])",
    "        lamp(harbour[\"lamp\"][\"colour\"])",
    "        water(harbour[\"tide\"])",
    "        save(harbour[\"name\"])",
    "",
    "def save(name):",
    "    print(\"Saved\", name)",
    "",
    "if __name__ == \"__main__\":",
    "    main()",
  ]
  // swiftlint:enable no_print

  /// The lines numbered `numbers`.
  static func source(_ numbers: [Int]) -> String {
    numbers.map { lines[$0 - 1] }.joined(separator: "\n")
  }

  /// The numbered lines of `numbers`, the one that stopped the program marked.
  @MainActor
  static func excerpt(_ numbers: ClosedRange<Int>) -> Code {
    Code(source(Array(numbers)))
      .language("py")
      .numbers()
      .start(numbers.lowerBound)
      .marks([CodeMark(line: 23, tone: .error)])
  }
}
