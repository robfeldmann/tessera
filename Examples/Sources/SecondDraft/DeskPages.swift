@_spi(Kinds) import Tessera
import TesseraWidgets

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
      HStack(alignment: .top, spacing: Spacing.none) {
        self.report(student, at: now)
          .padding(
            self.isWide
              ? Self.besidePile : EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
      }
      .grow()
      .hidden(student != shown)
    }
  }

  /// The report, at the row where it was left, with the teacher's notes beside it. They can
  /// be written until the work is sent.
  private func report(_ student: Student, at now: Duration) -> some View {
    let canEdit = desk.canEdit(student)
    return ScrollView(offset: rowBinding(student, .report), spacing: Spacing.none) {
      focused(
        DocumentView(student.report)
          .comments(desk.notes(for: student).map(DocumentComment.init))
          .commentDrafts(
            Binding(
              get: { self.commentDrafts[student] ?? [] },
              set: { self.commentDrafts[student] = $0 })
          )
          .onComment(canEdit ? { self.keepNote($1, on: $0, at: now) } : nil)
          .onDeleteComment(
            canEdit
              ? { id in
                if let id = Int(id) {
                  self.desk.deleteNote(id, at: now)
                }
              } : nil),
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
  }

  /// Saves `text` as the note on `target`: a new one, or the one already there rewritten.
  private func keepNote(
    _ text: String, on target: DocumentCommentTarget, at now: Duration
  ) {
    switch target {
    case .comment(let id):
      if let id = Int(id) {
        desk.changeNote(id, text: text, at: now)
      }
    case .quote(let quote, let offset):
      desk.saveNote(quote: quote, text: text, offset: offset, at: now)
    }
  }

  /// The newest `draw.py`; coming from a frame of the trace, the one that stopped with the
  /// frame's line marked.
  func program(_ student: Student, _ place: Place, at now: Duration) -> some View {
    let top = rowBinding(student, .program)
    return focused(
      Code(desk.program(for: student, at: now))
        .path("draw.py")
        .language("python")
        .lineNumbers()
        .copyable()
        .marks(place.line.map { [CodeMark(line: $0, tone: .error)] } ?? [])
        .scrollPosition(
          line: Binding(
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
        JSON(text: Content.harbours).expanded(depth: 1)
          .frame(height: self.pageRows)
          .hidden(place.page != .data || place.student != student),
        .data(student))
    }
  }

  /// What the second try changed.
  func changes(_ student: Student) -> some View {
    ScrollView(offset: rowBinding(student, .changes), spacing: Spacing.none) {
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

extension DocumentComment {
  init(_ note: Note) {
    self.init(id: String(note.id), quote: note.quote, at: note.offset, note: note.text)
  }
}
