@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

// MARK: - The pages with one view

extension SecondDraftApp {
  var comparison: some View { Diff(Content.changes).path("draw.py") }

  /// The report, at the row where it was left.
  func report(_ student: Student, rows: Int) -> some View {
    Scroll(offset: rowBinding(student, .report), spacing: Spacing.none) {
      Md(student.report)
    }
    .noun("line")
    .onScrollGeometryChange(for: Extent.self) {
      Extent($0)
    } action: { _, extent in
      self.reportExtent = extent
    }
    .frame(height: max(rows, 1))
    .id(student)
  }

  /// The newest `draw.py`; coming from a frame of the trace, the one that stopped with the
  /// frame's line marked.
  func program(_ student: Student, _ place: Place, at now: Duration) -> some View {
    let top = rowBinding(student, .program)
    return focused(
      Code(desk.program(for: student, at: now))
        .path("draw.py")
        .language("python")
        .numbers()
        .copyable()
        .marks(place.line.map { [CodeMark(line: $0, tone: .error)] } ?? [])
        .top(
          Binding(
            get: { max(top.wrappedValue.row, 1) },
            set: { top.wrappedValue = TerminalPosition(column: 0, row: $0) })
        )
        .frame(height: pageRows),
      .page)
  }

  /// The whole of `harbours.json` for each person whose Data page was opened, each harbour
  /// one row at first. The pages that do not show are hidden, so that each keeps its open
  /// rows and its cursor.
  func dataPages(_ place: Place) -> some View {
    ForEach(dataPages, id: \.self) { student in
      self.focused(
        JSON(text: Content.harbours, open: 1)
          .frame(height: self.pageRows)
          .hidden(place.page != .data || place.student != student),
        .data(student))
    }
  }

  /// What the second try changed.
  func changes(_ student: Student) -> some View {
    Scroll(offset: rowBinding(student, .changes), spacing: Spacing.none) {
      comparison
    }
    .noun("line")
    .frame(height: pageRows)
  }
}

extension SecondDraftApp.Extent {
  init(_ geometry: ScrollGeometry) {
    self.init(
      maximumOffset: geometry.maximumOffset.row, offset: geometry.contentOffset.row,
      rows: geometry.containerSize.rows)
  }
}
