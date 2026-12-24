@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

// MARK: - The page

extension LiveLogApp {
  var page: some View {
    VStack(alignment: .leading, spacing: 0) {
      switch connection {
      case .live:
        if isCompact {
          screens
        } else {
          split
        }
      }
      KeyLegend()
    }
    .frame(minWidth: .fraction(1), minHeight: .fraction(1))
    .keyBinding("J", label: "page", priority: 1, isEnabled: isLogShown) { self.page(1) }
    .keyBinding("K", label: "page", priority: 1, isEnabled: isLogShown) { self.page(-1) }
    .keyBinding("f", label: "follow", priority: 1, isEnabled: isLogShown && !isFollowing)
    {
      self.follow(true)
    }
    .keyBinding("q", label: "quit", priority: 1) { self.quit() }
  }

  /// The head and the strip over the list and the log, side by side.
  private var split: some View {
    VStack(alignment: .leading, spacing: 0) {
      head
      strip
        .padding(EdgeInsets(top: 0, leading: 0, bottom: 1, trailing: 0))
      paneSplit
    }
  }

  /// The list and the log in one ring, with the divider between them, under the three rows
  /// of the head and the strip and over the key legend.
  private var paneSplit: some View {
    Split(sizes: Binding(get: { self.paneSizes }, set: { self.paneSizes = $0 })) {
      services(opensOnEnter: false).grow(1)
      log
    }
    .minimums([.characters(26), .characters(40)])
    .height(.lines(max(rows - 4, 3)))
    .inset()
  }

  /// The narrow page: the list, and over it the log of the service that was opened.
  private var screens: some View {
    NavigationStack(
      path: Binding(
        get: { self.isLogOpen ? [self.service] : [] },
        set: { self.isLogOpen = !$0.isEmpty })
    ) {
      VStack(alignment: .leading, spacing: 0) {
        self.head
        self.strip
        self.ring(under: 2, self.services(opensOnEnter: true))
      }
    } destination: { service in
      VStack(alignment: .leading, spacing: 0) {
        self.logHead(service)
        self.strip
        self.ring(under: 2, self.log)
      }
    }
  }

  /// A ring around `content` that takes the rest of the screen, under `head` rows of the
  /// page and over the key legend.
  ///
  /// A card is as tall as its content, so one that is to take the rest of the screen is
  /// told how tall its content is.
  private func ring(under head: Int, _ content: some View) -> some View {
    Card("") {
      content.frame(height: max(rows - head - 3, 1))
    }
    .inset()
  }
}

// MARK: - The head and the strip

extension LiveLogApp {
  private var head: some View {
    Row(alignment: .center, spacing: .sm) {
      TesseraWidgets.Text([
        TextSpan("Logs", tokens: [.title]), TextSpan("  production", tokens: [.muted]),
      ])
      .lineLimit(1)
      // The elapsed time keeps a cell more than it now needs, at its left.
      Row(alignment: .center, spacing: .xs) {
        Spinner("Live")
        TimelineView(.none) { context in
          Elapsed(age: Int(context.now / .milliseconds(1)))
        }
      }
    }
    .justify(.between)
  }

  private var strip: some View {
    let gap = isCompact ? "  " : "   "
    return TimelineView(.every(.seconds(1))) { context in
      let stream = LogStream(openedFor: context.now)
      Row(alignment: .center, spacing: .none) {
        TesseraWidgets.Text([
          TextSpan("Lines ", tokens: [.muted]),
          TextSpan(Self.padded(stream.lineCount, to: 5)),
          TextSpan("\(gap)Errors ", tokens: [.muted]),
          TextSpan(Self.padded(stream.errorCount, to: 3), tokens: [.error]),
          TextSpan("\(gap)Rate ", tokens: [.muted]),
        ])
        .lineLimit(1)
        Rate(Double(stream.rate), unit: "/min")
      }
    }
  }

  private static func padded(_ number: Int, to width: Int) -> String {
    let digits = String(number)
    return String(repeating: " ", count: max(0, width - digits.count)) + digits
  }

  private func logHead(_ service: LogStream.Service) -> some View {
    Row(alignment: .center, spacing: .sm) {
      Row(alignment: .center, spacing: .none) {
        Button("‹ Services") { self.isLogOpen = false }
          .variant(.quiet)
        TesseraWidgets.Text([TextSpan("  \(service.name)", tokens: [.title])])
          .lineLimit(1)
      }
      Spinner("Live")
    }
    .justify(.between)
  }
}

// MARK: - The panes

extension LiveLogApp {
  /// The lines of a log that are kept to scroll back through.
  private static var scrollback: Int { 1_000 }

  private var log: some View {
    let service = self.service
    let isCompact = self.isCompact
    return TimelineView(.every(.seconds(1))) { context in
      let lines = LogStream(openedFor: context.now).lines(of: service)
      let showsTrace = !isCompact && self.logGeometry.columns >= 72
      Scroll(
        offset: Binding(
          get: { TerminalPosition(column: 0, row: self.logOffset) },
          set: { self.logOffset = $0.row })
      ) {
        ForEach(lines.suffix(Self.scrollback)) { line in
          LogRow(line: line, isCompact: isCompact, showsTrace: showsTrace)
        }
      }
      .stick(.end)
      .noun("line")
      .pinned(Binding(get: { self.isFollowing }, set: { self.follow($0) }))
      .onScrollGeometryChange(for: LogGeometry.self) {
        LogGeometry(
          columns: $0.containerSize.columns, maximumOffset: $0.maximumOffset.row,
          offset: $0.contentOffset.row, rows: $0.containerSize.rows)
      } action: { _, geometry in
        self.logGeometry = geometry
      }
      .id(service.name)
    }
  }

  private static func mark(_ status: LogStream.Status) -> TextSpan {
    switch status {
    case .failed: TextSpan("✘", tokens: [.error])
    case .idle: TextSpan("○", tokens: [.muted])
    case .running: TextSpan("●", tokens: [.success])
    }
  }

  private static func value(
    of service: LogStream.Service, in stream: LogStream
  ) -> String {
    switch service.status {
    case .failed: "failed"
    case .idle: "idle"
    case .running: "\(stream.rate(of: service)) /min"
    }
  }

  private func services(opensOnEnter: Bool) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      TimelineView(.every(.seconds(10))) { context in
        self.serviceList(
          LogStream(openedFor: context.now), opensOnEnter: opensOnEnter)
      }
      Spacer(minLength: 0)
      TimelineView(.every(.seconds(10))) { context in
        VStack(alignment: .leading, spacing: 0) {
          TesseraWidgets.Text([TextSpan("Lines every 10 seconds", tokens: [.muted])])
            .lineLimit(1)
          Chart(area: LogStream(openedFor: context.now).counts.map(Double.init))
            .size(.sm)
            .last(true)
        }
        .padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
      }
    }
  }

  private func serviceList(_ stream: LogStream, opensOnEnter: Bool) -> some View {
    var list = List(selection: service.name) {
      ForEach(LogStream.Service.allCases, id: \.name) { service in
        Item([Self.mark(service.status), TextSpan(" \(service.name)")])
          .value(Self.value(of: service, in: stream))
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

private struct LogRow: View {
  let line: LogStream.Line
  let isCompact: Bool
  let showsTrace: Bool

  var body: some View {
    Row(alignment: .center, spacing: .sm) {
      TesseraWidgets.Text(spans)
        .lineLimit(1)
      if showsTrace {
        TesseraWidgets.Text([TextSpan("trace \(line.trace)", tokens: [.muted])])
          .lineLimit(1)
          .shrink(0)
      }
    }
    .justify(.between)
    .padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
  }

  /// The time, the level and the message. The narrow page drops the hour and writes the
  /// level as one character, which leaves more of the row to the message.
  private var spans: [TextSpan] {
    let time = isCompact ? String(line.clock.dropFirst(3)) : line.clock
    let (level, tokens): (String, [SpanToken]) =
      switch line.level {
      case .error: (isCompact ? "x" : "error", [.error])
      case .info: (isCompact ? "·" : "info ", [.muted])
      case .warn: (isCompact ? "!" : "warn ", [.warning])
      }
    return [
      TextSpan(time, tokens: [.muted]),
      TextSpan(" "),
      TextSpan(level, tokens: tokens),
      TextSpan(" "),
      TextSpan(line.message, tokens: line.level == .error ? tokens : []),
    ]
  }
}
