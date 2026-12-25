@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

// MARK: - The pages with one view

extension SecondDraftApp {
  var comparison: some View { Diff(Content.changes).path("draw.py") }

  /// The report of each person whose report was open. Those that do not show are hidden, so
  /// that each keeps the place of the reader and the note that is being written.
  func reports(_ place: Place, at now: Duration) -> some View {
    let shown = showsReport(place) ? place.student : nil
    return ForEach(
      Student.allCases.filter { $0 == shown || openedReports.contains($0) }, id: \.self
    ) { student in
      self.report(student, at: now)
        .hidden(student != shown)
        .padding(
          self.isWide
            ? Self.besidePile : EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
    }
  }

  /// The report, at the row where it was left, with the teacher's notes beside it. They can
  /// be written until the work is sent.
  private func report(_ student: Student, at now: Duration) -> some View {
    Scroll(offset: rowBinding(student, .report), spacing: Spacing.none) {
      focused(
        Doc(student.report)
          .comment(desk.canEdit(student))
          .comments(desk.notes(for: student).map(DocMarginComment.init))
          .onComment { target, text in
            switch target {
            case .comment(let id):
              if let id = Int(id) {
                self.desk.changeNote(id, text: text, at: now)
              }
            case .quote(let quote, let offset):
              self.desk.saveNote(quote: quote, text: text, offset: offset, at: now)
            }
          }
          .onUncomment { id in
            if let id = Int(id) {
              self.desk.deleteNote(id, at: now)
            }
          },
        .report(student)
      )
      .tabStopName("report")
    }
    .noun("line")
    .onScrollGeometryChange(for: Extent.self) {
      Extent($0)
    } action: { _, extent in
      self.reportExtents[student] = extent
    }
    .frame(height: max(reportRows(student, at: now), 1))
  }

  /// The rows between what stands over a report and what stands under it.
  private func reportRows(_ student: Student, at now: Duration) -> Int {
    if desk.isReturned(student, at: now) {
      return bodyRows - (isWide ? 3 : 2)
    }
    return isWide ? bodyRows - 7 : pageRows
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

extension DocMarginComment {
  init(_ note: Note) {
    self.init(id: String(note.id), quote: note.quote, at: note.offset, note: note.text)
  }
}
