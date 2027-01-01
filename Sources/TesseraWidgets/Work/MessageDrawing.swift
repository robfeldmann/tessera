import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

// MARK: - Figures

/// One stretch of the words around a message's body, where it stands on its row.
struct MessageItem: Equatable, Sendable {
  /// An action or a reaction is named by its place in the program's list, from 0.
  enum Part: Equatable, Sendable {
    case action(Int)
    case author
    case clock
    case reaction(Int)
    case status
    case time
  }

  var part: Part
  var column = 0
  /// The cells before the words: a cap of a chip, or an action's padding.
  var leading = 0
  var text: String
  /// The cells after the words.
  var trailing = 0

  var width: Int { leading + cellWidth(of: text) + trailing }
}

extension [MessageItem] {
  /// The column after the last item of this row.
  fileprivate var end: Int { last.map { $0.column + $0.width } ?? 0 }

  fileprivate func shifted(by columns: Int) -> Self {
    map { item in
      var item = item
      item.column += columns
      return item
    }
  }
}

/// What a message says around its body, and where that stands at a width.
struct MessageFigures: Equatable, Sendable {
  /// The cells of an avatar's tile, and those a message that is not your own starts in
  /// by: the tile's and one blank. The avatar is offered both, so the mark of its status
  /// stands in the blank.
  static let avatarColumns = 4
  static let avatarInset = avatarColumns + 1

  /// Whether the message is the person's own, which stands at the right.
  var isOwn: Bool
  /// Whether the body stands on a block.
  var isBlock: Bool
  var isContinued: Bool
  var isPending: Bool
  var author: String
  var time: String
  /// The short line under the body, empty for none.
  var status: String
  var reactions: [MessageReaction]
  /// Whether a person can press the reactions.
  var arePressable: Bool
  var actions: [MessageAct]
  /// The frame of the spinner before the words of a busy action, one cell.
  var spinner = " "
  /// What the `copy` action reads once the body was sent to the clipboard.
  var copyDone: String
  /// Whether the `copy` action says so now.
  var hasCopied: Bool
  var charset: Charset

  var inset: Int { isOwn ? 0 : Self.avatarInset }
  /// The blank rows the message brings above itself.
  var top: Int { isContinued ? 0 : 1 }
  var showsAvatar: Bool { !isOwn && !isContinued }
  /// Whether rows stand above the body, saying who spoke or when.
  var hasHeader: Bool { showsAvatar && !(author.isEmpty && time.isEmpty) }

  /// The columns the header and the footer ask for when no width is asked of them.
  func naturalColumns(headerInset: Int) -> Int {
    let all = 10_000
    let widest = { (rows: [[MessageItem]]) in
      rows.map { $0.end - ($0.first?.column ?? 0) }.max()
    }
    // The message is no wider for the two seconds that an action reads longer.
    var resting = self
    resting.hasCopied = false
    return max(
      widest(header(in: all)).map { $0 + headerInset } ?? 0,
      widest(resting.footer(in: all)).map { $0 + inset } ?? 0)
  }

  /// The most columns a block takes in a message `width` wide.
  private func blockColumns(in width: Int) -> Int {
    min(width * 3 / 4, max(width - inset, 0))
  }

  /// The columns the body is offered in a message `width` wide.
  func bodyOffer(in width: Int) -> Int {
    isBlock ? max(blockColumns(in: width) - 2, 0) : max(width - inset, 0)
  }

  /// The narrowest message that offers its body `columns`.
  func width(forBody columns: Int) -> Int {
    guard isBlock else {
      return inset + columns
    }
    let block = columns + 2
    return max((block * 4 + 2) / 3, inset + block)
  }

  /// The rows above the body, who said it and when, in the `room` columns they have beside
  /// the avatar.
  func header(in room: Int) -> [[MessageItem]] {
    guard hasHeader else {
      return []
    }
    var rows = wrapped(author, as: .author, in: room)
    let timeColumns = cellWidth(of: time)
    if let last = rows.indices.last, timeColumns > 0,
      rows[last].end + 2 + timeColumns <= room
    {
      rows[last].append(
        MessageItem(part: .time, column: rows[last].end + 2, text: time))
    } else {
      rows += wrapped(time, as: .time, in: room)
    }
    return rows
  }

  /// The rows under the body: the reactions, then the status and the actions. Your own
  /// stand at the right, the actions before the status.
  func footer(in width: Int) -> [[MessageItem]] {
    let room = isOwn ? width : max(width - inset, 0)
    guard room > 0 else {
      return []
    }
    var rows = reactionRows(in: room)
    var statusRows = statusRows(in: room)
    var buttons = actions.enumerated().map { place, action in
      var words = action.title
      if action.isBusy {
        words = words.isEmpty ? spinner : "\(spinner) \(words)"
      } else if let icon = action.icon?.glyph(in: charset) {
        words = words.isEmpty ? icon.text : icon.beforeLabel + words
      }
      return MessageItem(
        part: .action(place), leading: 1, text: cut(words, to: room),
        trailing: 1)
    }
    // The last button of a row draws no padding after it, so it may end at the edge.
    let total = buttons.reduce(-1) { $0 + $1.width }
    if !buttons.isEmpty {
      // In your own message the buttons stand before the status, never after it: the status
      // ends at the block's edge whether they are drawn or not. They keep the padding after
      // the last one, and a blank then parts them from the words.
      if isOwn, statusRows.count == 1, total + 2 + statusRows[0].end <= room {
        let row = placed(buttons, from: 0)
        statusRows[0] = row + statusRows[0].shifted(by: total + 2)
      } else if !isOwn, let last = statusRows.indices.last,
        statusRows[last].end + 1 + total <= room
      {
        buttons = placed(buttons, from: statusRows[last].end + 1)
        buttons[buttons.count - 1].trailing = 0
        statusRows[last] += buttons
      } else {
        statusRows += buttonRows(buttons, in: room)
      }
    }
    rows += statusRows
    // The rows are made of the words at rest, so what says it copied wraps nothing.
    if hasCopied {
      rows = rows.map { sayingCopied($0, in: room) }
    }
    return rows.map { row in
      row.shifted(by: isOwn ? max(width - row.end, 0) : inset)
    }
  }

  /// `buttons` side by side, the first at `column`.
  private func placed(_ buttons: [MessageItem], from column: Int) -> [MessageItem] {
    var column = column
    return buttons.map { button in
      var button = button
      button.column = column
      column += button.width
      return button
    }
  }

  /// `row` with its `copy` action saying that it copied, and what stands after it moved
  /// by the difference. Where the word would take the row past `room`, the check mark
  /// stands alone, as wide as the word at rest was.
  private func sayingCopied(_ row: [MessageItem], in room: Int) -> [MessageItem] {
    var row = row
    for index in row.indices {
      guard case .action(let place) = row[index].part, actions[place].action == .copy
      else {
        continue
      }
      let check = IconName.check.glyph(in: charset)
      let resting = cellWidth(of: row[index].text)
      var words = check.beforeLabel + copyDone
      if row.end - resting + cellWidth(of: words) > room {
        // A label shorter than the mark stays: the mark would push its neighbours.
        let blank = resting - cellWidth(of: check.text)
        words =
          blank < 0 ? row[index].text : check.text + String(repeating: " ", count: blank)
      }
      row[index].text = words
      for later in row.indices.dropFirst(index + 1) {
        row[later].column += cellWidth(of: words) - resting
      }
    }
    return row
  }

  private func reactionRows(in room: Int) -> [[MessageItem]] {
    var rows: [[MessageItem]] = []
    for (place, reaction) in reactions.enumerated() {
      let count = reaction.count.map { $0 > 0 ? " \($0)" : "" } ?? ""
      var chip = MessageItem(
        part: .reaction(place), leading: 1,
        text: cut(reaction.text + count, to: room - 2), trailing: 1)
      if let last = rows.indices.last, rows[last].end + 1 + chip.width <= room {
        chip.column = rows[last].end + 1
        rows[last].append(chip)
      } else {
        rows.append([chip])
      }
    }
    return rows
  }

  private func statusRows(in room: Int) -> [[MessageItem]] {
    guard isPending else {
      return wrapped(status, as: .status, in: room)
    }
    let mark = MessageItem(
      part: .clock, text: IconName.clock.glyph(in: charset).beforeLabel)
    var rows = wrapped(status, as: .status, in: room - mark.width)
      .map { $0.shifted(by: mark.width) }
    if rows.isEmpty {
      return [[mark]]
    }
    rows[0].insert(mark, at: 0)
    return rows
  }

  private func buttonRows(_ buttons: [MessageItem], in room: Int) -> [[MessageItem]] {
    var rows: [[MessageItem]] = []
    for var button in buttons {
      if let last = rows.indices.last, rows[last].end + button.width - 1 <= room {
        button.column = rows[last].end
        rows[last].append(button)
      } else {
        button.leading = 0
        rows.append([button])
      }
    }
    for index in rows.indices {
      rows[index][rows[index].count - 1].trailing = 0
    }
    return rows
  }

  private func wrapped(
    _ text: String, as part: MessageItem.Part, in room: Int
  ) -> [[MessageItem]] {
    guard !text.isEmpty, room > 0 else {
      return []
    }
    let words = TextRows(text.withoutPrivateUse(in: charset))
    return words.wrappedRows(in: room).map {
      [MessageItem(part: part, text: String(words.content[$0]))]
    }
  }

  private func cut(_ text: String, to columns: Int) -> String {
    CellText.cut(
      text.withoutPrivateUse(in: charset).onOneRow, to: max(columns, 0),
      mark: charset == .ascii ? "~" : "…")
  }
}

// MARK: - Layout

/// Which part of a message a subview is.
enum MessagePartKey: LayoutValueKey {
  enum Part: Equatable, Sendable {
    case avatar
    case block
    case body
    case footer
    case header
    /// Over the body: the fill of its block, or the fading of a message on its way.
    case overBody
  }

  static let defaultValue = Part.body
}

/// Places a message's avatar, its header, its body on its block, and its footer.
struct MessageLayout: Equatable, Layout {
  var figures: MessageFigures
  var placement: MessagePlacement

  private func subview(
    _ part: MessagePartKey.Part, in subviews: Subviews
  ) -> Subviews.Element? {
    subviews.first { $0[MessagePartKey.self] == part }
  }

  private func bodySize(in width: Int, subviews: Subviews) -> TerminalSize {
    let offer = figures.bodyOffer(in: width)
    let size =
      subview(.body, in: subviews)?.sizeThatFits(
        ProposedSize(width: offer, height: nil))
      ?? TerminalSize(columns: 0, rows: 0)
    return TerminalSize(columns: min(size.columns, offer), rows: size.rows)
  }

  private func avatarRows(subviews: Subviews) -> Int {
    guard let avatar = subview(.avatar, in: subviews) else {
      return 0
    }
    return avatar.sizeThatFits(
      ProposedSize(width: MessageFigures.avatarInset, height: nil)
    ).rows
  }

  /// The column the header starts in: the one the body does, or a blank after an avatar
  /// that is wider than that, as a tile with an ASCII status sign is.
  private func headerInset(in width: Int, subviews: Subviews) -> Int {
    guard figures.hasHeader, let avatar = subview(.avatar, in: subviews) else {
      return figures.inset
    }
    let columns = avatar.sizeThatFits(ProposedSize(width: nil, height: nil)).columns
    return columns > figures.inset ? min(columns + 1, width) : figures.inset
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let width =
      proposal.width
      ?? max(
        figures.naturalColumns(headerInset: headerInset(in: .max, subviews: subviews)),
        figures.width(
          forBody: subview(.body, in: subviews)?.sizeThatFits(
            ProposedSize(width: nil, height: nil)
          ).columns ?? 0))
    let said =
      figures.header(in: max(width - headerInset(in: width, subviews: subviews), 0)).count
      + bodySize(in: width, subviews: subviews).rows
      + figures.footer(in: width).count
    let pictured = figures.showsAvatar ? avatarRows(subviews: subviews) : 0
    return TerminalSize(columns: width, rows: figures.top + max(said, pictured))
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    placement.rows = bounds.size.rows
    let width = bounds.size.columns
    let body = bodySize(in: width, subviews: subviews)
    let headerInset = headerInset(in: width, subviews: subviews)
    let headerColumns = max(width - headerInset, 0)
    let header = figures.header(in: headerColumns).count
    let footer = figures.footer(in: width).count
    let left = bounds.origin.column
    let top = bounds.origin.row + figures.top
    let blockColumns = body.rows > 0 ? body.columns + 2 : 0
    let blockColumn =
      left + (figures.isOwn ? max(width - blockColumns, 0) : figures.inset)
    let bodyColumn = figures.isBlock ? blockColumn + 1 : left + figures.inset
    for subview in subviews {
      let rect: Rect
      var isDrawn = true
      switch subview[MessagePartKey.self] {
      case .avatar:
        // Offered its own rows where it is not drawn too, so it is never cut short.
        rect = Rect(
          column: left, row: top,
          columns: max(headerInset - 1, MessageFigures.avatarInset),
          rows: avatarRows(subviews: subviews))
        isDrawn = figures.showsAvatar
      case .block:
        rect = Rect(
          column: blockColumn, row: top + header,
          columns: figures.isBlock ? blockColumns : 0, rows: body.rows)
      case .body, .overBody:
        rect = Rect(
          column: bodyColumn, row: top + header, columns: body.columns, rows: body.rows)
      case .footer:
        rect = Rect(
          column: left, row: bounds.origin.row + bounds.size.rows - footer,
          columns: width, rows: footer)
      case .header:
        rect = Rect(
          column: left + headerInset, row: top, columns: headerColumns, rows: header)
      }
      subview.place(
        at: rect.origin,
        proposal: ProposedSize(width: rect.size.columns, height: rect.size.rows),
        clip: isDrawn
          ? rect.intersection(bounds)
            ?? Rect(column: left, row: bounds.origin.row, columns: 0, rows: 0)
          : Rect(column: left, row: bounds.origin.row, columns: 0, rows: 0))
    }
  }
}

// MARK: - Drawing

/// The block under a message's body: the raised fill, or, where no fill paints, an edge at
/// each side. A message still on its way draws neither.
struct MessageBlock: Equatable, _BlankLeafView {
  var isPainted: Bool

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    guard isPainted, columns > 1 else {
      return
    }
    let roles = environment.styleRoles
    let surface = roles[.surface]
    let isFilled =
      surface.background != .default || surface.attributes.contains(.reverse)
    let fill = String(repeating: " ", count: columns)
    let edge = environment.charset == .ascii ? "|" : "│"
    for row in 0..<region.bounds.size.rows {
      if isFilled {
        region.write(fill, at: TerminalPosition(column: 0, row: row), style: surface)
      } else {
        for column in [0, columns - 1] {
          region.write(
            edge, at: TerminalPosition(column: column, row: row), style: roles[.border])
        }
      }
    }
  }
}

/// Gives the fill of the block to the cells of the body that have none: a view there may
/// draw its cells without the fill passed down to it.
struct MessageFill: Equatable, _BlankLeafView {
  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    region.underfill(environment.styleRoles[.surface])
  }
}

/// Fades what is drawn under it: the words of a message that has not arrived.
struct MessageShade: Equatable, _BlankLeafView {
  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    var style = environment.styleRoles[.secondary]
    style.attributes.insert(.dim)
    region.restyle(style)
  }
}

/// Rows of the words around a message's body.
struct MessageLines: Equatable, _BlankLeafView {
  var figures: MessageFigures
  /// Whether these are the rows under the body, else those above it.
  var isFooter: Bool
  var areActionsInSight = false
  /// The action the pointer rests on, by its place.
  var hoveredAction: Int?
  /// What the cursor of the focused message is on.
  var cursor: MessageItem.Part?

  private func rows(in columns: Int) -> [[MessageItem]] {
    isFooter ? figures.footer(in: columns) : figures.header(in: columns)
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let columns = proposal.width ?? figures.naturalColumns(headerInset: figures.inset)
    return TerminalSize(columns: columns, rows: rows(in: columns).count)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let isEnabled = environment.isEnabled
    for (row, items) in rows(in: region.bounds.size.columns).enumerated() {
      for item in items {
        let position = TerminalPosition(column: item.column, row: row)
        var style: Style
        switch item.part {
        case .action(let place):
          guard areActionsInSight else {
            continue
          }
          let action = figures.actions[place]
          style =
            roles[
              !isEnabled || action.isDisabled
                ? .disabled : action.removes ? .error : .primary]
          if cursor == item.part {
            style = roles.solid(.focus)
            // A blank of the gaps at each side makes a chip of the words.
            region.write(
              " " + item.text + " ",
              at: TerminalPosition(column: item.column + item.leading - 1, row: row),
              style: style)
            continue
          }
          if isEnabled, !action.isDisabled, place == hoveredAction {
            style.underlineStyle = .single
          }
        case .author:
          style = roles[.primary]
          style.attributes.insert(.bold)
        case .clock:
          style = roles[.pending]
        case .reaction(let place):
          let isOn = figures.reactions[place].isOn
          // Without caps or fill a count is not taken for a button.
          guard figures.arePressable else {
            style = roles[!isEnabled ? .disabled : isOn ? .accent : .secondary]
            if isOn {
              style.attributes.insert(.bold)
            }
            break
          }
          drawChip(
            item, isOn: isOn, isUnderCursor: cursor == item.part, at: position,
            in: &region,
            environment: environment)
          continue
        case .status, .time:
          style = roles[.secondary]
        }
        let start = TerminalPosition(column: item.column + item.leading, row: row)
        // The line under a hovered action runs on across the blank between its words.
        if style.underlineStyle == .none {
          region.writeWords(item.text, at: start, style: style)
        } else {
          region.write(item.text, at: start, style: style)
        }
      }
    }
  }

  /// A reaction between its caps: on the raised fill, or tinted when it is yours. Where the
  /// fill paints nothing it stands in brackets, and yours is reversed. Under the cursor it is
  /// the solid chip of the focus, as an action is, which hides what told that it is yours:
  /// a check in its first cell says so.
  private func drawChip(
    _ item: MessageItem, isOn: Bool, isUnderCursor: Bool, at position: TerminalPosition,
    in region: inout RenderRegion, environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let role: StyleRole =
      !environment.isEnabled ? .disabled : isOn ? .accent : .primary
    var fill: Style
    if isOn {
      fill = RoleFill.faint(environment.isEnabled ? .accent : .disabled)
        .style(in: roles).merging(roles[role])
      if fill.background == .default {
        fill.attributes.insert(.reverse)
      }
    } else {
      fill = roles[.surface].merging(roles[role])
    }
    let caps = CapShape.squared.caps(in: environment.charset)
    var leading = caps.leading
    var trailing = caps.trailing
    var capStyle = fill.chipCaps
    var labelStyle = fill
    if !caps.inFill || capStyle == nil {
      leading = "["
      trailing = "]"
      capStyle = roles[role]
      labelStyle = roles[role]
      if isOn {
        labelStyle.attributes.insert(.reverse)
      }
    }
    var leadingStyle = capStyle ?? Style()
    if isUnderCursor {
      let focus = roles.solid(.focus)
      labelStyle = focus
      // Where no fill has ends, the blank cells beside the words are filled as they are.
      leading = caps.inFill ? caps.leading : " "
      trailing = caps.inFill ? caps.trailing : " "
      let ends = caps.inFill ? focus.chipCaps ?? focus : focus
      capStyle = ends
      leadingStyle = ends
      if isOn {
        leading = environment.charset == .ascii ? "*" : "✔"
        leadingStyle = focus
      }
    }
    var column = position.column
    region.write(leading, at: position, style: leadingStyle)
    column += 1
    region.write(
      item.text, at: TerminalPosition(column: column, row: position.row),
      style: labelStyle)
    column += cellWidth(of: item.text)
    region.write(
      trailing, at: TerminalPosition(column: column, row: position.row),
      style: capStyle ?? Style())
  }
}
