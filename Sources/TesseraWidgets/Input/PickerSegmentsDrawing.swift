import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// What a picker's segments show.
struct SegmentsFace: Equatable {
  let label: String?
  let options: [PickerMenuOption]
  /// The place of the chosen option.
  let chosen: Int?
  /// The place of the option that has the focus, while the picker has it.
  let focused: Int?
  let disabled: Disabling?

  /// The cells of each segment.
  var widths: [Int] {
    options.map { SegmentSide.columns(for: $0.title) }
  }
}

/// Where a picker draws its label, its segments and its reason at a width: the one layout
/// the sizing, the drawing and the pointer share.
struct SegmentsPlan {
  let placement: ControlPlacement
  /// The columns of each segment.
  let segments: [Range<Int>]
  /// The cells of the label a press acts on.
  private let labelWidth: Int

  init(
    _ face: SegmentsFace, width: Int?, height: Int? = nil, environment: EnvironmentValues
  ) {
    let widths = face.widths
    let note = ControlNote(disabled: face.disabled)
    if let label = face.label {
      placement = ControlPlacement(
        controlWidth: widths.reduce(0, +), label: label, note: note, width: width,
        environment: environment)
      labelWidth = min(
        WrappedText.columns(of: label, environment: environment), placement.textWidth)
    } else {
      placement = ControlPlacement(
        controlWidth: widths.reduce(0, +), note: note, width: width, height: height,
        environment: environment)
      labelWidth = 0
    }
    var end = placement.controlColumn
    segments = widths.map { width in
      end += width
      return end - width..<end
    }
  }

  /// The cells of the segment at `place`.
  func rect(at place: Int) -> Rect {
    Rect(
      column: segments[place].lowerBound, row: placement.controlRow,
      columns: segments[place].count, rows: 1)
  }

  /// What a press at `position` acts on: nothing on the reason or beside the segments.
  func target(at position: TerminalPosition) -> PickerChoice.Target? {
    if position.row == placement.controlRow,
      let place = segments.firstIndex(where: { $0.contains(position.column) })
    {
      return .option(place)
    }
    let isOnLabel =
      (0..<placement.labelRows).contains(position.row)
      && (0..<labelWidth).contains(position.column)
    return isOnLabel ? .label : nil
  }
}

/// The cells of a picker's segments.
struct SegmentsLeaf: Equatable, LeafView {
  let face: SegmentsFace

  func sizeThatFits(
    _ proposal: ProposedSize, state _: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    SegmentsPlan(
      face, width: proposal.width, height: proposal.height, environment: environment
    ).placement.size
  }

  func render(
    in region: inout RenderRegion, state _: inout Void, environment: EnvironmentValues
  ) {
    let plan = SegmentsPlan(
      face, width: region.bounds.size.columns, environment: environment)
    let placement = plan.placement
    let roles = environment.styleRoles
    if let label = face.label, placement.labelRows > 0 {
      region.write(
        labelSpans(label, in: roles),
        in: Rect(
          column: 0, row: 0, columns: placement.textWidth, rows: placement.labelRows),
        environment: environment)
    }
    if let note = placement.note {
      region.write(
        note,
        in: Rect(
          column: 0, row: placement.noteRow, columns: placement.textWidth,
          rows: placement.noteRows),
        isTrailing: placement.isTrailing, environment: environment)
    }
    // Where no label draws, the current segment is what shows the focus.
    let carriesFocus = placement.labelRows == 0
    let isMonochrome = roles.inputs.tier == .monochrome
    for (index, columns) in plan.segments.enumerated() {
      let option = face.options[index]
      let isChosen = index == face.chosen
      let showsFocus = carriesFocus && index == face.focused
      SegmentSide(
        word: option.title, isChosen: isChosen, isFocused: face.focused != nil,
        isEnabled: face.disabled == nil && !option.isDisabled,
        // The colour of the fill says it, except where every fill is reverse video.
        isUnderlined: showsFocus && (!isChosen || isMonochrome),
        chosenRole: showsFocus ? .focus : .accent
      )
      .draw(
        width: columns.count,
        at: TerminalPosition(column: columns.lowerBound, row: placement.controlRow),
        in: &region, environment: environment)
    }
  }

  private func labelSpans(_ label: String, in roles: StyleRoles) -> [TextSpan] {
    guard face.focused != nil else {
      let style = roles[face.disabled == nil ? .primary : .disabled]
      return TextSpan.words(label[...], style: style)
    }
    var style = roles[.focus]
    style.underlineStyle = .single
    return [TextSpan(label, style: style)]
  }
}

/// A picker's segments, the first child, in a width that holds them all, and else its menu,
/// the second. The other one has no cells.
struct SegmentsOrMenu: Equatable, Layout {
  /// The cells of all the segments.
  let columns: Int

  /// Whether `width` cells do not hold every segment.
  func isMenu(in width: Int?) -> Bool {
    width.map { $0 < columns } ?? false
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    subviews[isMenu(in: proposal.width) ? 1 : 0].sizeThatFits(proposal)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let width = bounds.size.columns
    subviews[isMenu(in: width) ? 1 : 0].place(
      at: bounds.origin, proposal: ProposedSize(width: width, height: proposal.height))
  }
}
