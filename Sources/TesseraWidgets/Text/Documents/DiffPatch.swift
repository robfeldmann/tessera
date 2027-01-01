/// A unified diff as files, hunks and numbered lines.
///
/// It reads what `git diff`, `git show` and `diff -u` print, and what people write by hand:
/// a hunk whose counts are wrong goes on for as long as its lines do, one without line
/// numbers counts from 1, and a text with no header at all is one hunk. Text before and
/// between the files, such as a commit message, is left out.
///
/// The diff of a merge, with an `@@@` or more, has a sign for each parent of the merge. A
/// line is added when any parent lacks it and removed when any parent alone had it, and the
/// old file is that of the first parent.
package struct DiffPatch: Equatable, Sendable {
  package enum Change: Equatable, Sendable {
    case added
    case copied
    case deleted
    case modified
    case renamed
  }

  package struct File: Equatable, Sendable {
    /// Nil for a file that was added, or when the diff names none. A path can hold control
    /// characters.
    package fileprivate(set) var oldPath: String?
    /// Nil for a file that was deleted, or when the diff names none. A path can hold control
    /// characters.
    package fileprivate(set) var newPath: String?
    package fileprivate(set) var change = Change.modified
    /// Whether the diff only says that the file, which is not text, differs.
    package fileprivate(set) var isBinary = false
    package fileprivate(set) var hunks: [Hunk] = []
    package fileprivate(set) var addedCount = 0
    package fileprivate(set) var removedCount = 0
  }

  package struct Hunk: Equatable, Sendable {
    /// What the header names after the line numbers, such as the function around the hunk.
    /// It can hold tabs and control characters.
    package let heading: String?
    /// How many lines the diff leaves out between the hunk before and this one. Nil for a
    /// file's first hunk, and when the numbers do not tell.
    package let skippedLines: Int?
    package fileprivate(set) var lines: [Line] = []
  }

  package struct Line: Equatable, Sendable {
    package enum Kind: Equatable, Sendable {
      case added
      case context
      case removed
    }

    package let kind: Kind
    /// The line's number in the old file. Nil for an added line, and for one that a merge
    /// removed and only another parent had.
    package let oldNumber: Int?
    /// The line's number in the new file. Nil for a removed line.
    package let newNumber: Int?
    /// The line without its sign and its end. It can hold tabs and control characters.
    package let text: String
    /// For a removed line the index in the hunk of the added line that took its place, and
    /// the other way round.
    package fileprivate(set) var partner: Int?
    /// The UTF-8 ranges of `text` that its partner does not have. None when the two have
    /// too little in common for the words to tell anything.
    package fileprivate(set) var changed: [Range<Int>] = []
    /// Whether the file ends with this line and no line break.
    package fileprivate(set) var endsWithoutNewline = false
  }

  /// The files in the order of the diff. One given without a header has no paths.
  package let files: [File]

  package init(_ text: String) {
    var reader = DiffReader()
    reader.read(DiffReader.lines(of: text))
    files = reader.files
  }

  /// A diff of one file from the hunks of a ``Diff``.
  package init(hunks: [DiffHunk]) {
    var reader = DiffReader()
    for hunk in hunks {
      reader.read(hunk)
    }
    files = reader.files
  }
}

extension DiffHunk {
  /// ``lines`` as they are read: one entry for each line, with its sign. A line break at
  /// the end of an entry ends it, and what follows a break inside one is a further line of
  /// the same kind. An entry with no sign is an unchanged line.
  package var signedLines: [String] {
    lines.flatMap { entry in
      var parts = DiffReader.lines(of: entry).map(String.init)
      if parts.isEmpty {
        parts = [""]
      }
      let first = parts[0].utf8.first
      let sign: String
      if first == UInt8(ascii: "+") {
        sign = "+"
      } else if first == UInt8(ascii: "-") {
        sign = "-"
      } else if first == UInt8(ascii: "\\") {
        sign = "\\"
      } else {
        sign = " "
        if first != UInt8(ascii: " ") {
          parts[0] = sign + parts[0]
        }
      }
      for index in parts.indices.dropFirst() {
        parts[index] = sign + parts[index]
      }
      return parts
    }
  }

  /// Where each side starts and how many lines it has, as a `@@` line says them. A side
  /// with no lines starts at the line before the change, 0 at the start of the file.
  package var ranges: (old: (start: Int, count: Int), new: (start: Int, count: Int)) {
    let lines = signedLines
    // A `\` line is a note about the line before, on neither side.
    let shared = lines.count { !$0.hasPrefix("\\") }
    let oldCount = shared - lines.count { $0.hasPrefix("+") }
    let newCount = shared - lines.count { $0.hasPrefix("-") }
    func start(_ given: Int?, count: Int, other: Int?) -> Int {
      if count > 0 {
        return max(DiffReader.number(given), 1)
      }
      guard let given else {
        return max(DiffReader.number(other), 1) - 1
      }
      return DiffReader.number(given)
    }
    return (
      (start(oldStart, count: oldCount, other: newStart), oldCount),
      (start(newStart, count: newCount, other: oldStart), newCount)
    )
  }
}

private struct DiffReader {
  /// Where a hunk starts and how many lines it says it has on each side.
  private struct HunkRange {
    var signCount = 1
    var oldStart = 1
    var oldCount: Int?
    var newStart = 1
    var newCount: Int?
    var heading: String?
  }

  /// A greater line number is held to this, so that counting on from it stays in bounds.
  private static let greatestNumber = 1_000_000_000

  /// What git puts before an old and a new path with its `diff.mnemonicPrefix`: `i` for the
  /// index, `w` for the working tree, `c` for a commit and `o` for an object.
  private static let mnemonics = [
    ("i/", "w/"), ("c/", "i/"), ("c/", "w/"), ("o/", "w/"),
  ]

  private(set) var files: [DiffPatch.File] = []

  private var isInHunk = false
  /// How many signs each line of the open hunk starts with: one for each old file.
  private var signCount = 1
  /// The lines the open hunk still has by its header. Nil when it does not say.
  private var oldLeft: Int?
  private var newLeft: Int?
  /// The numbers the next lines have.
  private var oldNumber = 1
  private var newNumber = 1
  /// Where the run of removed and added lines at the hunk's end starts.
  private var runStart = 0
  /// Whether the open file's `---` and `+++` lines were read.
  private var hasPaths = false

  /// The lines of `text` without their ends. A last line break ends no further line.
  fileprivate static func lines(of text: String) -> [Substring] {
    var lines = text.utf8.split(separator: 0x0A, omittingEmptySubsequences: false)
    if lines.last?.isEmpty == true {
      lines.removeLast()
    }
    return lines.map { line in
      Substring(line.last == 0x0D ? line.dropLast() : line)
    }
  }

  /// Reads the `-12,3` of a hunk's header. A count that is left out is 1.
  private static func side(
    _ text: Substring, sign: Character
  ) -> (start: Int, count: Int)? {
    guard text.first == sign else {
      return nil
    }
    let numbers = text.dropFirst().split(separator: ",", omittingEmptySubsequences: false)
    guard numbers.count <= 2, let start = Int(numbers[0]), start >= 0 else {
      return nil
    }
    guard numbers.count == 2 else {
      return (number(start), 1)
    }
    guard let count = Int(numbers[1]), count >= 0 else {
      return nil
    }
    return (number(start), count)
  }

  fileprivate static func number(_ number: Int?) -> Int {
    min(max(number ?? 1, 0), greatestNumber)
  }

  /// The paths of a file's `diff` line, when git wrote it. A merge names one for all sides.
  private static func paths(_ line: Substring) -> (old: String, new: String)? {
    guard
      let path = line.rest(after: "diff --cc ") ?? line.rest(after: "diff --combined ")
    else {
      return gitPaths(line)
    }
    return (Self.path(path), Self.path(path))
  }

  /// The paths of `diff --git a/x b/x`. Two paths that differ and are not in quotes part
  /// at the first ` b/`.
  private static func gitPaths(_ line: Substring) -> (old: String, new: String)? {
    guard let rest = line.rest(after: "diff --git ") else {
      return nil
    }
    if rest.utf8.first == UInt8(ascii: "\"") {
      let quoted = rest.utf8.dropFirst()
      var isEscaped = false
      let end = quoted.firstIndex { byte in
        defer { isEscaped = byte == UInt8(ascii: "\\") && isEscaped == false }
        return byte == UInt8(ascii: "\"") && isEscaped == false
      }
      guard let end else {
        return nil
      }
      let new = Substring(rest.utf8[end...].dropFirst(2))
      return (path(Substring(rest.utf8[...end])), path(new))
    }
    let bytes = rest.utf8
    let middle = bytes.index(bytes.startIndex, offsetBy: bytes.count / 2)
    if bytes.count % 2 == 1, bytes[middle] == UInt8(ascii: " ") {
      let old = Substring(bytes[..<middle])
      let new = Substring(bytes[middle...].dropFirst())
      if old == new || old.utf8.dropFirst(2).elementsEqual(new.utf8.dropFirst(2)) {
        return (String(old), String(new))
      }
    }
    guard let split = rest.firstRange(ofBytes: " b/") ?? rest.firstRange(ofBytes: " \"b/")
    else {
      return nil
    }
    let new = rest.utf8[split.lowerBound...].dropFirst()
    return (String(rest[..<split.lowerBound]), path(Substring(new)))
  }

  /// A path without the date after its tab, and out of the quotes git puts round one with
  /// characters that are not plain.
  private static func path(_ text: Substring) -> String {
    guard text.utf8.first == UInt8(ascii: "\"") else {
      return String(Substring(text.utf8.prefix { $0 != 0x09 }))
    }
    var bytes: [UInt8] = []
    var rest = text.utf8.dropFirst()
    while let byte = rest.popFirst(), byte != UInt8(ascii: "\"") {
      guard byte == UInt8(ascii: "\\"), let escape = rest.popFirst() else {
        bytes.append(byte)
        continue
      }
      switch escape {
      case UInt8(ascii: "a"):
        bytes.append(0x07)
      case UInt8(ascii: "b"):
        bytes.append(0x08)
      case UInt8(ascii: "f"):
        bytes.append(0x0C)
      case UInt8(ascii: "0")...UInt8(ascii: "7"):
        var value = Int(escape - UInt8(ascii: "0"))
        for _ in 0..<2 {
          guard let digit = rest.first,
            (UInt8(ascii: "0")...UInt8(ascii: "7")).contains(digit)
          else {
            break
          }
          value = value * 8 + Int(digit - UInt8(ascii: "0"))
          rest.removeFirst()
        }
        bytes.append(UInt8(truncatingIfNeeded: value))
      case UInt8(ascii: "n"):
        bytes.append(0x0A)
      case UInt8(ascii: "r"):
        bytes.append(0x0D)
      case UInt8(ascii: "t"):
        bytes.append(0x09)
      case UInt8(ascii: "v"):
        bytes.append(0x0B)
      default:
        bytes.append(escape)
      }
    }
    // swiftlint:disable:next optional_data_string_conversion
    return String(decoding: bytes, as: UTF8.self)
  }

  // MARK: Lines

  mutating func read(_ lines: [Substring]) {
    guard lines.isEmpty == false else {
      return
    }
    guard
      lines.indices.contains(where: { startsFile(lines, at: $0) || isHunk(lines[$0]) })
    else {
      openHunk(HunkRange())
      for line in lines {
        readBody(line)
      }
      closeHunk()
      return
    }
    var index = 0
    while index < lines.count {
      if isInHunk {
        if isBody(lines, at: index) {
          readBody(lines[index])
          index += 1
          continue
        }
        closeHunk()
      }
      index += readHeader(lines, at: index)
    }
    closeHunk()
  }

  /// Reads a hunk given as lines, each with its sign.
  mutating func read(_ hunk: DiffHunk) {
    var range = HunkRange()
    let (old, new) = hunk.ranges
    (range.oldStart, range.oldCount) = (old.start, old.count)
    (range.newStart, range.newCount) = (new.start, new.count)
    let isNumbered = hunk.oldStart != nil && hunk.newStart != nil
    openHunk(range, isNumbered: isNumbered)
    for line in hunk.signedLines {
      readBody(line[...])
    }
    closeHunk()
  }

  /// Whether the line at `index` belongs to the open hunk.
  private func isBody(_ lines: [Substring], at index: Int) -> Bool {
    let line = lines[index]
    let isWithinCounts = oldLeft.map { $0 > 0 } ?? true || newLeft.map { $0 > 0 } ?? true
    switch line.utf8.first {
    case UInt8(ascii: "\\"):
      return true
    case UInt8(ascii: "+"), UInt8(ascii: " "):
      return true
    case UInt8(ascii: "-"):
      if startsPaths(lines, at: index) {
        // The two lines of the paths read as one removed and one added line, too. Before
        // another hunk they are that only when this one has just these left.
        return index + 2 < lines.count && isHunk(lines[index + 2])
          ? oldLeft == 1 && newLeft == 1
          : oldLeft != 0 && newLeft != 0
      }
      // What `git format-patch` puts between a patch and git's version.
      return isWithinCounts || line != "-- "
    case nil:
      return isWithinCounts
    default:
      return false
    }
  }

  private mutating func readBody(_ line: Substring) {
    let file = files.count - 1
    let hunk = files[file].hunks.count - 1
    guard line.utf8.first != UInt8(ascii: "\\") else {
      let last = files[file].hunks[hunk].lines.count - 1
      if last >= 0 {
        files[file].hunks[hunk].lines[last].endsWithoutNewline = true
      }
      return
    }
    let signs = line.utf8.prefix(signCount).prefix { " +-".utf8.contains($0) }
    let kind: DiffPatch.Line.Kind
    /// Whether the line is in the old file, where a line that is added can be too when
    /// another parent of a merge lacks it.
    let isOld: Bool
    if signs.contains(UInt8(ascii: "+")) {
      kind = .added
      isOld = signs.first != UInt8(ascii: "+")
      files[file].addedCount += 1
    } else if signs.contains(UInt8(ascii: "-")) {
      kind = .removed
      isOld = signs.first == UInt8(ascii: "-")
      files[file].removedCount += 1
    } else {
      kind = .context
      isOld = true
      pairRun()
    }
    files[file].hunks[hunk].lines.append(
      DiffPatch.Line(
        kind: kind,
        oldNumber: isOld && kind != .added ? oldNumber : nil,
        newNumber: kind == .removed ? nil : newNumber,
        text: String(Substring(line.utf8[signs.endIndex...]))
      )
    )
    if isOld {
      oldNumber += 1
      oldLeft = oldLeft.map { max($0 - 1, 0) }
    }
    if kind != .removed {
      newNumber += 1
      newLeft = newLeft.map { max($0 - 1, 0) }
    }
    if kind == .context {
      runStart = files[file].hunks[hunk].lines.count
    }
  }

  // MARK: Hunks

  private mutating func openHunk(_ range: HunkRange, isNumbered: Bool = true) {
    if files.isEmpty {
      files.append(DiffPatch.File())
    }
    // A side with no lines names the line before the hunk instead of its first, but not in
    // the diff of a merge.
    let isPlain = range.signCount == 1
    let oldStart = max(range.oldStart + (isPlain && range.oldCount == 0 ? 1 : 0), 1)
    let newStart = max(range.newStart + (isPlain && range.newCount == 0 ? 1 : 0), 1)
    let file = files.count - 1
    let skipped = oldStart - oldNumber
    let isKnown =
      isNumbered && files[file].hunks.isEmpty == false && skipped >= 0
      && skipped == newStart - newNumber
    files[file].hunks.append(
      DiffPatch.Hunk(heading: range.heading, skippedLines: isKnown ? skipped : nil)
    )
    isInHunk = true
    signCount = range.signCount
    oldLeft = range.oldCount
    newLeft = range.newCount
    oldNumber = oldStart
    newNumber = newStart
    runStart = 0
  }

  private mutating func closeHunk() {
    if isInHunk {
      pairRun()
      isInHunk = false
    }
  }

  /// Pairs the first removed line of the run with its first added one, and so on.
  private mutating func pairRun() {
    let file = files.count - 1
    let hunk = files[file].hunks.count - 1
    let run = runStart..<files[file].hunks[hunk].lines.count
    guard run.count > 1 else {
      return
    }
    // Only the indices are kept: with a copy of the lines at hand, each change would copy
    // the whole hunk.
    let kinds = files[file].hunks[hunk].lines[run].map(\.kind)
    let removed = run.filter { kinds[$0 - run.lowerBound] == .removed }
    let added = run.filter { kinds[$0 - run.lowerBound] == .added }
    for (old, new) in zip(removed, added) {
      let words = ChangedWords(
        old: files[file].hunks[hunk].lines[old].text,
        new: files[file].hunks[hunk].lines[new].text
      )
      files[file].hunks[hunk].lines[old].partner = new
      files[file].hunks[hunk].lines[old].changed = words.old
      files[file].hunks[hunk].lines[new].partner = old
      files[file].hunks[hunk].lines[new].changed = words.new
    }
  }

  private func isHunk(_ line: Substring) -> Bool {
    line.utf8.starts(with: "@@".utf8)
  }

  /// Reads `@@ -12,3 +12,4 @@ heading`, or that of a merge, with one more `@` and one more
  /// old side for each further parent. Without numbers the hunk counts from 1, and its lines
  /// are all that follow.
  private func hunkRange(_ line: Substring) -> HunkRange {
    let markCount = line.utf8.prefix { $0 == UInt8(ascii: "@") }.count
    let rest = line.utf8.dropFirst(markCount)
    var range = HunkRange(signCount: markCount - 1)
    var found = 0
    let end = rest.firstIndex { byte in
      found = byte == UInt8(ascii: "@") ? found + 1 : 0
      return found == markCount
    }
    guard let end else {
      return range
    }
    let heading = Substring(rest[end...].dropFirst()).drop { $0 == " " }
    range.heading = heading.isEmpty ? nil : String(heading)
    let sides = Substring(rest[..<end].dropLast(markCount - 1)).split(separator: " ")
    guard sides.count == markCount, let first = sides.first, let last = sides.last,
      let old = Self.side(first, sign: "-"), let new = Self.side(last, sign: "+")
    else {
      return range
    }
    (range.oldStart, range.oldCount) = old
    (range.newStart, range.newCount) = new
    return range
  }

  // MARK: Headers

  private func startsPaths(_ lines: [Substring], at index: Int) -> Bool {
    lines[index].utf8.starts(with: "--- ".utf8) && index + 1 < lines.count
      && lines[index + 1].utf8.starts(with: "+++ ".utf8)
  }

  private func startsFile(_ lines: [Substring], at index: Int) -> Bool {
    let line = lines[index]
    return startsPaths(lines, at: index) || line.utf8.starts(with: "diff -".utf8)
      || binaryPaths(line) != nil
  }

  /// Reads the header at `index` and gives how many lines it takes. A line that is no
  /// header is passed over.
  private mutating func readHeader(_ lines: [Substring], at index: Int) -> Int {
    let line = lines[index]
    if isHunk(line) {
      openHunk(hunkRange(line))
    } else if startsPaths(lines, at: index) {
      if files.isEmpty || hasPaths || files[files.count - 1].hunks.isEmpty == false {
        openFile()
      }
      readPaths(
        old: Self.path(lines[index].dropFirst(4)),
        new: Self.path(lines[index + 1].dropFirst(4))
      )
      return 2
    } else if line.utf8.starts(with: "diff -".utf8) {
      openFile()
      if let paths = Self.paths(line) {
        readPaths(old: paths.old, new: paths.new)
        hasPaths = false
      }
    } else if let paths = binaryPaths(line) {
      if files.isEmpty || files[files.count - 1].isBinary || hasPaths {
        openFile()
      }
      files[files.count - 1].isBinary = true
      if files[files.count - 1].newPath == nil, files[files.count - 1].oldPath == nil {
        readPaths(old: paths.old, new: paths.new)
      }
    } else if files.isEmpty == false, files[files.count - 1].hunks.isEmpty {
      return readDetail(lines, at: index)
    }
    return 1
  }

  /// Reads one of the lines git puts between a file's first line and its hunks.
  private mutating func readDetail(_ lines: [Substring], at index: Int) -> Int {
    let line = lines[index]
    let file = files.count - 1
    if line.utf8.starts(with: "new file mode".utf8) {
      files[file].change = .added
      files[file].oldPath = nil
    } else if line.utf8.starts(with: "deleted file mode".utf8) {
      files[file].change = .deleted
      files[file].newPath = nil
    } else if let path = line.rest(after: "rename from ") {
      files[file].change = .renamed
      files[file].oldPath = Self.path(path)
    } else if let path = line.rest(after: "rename to ") {
      files[file].change = .renamed
      files[file].newPath = Self.path(path)
    } else if let path = line.rest(after: "copy from ") {
      files[file].change = .copied
      files[file].oldPath = Self.path(path)
    } else if let path = line.rest(after: "copy to ") {
      files[file].change = .copied
      files[file].newPath = Self.path(path)
    } else if line == "GIT binary patch" || line == "Binary files differ" {
      files[file].isBinary = true
    } else if hasPaths, let sign = line.utf8.first, "+- ".utf8.contains(sign) {
      openHunk(HunkRange())
      return 0
    }
    return 1
  }

  private mutating func openFile() {
    files.append(DiffPatch.File())
    hasPaths = false
    oldNumber = 1
    newNumber = 1
  }

  /// Whether git's prefixes stand before the paths of the open file. Directories can have
  /// the same names, so what the lines before these say of the file decides where it can.
  private func arePrefixed(old: String?, new: String?) -> Bool {
    let file = files[files.count - 1]
    let oldRest = old?.utf8.dropFirst(2)
    let newRest = new?.utf8.dropFirst(2)
    guard let old, let new, let oldRest, let newRest else {
      let path = old ?? new ?? ""
      let known = file.oldPath ?? file.newPath
      return known != path
        && (known.map { (oldRest ?? newRest)?.elementsEqual($0.utf8) ?? false } ?? false
          || path.hasPrefix(old == nil ? "b/" : "a/"))
    }
    if file.change == .renamed || file.change == .copied {
      return oldRest.elementsEqual(file.oldPath?.utf8 ?? "".utf8)
        && newRest.elementsEqual(file.newPath?.utf8 ?? "".utf8)
    }
    if old.hasPrefix("a/"), new.hasPrefix("b/") {
      return true
    }
    let isPair = ([("a/", "b/")] + Self.mnemonics).contains { first, second in
      old.hasPrefix(first) && new.hasPrefix(second)
        || old.hasPrefix(second) && new.hasPrefix(first)
    }
    return isPair && oldRest.elementsEqual(newRest)
  }

  /// Takes the paths of the open file, without the prefixes git puts before them.
  private mutating func readPaths(old: String, new: String) {
    let file = files.count - 1
    let hasOld = old != "/dev/null"
    let hasNew = new != "/dev/null"
    let isPrefixed = arePrefixed(old: hasOld ? old : nil, new: hasNew ? new : nil)
    let prefixLength = isPrefixed ? 2 : 0
    files[file].oldPath =
      hasOld ? String(Substring(old.utf8.dropFirst(prefixLength))) : nil
    files[file].newPath =
      hasNew ? String(Substring(new.utf8.dropFirst(prefixLength))) : nil
    if hasOld == false, hasNew {
      files[file].change = .added
    } else if hasOld, hasNew == false {
      files[file].change = .deleted
    }
    hasPaths = true
  }

  /// The paths of `Binary files a/x and b/x differ`.
  private func binaryPaths(_ line: Substring) -> (old: String, new: String)? {
    guard let rest = line.rest(after: "Binary files "), rest.hasSuffix(" differ"),
      let middle = rest.firstRange(ofBytes: " and ")
    else {
      return nil
    }
    return (
      Self.path(rest[..<middle.lowerBound]),
      Self.path(rest[middle.upperBound...].dropLast(" differ".count))
    )
  }
}

extension Substring {
  /// What follows `prefix`, or nil when the text does not start with it.
  fileprivate func rest(after prefix: String) -> Substring? {
    utf8.starts(with: prefix.utf8)
      ? Substring(utf8.dropFirst(prefix.utf8.count)) : nil
  }

  fileprivate func firstRange(ofBytes text: Substring) -> Range<Index>? {
    var start = startIndex
    while start < endIndex {
      let rest = utf8[start...]
      if rest.starts(with: text.utf8) {
        return start..<utf8.index(start, offsetBy: text.utf8.count)
      }
      start = utf8.index(after: start)
    }
    return nil
  }
}
