import Foundation
import TernWire

/// One surface a recording opened, as the document stood at a step.
public struct Surface: Sendable {
  /// The surface's id.
  public var id: String
  /// The surface's title, when it opened with one.
  public var title: String?
  /// The surface's role, when it opened with one.
  public var role: String?
  /// How the surface takes its place in the terminal, when it opened saying so.
  public var mode: SurfaceMode?
  /// Whether the surface is still open.
  public var isOpen: Bool
  /// The surface's nodes.
  public var document: Document
}

/// The surfaces of a recording after one of its messages.
public struct Step: Sendable {
  /// Every surface the recording has opened and not discarded, in the order it opened them.
  public var surfaces: [Surface]

  /// The surface an app shows: the last one still open, or else the last one closed.
  public var shown: Surface? {
    surfaces.last { $0.isOpen } ?? surfaces.last
  }
}

/// A recording of a program talking to a terminal, read from its JSON Lines.
///
/// Each line is one message with its `verb` and `body`. The recording keeps the messages that
/// change a surface (`o`, `f` and `x`) as steps, and the width of the terminal that answered
/// the program's `hello`.
public struct Recording: Sendable {
  /// The width of the stand-in terminal that recorded a session, whose `hello` reply a
  /// recording does not list: 45 columns.
  public static let defaultColumns = 45

  /// The recording's name: its file's name without the extension.
  public let name: String
  /// The width of the terminal the program was talking to.
  public let columns: Int
  /// The surfaces after each message that changed one.
  public let steps: [Step]
  /// Each operation no document could apply, with where it was: frame, message and reason.
  public let rejections: [String]

  /// The recording `lines` spell, named `name`.
  public init(name: String, lines: some Sequence<String>) throws {
    self.name = name
    var columns = Self.defaultColumns
    var steps: [Step] = []
    var rejections: [String] = []
    var table = SurfaceTable()
    for (index, line) in lines.enumerated() where !line.isEmpty {
      let message = try JSONValue(parsing: Array(line.utf8))
      guard case .object(let fields) = message, case .string(let verb)? = fields["verb"],
        let body = fields["body"]
      else { throw ReplayError.malformed(recording: name, line: index + 1) }
      switch verb {
      case "r":
        if case .object(let answer) = body, case .integer(let width)? = answer["cols"] {
          columns = width
        }
      case "o":
        try table.open(Open(json: body))
        steps.append(Step(surfaces: table.surfaces))
      case "x":
        let close = try Close(json: body)
        guard table.close(close.id, keeping: close.keep != false) else {
          rejections.append(
            "line \(index + 1): `x` closes `\(close.id)`, which is not open")
          break
        }
        steps.append(Step(surfaces: table.surfaces))
      case "f":
        let frame = try Frame(json: body)
        guard let faults = try? table.apply(frame) else {
          rejections.append(
            "line \(index + 1): `f` is for `\(frame.surface)`, which is not open")
          break
        }
        for (number, fault) in faults {
          rejections.append("line \(index + 1), operation \(number + 1): \(fault)")
        }
        steps.append(Step(surfaces: table.surfaces))
      default:
        break
      }
    }
    self.columns = columns
    self.steps = steps
    self.rejections = rejections
  }

  /// The recording in the file at `url`, named for it.
  public init(contentsOf url: URL) throws {
    let text = try String(contentsOf: url, encoding: .utf8)
    try self.init(
      name: url.deletingPathExtension().lastPathComponent,
      lines: text.split(separator: "\n", omittingEmptySubsequences: false).map(
        String.init)
    )
  }
}

/// Why a recording is not read.
public enum ReplayError: Error, Hashable, Sendable, CustomStringConvertible {
  /// A line is not a message with a verb and a body.
  case malformed(recording: String, line: Int)

  public var description: String {
    switch self {
    case .malformed(let recording, let line):
      "`\(recording)`, line \(line) is not a message with a verb and a body"
    }
  }
}
