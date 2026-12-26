/// The edits a person made to a text, each of which can be taken back and made again.
///
/// The history keeps what each edit took out and put in, never the whole text, so it fits one
/// text alone: the one its last edit made. Whoever holds it drops it when the text becomes
/// another one.
///
/// A step is what one undo takes back:
///
/// - a run of characters typed one after another, up to a line break or a new word after
///   blanks;
/// - a run of characters deleted one after another;
/// - any other edit by itself: a paste, a cut, a completion, a word or a line deleted, a line
///   break.
///
/// ``endRun()`` ends a run, as a move of the caret does.
struct TextEditHistory: Equatable, Sendable {
  /// What an edit is to the one before it.
  enum Kind: Equatable, Sendable {
    /// A step of its own.
    case alone
    /// One character deleted beside the caret.
    case deleting
    /// One character typed.
    case typing

    /// The kind of the edit `command` makes from `edit`.
    init(_ command: TextEditCommand?, from edit: TextEditState) {
      switch command {
      case .insert(let text)? where text.count == 1 && text.first?.isNewline == false:
        self = .typing
      case .delete(.characterBack)?, .delete(.characterForward)?:
        self = edit.selection.isEmpty ? .deleting : .alone
      default:
        self = .alone
      }
    }
  }

  /// The caret and the other end of the selection.
  struct Caret: Equatable, Sendable {
    let cursor: Int
    let anchor: Int

    init(_ edit: TextEditState) {
      cursor = edit.cursor
      anchor = edit.anchor
    }
  }

  /// `removed` replaced by `inserted` at the byte `start`, with the caret before and after.
  private struct Step: Equatable, Sendable {
    var start: Int
    var removed: String
    var inserted: String
    let before: Caret
    var after: Caret

    var size: Int { removed.utf8.count + inserted.utf8.count }

    /// Puts `next` of the same `kind` into this step, or returns `false` when it starts
    /// another.
    mutating func join(_ next: Self, as kind: Kind) -> Bool {
      guard next.before == after else {
        return false
      }
      switch kind {
      case .alone:
        return false
      case .typing:
        // What is hidden in a selection stays, after what is typed over it.
        guard next.removed.isEmpty,
          (start...start + inserted.utf8.count).contains(next.start)
        else {
          return false
        }
        let place = inserted.index(atUTF8: next.start - start)
        let startsWord =
          inserted[..<place].last?.isWhitespace == true
          && next.inserted.first?.isWhitespace == false
        guard !startsWord else {
          return false
        }
        inserted.insert(contentsOf: next.inserted, at: place)
      case .deleting:
        guard next.inserted.isEmpty, inserted.isEmpty else {
          return false
        }
        if next.start == start {
          removed += next.removed
        } else if next.start + next.removed.utf8.count == start {
          removed = next.removed + removed
          start = next.start
        } else {
          return false
        }
      }
      after = next.after
      return true
    }
  }

  /// The most steps kept.
  static let stepLimit = 200
  /// The most bytes of text kept. The last edit is kept however large it is.
  static let sizeLimit = 8 * 1_024 * 1_024

  private var done: [Step] = []
  /// The steps taken back, the last of them last.
  private var undone: [Step] = []
  /// The kind of the last step while the next edit may still join it.
  private var run: Kind?
  private var size = 0

  var canUndo: Bool { !done.isEmpty }
  var canRedo: Bool { !undone.isEmpty }

  /// `text` with `old` at the byte `start` replaced by `new`, or `nil` when it is not there.
  private static func replacing(
    _ old: String, with new: String, at start: Int, in text: String
  ) -> String? {
    let end = start + old.utf8.count
    guard end <= text.utf8.count else {
      return nil
    }
    let range = text.range(start..<end)
    guard text.utf8[range].elementsEqual(old.utf8) else {
      return nil
    }
    var text = text
    text.replaceSubrange(range, with: new)
    return text
  }

  /// Keeps the edit that made `old` into `new` by replacing the bytes `replaced`, and took
  /// the caret from `before` to `after`. What was taken back can no longer be made again.
  mutating func record(
    _ kind: Kind, replacing replaced: Range<Int>, from old: String, to new: String,
    before: TextEditState, after: TextEditState
  ) {
    let end = replaced.upperBound + new.utf8.count - old.utf8.count
    let step = Step(
      start: replaced.lowerBound, removed: String(old[old.range(replaced)]),
      inserted: String(new[new.range(replaced.lowerBound..<end)]), before: Caret(before),
      after: Caret(after))
    guard !step.removed.utf8.elementsEqual(step.inserted.utf8) else {
      return
    }
    size -= undone.reduce(0) { $0 + $1.size }
    undone = []
    size += step.size
    if run != kind || !done[done.count - 1].join(step, as: kind) {
      done.append(step)
    }
    run = kind == .alone ? nil : kind
    while done.count > Self.stepLimit || size > Self.sizeLimit && done.count > 1 {
      size -= done.removeFirst().size
    }
  }

  /// Ends the run of typing or deleting: the next edit is a step of its own.
  mutating func endRun() {
    run = nil
  }

  /// `text` before the last step, the caret there was, and the bytes of `text` this
  /// replaces, or `nil` with nothing to take back.
  mutating func undo(
    in text: String
  ) -> (text: String, caret: Caret, replaced: Range<Int>)? {
    guard let step = done.last,
      let text = Self.replacing(
        step.inserted, with: step.removed, at: step.start, in: text)
    else {
      return nil
    }
    done.removeLast()
    undone.append(step)
    run = nil
    return (text, step.before, step.start..<step.start + step.inserted.utf8.count)
  }

  /// `text` with the step taken back last made again, the caret it left, and the bytes of
  /// `text` this replaces, or `nil` with nothing taken back.
  mutating func redo(
    in text: String
  ) -> (text: String, caret: Caret, replaced: Range<Int>)? {
    guard let step = undone.last,
      let text = Self.replacing(
        step.removed, with: step.inserted, at: step.start, in: text)
    else {
      return nil
    }
    undone.removeLast()
    done.append(step)
    run = nil
    return (text, step.after, step.start..<step.start + step.removed.utf8.count)
  }
}
