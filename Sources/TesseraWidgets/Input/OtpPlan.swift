import TesseraTerminalCore

/// Where the cells of a one-time code and the dashes between its groups stand in a width:
/// the one place its drawing, its presses and its described parts read them.
struct OtpPlan: Equatable {
  /// How the cells are drawn.
  enum Form: Equatable {
    /// One field to a group, split by hairlines.
    case joined
    /// The one-row form a width too narrow for the code's own look draws, with a dash
    /// between groups while there is room for it.
    case line(dashes: Bool)
    /// A ring of its own around each cell.
    case rings
    /// Each character over a rule.
    case underline
    /// A one-row well for each cell.
    case wells

    /// The columns from the start of one cell of a group to the start of the next.
    fileprivate var stride: Int {
      switch self {
      case .joined, .line: 2
      case .rings, .wells: 3
      case .underline: 4
      }
    }

    /// The blank and dash columns between two groups.
    fileprivate var groupGap: Int {
      self == .line(dashes: false) ? 1 : 3
    }

    /// The rows of the cells.
    var rows: Int {
      switch self {
      case .joined, .rings: 3
      case .underline: 2
      case .line, .wells: 1
      }
    }

    /// The row the characters and the dashes stand on.
    var textRow: Int { rows == 3 ? 1 : 0 }

    /// The columns of a group of `count` cells.
    fileprivate func columns(of count: Int) -> Int {
      switch self {
      case .joined: stride * count + 1
      case .line, .underline: stride * count - 1
      case .rings, .wells: stride * count
      }
    }
  }

  /// The number of cells.
  let length: Int
  /// The cells to a group; the length for one group.
  let group: Int
  /// The form the width has room for.
  let form: Form

  /// The columns and rows of the cells.
  var size: TerminalSize {
    TerminalSize(
      columns: Self.columns(length: length, group: group, form: form), rows: form.rows)
  }

  /// The number of groups.
  var groups: Int { (length + group - 1) / group }

  /// `length` cells in groups of `group` in `width` columns: in `look` where they fit, and
  /// else in the one-row form.
  init(length: Int, group: Int, look: Form, width: Int?) {
    self.length = length
    self.group = group
    guard let width, Self.columns(length: length, group: group, form: look) > width else {
      form = look
      return
    }
    let dashed = Self.columns(length: length, group: group, form: .line(dashes: true))
    form = .line(dashes: dashed <= width)
  }

  private static func columns(length: Int, group: Int, form: Form) -> Int {
    let whole = length / group
    let rest = length % group
    let groups = whole + (rest == 0 ? 0 : 1)
    return whole * form.columns(of: group) + (rest == 0 ? 0 : form.columns(of: rest))
      + (groups - 1) * form.groupGap
  }

  /// The number of cells in the group at `index`.
  func count(inGroup index: Int) -> Int {
    min(group, length - index * group)
  }

  /// The first column of the group at `index`.
  func start(ofGroup index: Int) -> Int {
    index * (form.columns(of: group) + form.groupGap)
  }

  /// The column the dash after the group at `index` stands on; `nil` where none is drawn.
  func dash(afterGroup index: Int) -> Int? {
    guard index + 1 < groups, form != .line(dashes: false) else {
      return nil
    }
    return start(ofGroup: index) + form.columns(of: group) + 1
  }

  /// The first column of the cell at `cell`, its ring or hairline included.
  func start(ofCell cell: Int) -> Int {
    start(ofGroup: cell / group) + (cell % group) * form.stride
  }

  /// The column the character of the cell at `cell` stands on.
  func column(ofCell cell: Int) -> Int {
    switch form {
    case .line: start(ofCell: cell)
    case .joined, .rings, .underline, .wells: start(ofCell: cell) + 1
    }
  }

  /// The columns a press on which is a press on the cell at `cell`. A hairline two cells
  /// share is the later one's.
  func columns(ofCell cell: Int) -> Range<Int> {
    let start = start(ofCell: cell)
    let closes = cell % group == count(inGroup: cell / group) - 1
    let width =
      switch form {
      case .joined: closes ? 3 : 2
      case .line: 1
      case .rings, .underline, .wells: 3
      }
    return start..<start + width
  }

  /// The cell drawn at `position`; `nil` on a dash, a blank or below the cells.
  func cell(at position: TerminalPosition) -> Int? {
    guard (0..<form.rows).contains(position.row) else {
      return nil
    }
    return (0..<length).first { columns(ofCell: $0).contains(position.column) }
  }
}
