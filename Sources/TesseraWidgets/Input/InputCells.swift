import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Places an input's well, the mode chip under it when it has one, and its buttons.
struct InputLayout: Equatable, Layout {
  var model: InputModel

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    InputPlan(model, width: proposal.width).size
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let plan = InputPlan(model, width: bounds.size.columns)
    subviews[0].place(
      at: bounds.origin,
      proposal: ProposedSize(width: plan.wellColumns, height: plan.wellRows))
    for (subview, place) in zip(subviews.dropFirst(), plan.modePlace + plan.buttons) {
      subview.place(
        at: TerminalPosition(
          column: bounds.origin.column + place.column, row: bounds.origin.row + place.row),
        proposal: ProposedSize(width: nil, height: 1))
    }
  }
}

/// The label of the mode an input is in.
struct InputMode: Equatable, LeafView {
  typealias Body = Never

  let label: String
  let status: TextEntryStatus

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: cellWidth(of: label), rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let style =
      status.isDisabled
      ? TextEntryLook(status, in: environment).secondary
      : environment.styleRoles[label == Input.insertMode ? .secondary : .accent]
    region.write(
      label, at: TerminalPosition(column: 0, row: 0),
      style: environment.defaultStyle.merging(style))
  }
}

/// The well or the ring of an input, with the text and what stands beside it.
struct InputCells: Equatable, LeafView {
  typealias Body = Never

  /// What the input draws, without what stands outside the well.
  private let model: InputModel

  init(_ model: InputModel) {
    var model = model
    model.mode = nil
    model.buttonWidths = []
    self.model = model
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    InputPlan(model, width: proposal.width).size
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let plan = InputPlan(model, width: region.bounds.size.columns)
    let look = TextEntryLook(model.status, in: environment)
    let base = environment.defaultStyle
    func write(_ text: String, _ column: Int, _ row: Int, _ style: Style) {
      region.write(
        text, at: TerminalPosition(column: column, row: row), style: base.merging(style))
    }
    let row = plan.textRow
    if let ring = look.ring, plan.hasEdges {
      writeRing(ring, plan: plan) { write($0, $1, $2, look.edge) }
    } else {
      write(String(repeating: " ", count: plan.wellColumns), 0, row, look.blank)
      if plan.hasEdges {
        let edge = look.fill.merging(look.edge)
        write(look.edges.leading, 0, row, edge)
        write(look.edges.trailing, plan.wellColumns - 1, row, edge)
      }
    }
    for run in plan.runs {
      write(
        run.text, run.column, row,
        look.fill.merging(style(of: run.ink, look, environment)))
    }
    writeText(look, plan: plan, environment: environment) { write($0, $1, row, $2) }
    let drawing = TextEntryDrawing(
      model.entry, state: model.state, size: plan.textSize, mask: model.mask)
    if let caret = drawing.caret, !plan.text.isEmpty {
      region.requestCursor(
        at: TerminalPosition(column: plan.text.lowerBound + caret.column, row: row))
    }
  }

  private func writeRing(
    _ ring: BorderGlyphs, plan: InputPlan, write: (String, Int, Int) -> Void
  ) {
    let inside = String(repeating: ring.horizontal, count: plan.wellColumns - 2)
    write("\(ring.topLeading)\(inside)\(ring.topTrailing)", 0, 0)
    write(String(ring.vertical), 0, plan.textRow)
    write(String(ring.vertical), plan.wellColumns - 1, plan.textRow)
    write("\(ring.bottomLeading)\(inside)\(ring.bottomTrailing)", 0, plan.wellRows - 1)
  }

  private func writeText(
    _ look: TextEntryLook, plan: InputPlan, environment: EnvironmentValues,
    write: (String, Int, Style) -> Void
  ) {
    let roles = environment.styleRoles
    let drawing = TextEntryDrawing(
      model.entry, state: model.state, size: plan.textSize, mask: model.mask)
    let decorations =
      model.status.isDisabled
      ? []
      : model.decorations.map {
        TextEntryDrawing.Decoration(
          range: $0.from..<max($0.to, $0.from),
          style: TextSpan("", tokens: $0.style).resolvedStyle(in: roles))
      }
    let runs = drawing.runs(
      row: 0, styles: look.text,
      cutMark: environment.kindLooks.inputLongValue == .marked
        ? environment.charset.cutMark : "",
      placeholder: model.placeholder.map { resolved($0, roles) }, decorations: decorations
    )
    for run in runs {
      write(run.text, plan.text.lowerBound + run.column, run.style)
    }
  }

  private func style(
    of ink: InputPlan.Ink, _ look: TextEntryLook, _ environment: EnvironmentValues
  ) -> Style {
    switch ink {
    case .blank: look.blank
    case .divider: look.divider
    case .error: look.error
    case .secondary: look.secondary
    case .value: look.value
    case .span(let span):
      look.secondary.merging(resolved(span, environment.styleRoles).style)
    }
  }

  /// `span` with the style of its tokens as its own; a disabled input draws it dim alone.
  private func resolved(_ span: TextSpan, _ roles: StyleRoles) -> TextSpan {
    TextSpan(
      span.content,
      style: model.status.isDisabled ? Style() : span.resolvedStyle(in: roles))
  }
}
