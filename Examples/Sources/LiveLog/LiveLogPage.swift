import Tessera
import TesseraWidgets

// MARK: - The page

extension LiveLogApp {
  func page(_ session: Session) -> some View {
    let hasPages =
      isLogShown && session.connection.hasLog && logGeometry.maximumOffset > 0
    return VStack(alignment: .leading, spacing: 0) {
      if isCompact {
        screens(session)
      } else {
        split(session)
      }
      KeyLegend()
    }
    .frame(minWidth: .fraction(1), minHeight: .fraction(1))
    .keyBinding("J", label: "page", priority: 510, isEnabled: hasPages) { self.page(1) }
    .keyBinding("K", label: "page", priority: 510, isEnabled: hasPages) { self.page(-1) }
    .keyBinding("f", label: "follow", priority: 510, isEnabled: hasPages && !isFollowing)
    {
      self.follow(true)
    }
    // A Retry button on screen draws its own key, and the legend then leaves this out.
    .keyBinding("r", label: "retry", isEnabled: session.connection.isOffline) {
      self.retry()
    }
    .keyBinding("q", label: "quit", priority: 510) { self.quit() }
  }

  /// The head and the strip over the list and the log, side by side.
  private func split(_ session: Session) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      head(session)
      strip(session)
        .padding(EdgeInsets(top: 0, leading: 0, bottom: 1, trailing: 0))
      paneSplit(session)
    }
  }

  /// The list and the log in one ring, with the divider between them, under the three rows
  /// of the head and the strip and over the key legend. While the stream is opening there
  /// is nothing to choose and the divider cannot move.
  private func paneSplit(_ session: Session) -> some View {
    SplitView(sizes: Binding(get: { self.paneSizes }, set: { self.paneSizes = $0 })) {
      services(session, opensOnEnter: false, rows: ringRows(under: 3)).grow(1)
      // A message that fills nothing stands in the middle of the pane.
      log(session, rows: ringRows(under: 3)).frame(height: ringRows(under: 3))
    }
    .minimums([.characters(26), .characters(40)])
    .height(.lines(max(rows - 4, 3)))
    .inset()
    .disabled(session.connection == .connecting)
  }

  /// The narrow page: the list, and over it the log of the service that was opened.
  private func screens(_ session: Session) -> some View {
    NavigationStack(
      path: Binding(
        get: { self.isLogOpen ? [self.service] : [] },
        set: { self.isLogOpen = !$0.isEmpty })
    ) {
      VStack(alignment: .leading, spacing: 0) {
        self.head(session)
        self.strip(session)
        self.ring(
          under: 2,
          self.services(session, opensOnEnter: true, rows: self.ringRows(under: 2)))
      }
    } destination: { service in
      VStack(alignment: .leading, spacing: 0) {
        self.logHead(service, session)
        self.strip(session)
        self.ring(under: 2, self.log(session, rows: self.ringRows(under: 2)))
      }
    }
  }

  /// The rows within a ring that takes the rest of the screen, under `head` rows of the
  /// page and over the key legend.
  private func ringRows(under head: Int) -> Int {
    max(rows - head - 3, 1)
  }

  /// A ring around `content` that takes the rest of the screen under `head` rows.
  ///
  /// A card is as tall as its content, so one that is to take the rest of the screen is
  /// told how tall its content is.
  private func ring(under head: Int, _ content: some View) -> some View {
    Card("") {
      content.frame(height: ringRows(under: head))
    }
    .inset()
  }
}

// MARK: - The head and the strip

extension LiveLogApp {
  /// What stands for a number that is not known.
  private static var unknown: TextSpan { TextSpan("–", ascii: "-") }

  private var offline: some View {
    Text([
      TextSpan("✘", ascii: "x", tokens: [.error]), TextSpan(" Offline"),
    ])
    .lineLimit(1)
  }

  /// `number` at the end of `width` cells, or a dash there when there is none.
  private static func padded(
    _ number: Int?, to width: Int, tokens: [SpanToken] = []
  ) -> [TextSpan] {
    let digits = number.map(String.init)
    let blanks = String(repeating: " ", count: max(0, width - (digits?.count ?? 1)))
    return [
      TextSpan(blanks, tokens: tokens),
      digits.map { TextSpan($0, tokens: tokens) } ?? unknown,
    ]
  }

  /// A spinner before `word`, which reads in the text colour: a `ProgressView`'s own
  /// label is drawn secondary.
  private func spinning(_ word: String) -> some View {
    HStack(spacing: 1) {
      ProgressView()
      Text(word).lineLimit(1)
    }
  }

  /// A time that stood `age` when it was drawn and counts on.
  private func elapsed(_ session: Session) -> some View {
    TimelineView(.none) { context in
      // Offered less than the cells it keeps, a time takes only its own.
      Elapsed(context.now - session.start)
        .frame(maxWidth: 6)
    }
  }

  private func head(_ session: Session) -> some View {
    HStack(alignment: .center, spacing: .sm) {
      Text([
        TextSpan("Logs", tokens: [.title]), TextSpan("  production", tokens: [.muted]),
      ])
      .lineLimit(1)
      HStack(alignment: .center, spacing: .sm) {
        switch session.connection {
        case .connecting:
          spinning("Connecting")
          elapsed(session)
        case .live:
          spinning("Live")
          elapsed(session)
        case .failed, .lost:
          offline
          elapsed(session)
        }
      }
    }
    .justify(.between)
  }

  private func strip(_ session: Session) -> some View {
    let gap = isCompact ? "  " : "   "
    return TimelineView(session.beat(every: .seconds(1))) { context in
      let stream = session.stream(at: context.now)
      HStack(alignment: .center, spacing: .none) {
        Text(
          [TextSpan("Lines ", tokens: [.muted])]
            + Self.padded(stream?.lineCount, to: 5)
            + [TextSpan("\(gap)Errors ", tokens: [.muted])]
            + Self.padded(
              stream?.errorCount, to: 3, tokens: stream == nil ? [] : [.error])
            + [TextSpan("\(gap)Rate ", tokens: [.muted])]
        )
        .lineLimit(1)
        if let stream, session.connection == .live {
          Rate(Double(stream.rate), unit: "/min")
        } else {
          Text(
            Self.padded(nil, to: 4) + [TextSpan(" /min", tokens: [.muted])]
          )
          .lineLimit(1)
        }
      }
    }
  }

  private func logHead(_ service: LogStream.Service, _ session: Session) -> some View {
    HStack(alignment: .center, spacing: .sm) {
      HStack(alignment: .center, spacing: .none) {
        Button("Services", icon: .back) { self.isLogOpen = false }
          .buttonStyle(.plain)
        Text([TextSpan("  \(service.name)", tokens: [.title])])
          .lineLimit(1)
      }
      switch session.connection {
      case .connecting: spinning("Connecting")
      case .live: spinning("Live")
      case .failed, .lost: offline
      }
    }
    .justify(.between)
  }
}

// MARK: - The panes

extension LiveLogApp {
  /// The lines of a log that are kept to scroll back through.
  private static var scrollback: Int { 1_000 }

  private var openError: some View {
    Empty("Could not open the log", text: "connect ECONNREFUSED\nlogs.internal:443") {
      retryButton
    }
    .tone(.error)
  }

  private var retryButton: some View {
    Button("Retry", role: .primary) { self.retry() }
      .keyboardShortcut("r")
  }

  /// The last row of a log whose stream closed.
  private var closedRow: some View {
    HStack(alignment: .center, spacing: .none) {
      Text([
        TextSpan("✘", ascii: "x", tokens: [.error]),
        TextSpan(" The stream closed.  "),
      ])
      .lineLimit(1)
      retryButton
    }
    .padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
  }

  private static func line(_ span: TextSpan) -> some View {
    Text([span])
      .lineLimit(1)
  }

  private static func mark(_ status: LogStream.Status?) -> TextSpan {
    switch status {
    case .failed: TextSpan("✘", ascii: "x", tokens: [.error])
    case .idle: TextSpan("○", ascii: "o", tokens: [.muted])
    case .running: TextSpan("●", ascii: "*", tokens: [.success])
    // Nothing is known of a service while the stream is closed.
    case nil: TextSpan("?", ascii: "?", tokens: [.muted])
    }
  }

  /// Why `service`'s log holds no line.
  private static func silence(of service: LogStream.Service) -> String {
    switch service.status {
    case .failed: "\(service.name) has failed."
    case .idle: "cron runs at 13:00 and writes\nits first line then."
    case .running: "\(service.name) has not written one yet."
    }
  }

  private static func value(
    of service: LogStream.Service, in stream: LogStream
  ) -> TextSpan {
    switch service.status {
    case .failed: TextSpan("failed")
    case .idle: TextSpan("idle")
    case .running: TextSpan("\(stream.rate(of: service)) /min")
    }
  }

  @ViewBuilder
  private func log(_ session: Session, rows: Int) -> some View {
    switch session.connection {
    case .connecting:
      Skeleton(.text)
        .lines(rows)
        .padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
    case .failed:
      openError
    case .live, .lost:
      lines(session)
    }
  }

  private func lines(_ session: Session) -> some View {
    let service = self.service
    let isCompact = self.isCompact
    let isLost = session.connection == .lost
    return TimelineView(session.beat(every: .seconds(1))) { context in
      let lines = session.stream(at: context.now)?.lines(of: service)
      let showsTrace = !isCompact && self.logGeometry.columns >= 72
      if let lines, !lines.isEmpty || isLost {
        ScrollView(
          offset: Binding(
            get: { TerminalPosition(column: 0, row: self.logOffset) },
            set: { self.logOffset = $0.row })
        ) {
          ForEach(lines.suffix(Self.scrollback)) { line in
            LogRow(line: line, isCompact: isCompact, showsTrace: showsTrace)
          }
          if isLost {
            self.closedRow
          }
        }
        .noun("line")
        .followsEnd(Binding(get: { self.isFollowing }, set: { self.follow($0) }))
        .onScrollGeometryChange(for: LogGeometry.self) {
          LogGeometry(
            columns: $0.containerSize.columns, maximumOffset: $0.maximumOffset.row,
            offset: $0.contentOffset.row, rows: $0.containerSize.rows)
        } action: { _, geometry in
          self.logGeometry = geometry
          // A scroll view writes the offset back for its own keys and wheel alone, and one
          // asked for the row already asked for does not move: a page could do nothing.
          if geometry.offset < geometry.maximumOffset {
            self.logOffset = geometry.offset
          } else if self.isFollowing {
            self.logOffset = .max
          }
        }
        .id(service.name)
      } else {
        Empty("No lines yet", text: Self.silence(of: service))
      }
    }
  }

  private func services(_ session: Session, opensOnEnter: Bool, rows: Int) -> some View {
    // Two screens have no room for the message beside the list, so it stands under it.
    let listed = LogStream.Service.allCases.count
    // The message takes five rows, and the chart under its caption takes four.
    let showsMessage = opensOnEnter && session.connection == .failed && rows >= listed + 5
    let rowsForChart = listed + (showsMessage ? 5 : 0) + 4
    return VStack(alignment: .leading, spacing: 0) {
      if session.connection == .connecting {
        Skeleton(.rows)
          .rows(LogStream.Service.allCases.count)
          .padding(EdgeInsets(top: 0, leading: 2, bottom: 0, trailing: 1))
      } else {
        TimelineView(session.beat(every: .seconds(10))) { context in
          self.serviceList(
            session.connection == .live ? session.stream(at: context.now) : nil,
            opensOnEnter: opensOnEnter)
        }
      }
      if showsMessage {
        VStack(alignment: .leading, spacing: 0) {
          self.centred(Self.line(TextSpan("Could not open the log", tokens: [.strong])))
          self.centred(Self.line(TextSpan("connect ECONNREFUSED", tokens: [.muted])))
          self.centred(Self.line(TextSpan("logs.internal:443", tokens: [.muted])))
          self.centred(self.retryButton)
        }
        .padding(EdgeInsets(top: 1, leading: 0, bottom: 0, trailing: 0))
      }
      Spacer(minLength: 0)
      if rows >= rowsForChart {
        TimelineView(session.beat(every: .seconds(10))) { context in
          VStack(alignment: .leading, spacing: 0) {
            Text([TextSpan("Lines every 10 seconds", tokens: [.muted])])
              .lineLimit(1)
            self.chart(session, at: context.now)
          }
          .padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
        }
      }
    }
  }

  /// `content` in the middle of the ring.
  private func centred(_ content: some View) -> some View {
    content.frame(width: max(columns - 2, 0), alignment: .center)
  }

  /// The chart of the lines every service writes, in three rows.
  @ViewBuilder
  private func chart(_ session: Session, at now: Duration) -> some View {
    if let stream = session.stream(at: now) {
      Chart(area: stream.counts.map(Double.init))
        .controlSize(.sm)
        .lastValue(true)
    } else if session.connection == .connecting {
      Skeleton(.block)
        .frame(minHeight: .lines(3))
    } else {
      Text([TextSpan("No data", tokens: [.muted])])
        .frame(height: 3, alignment: .topLeading)
    }
  }

  private func serviceList(_ stream: LogStream?, opensOnEnter: Bool) -> some View {
    var list = List(selection: service.name) {
      ForEach(LogStream.Service.allCases, id: \.name) { service in
        Item([
          Self.mark(stream == nil ? nil : service.status), TextSpan(" \(service.name)"),
        ])
        .value(stream.map { Self.value(of: service, in: $0) } ?? Self.unknown)
        .id(service.name)
      }
    }
    .onSelect { name in
      self.choose(named: name)
    }
    if opensOnEnter {
      list = list.onActivate { name in
        self.choose(named: name)
        self.open(self.service)
      }
    }
    return list.tabStopName("list")
  }

  private func choose(named name: String) {
    guard let service = LogStream.Service.allCases.first(where: { $0.name == name })
    else {
      return
    }
    choose(service)
  }
}

// MARK: - A line of the log

private struct LogRow: View, Equatable {
  let line: LogStream.Line
  let isCompact: Bool
  let showsTrace: Bool

  var body: some View {
    HStack(alignment: .center, spacing: .sm) {
      Text(spans)
        .lineLimit(1)
      if showsTrace {
        Text([TextSpan("trace \(line.trace)", tokens: [.muted])])
          .lineLimit(1)
          .shrink(0)
      }
    }
    .justify(.between)
    .padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
  }

  /// The time, the level and the message. The narrow page drops the hour and writes the
  /// level as one character, which leaves more of the row to the message.
  private var tokens: [SpanToken] {
    switch line.level {
    case .error: [.error]
    case .info: [.muted]
    case .warn: [.warning]
    }
  }

  private var spans: [TextSpan] {
    let time = isCompact ? String(line.clock.dropFirst(3)) : line.clock
    let level =
      switch line.level {
      case .error: TextSpan(isCompact ? "x" : "error", tokens: tokens)
      case .info where isCompact: TextSpan("·", ascii: ".", tokens: tokens)
      case .info: TextSpan("info ", tokens: tokens)
      case .warn: TextSpan(isCompact ? "!" : "warn ", tokens: tokens)
      }
    return [
      TextSpan(time, tokens: [.muted]),
      TextSpan(" "),
      level,
      TextSpan(" "),
      TextSpan(line.message, tokens: line.level == .error ? tokens : []),
    ]
  }
}
