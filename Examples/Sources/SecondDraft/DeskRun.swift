@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

// MARK: - The run

extension SecondDraftApp {
  /// How far the newest run is, which decides what the narrow page starts with.
  private enum RunPart {
    case ended
    case running
    case stopped
  }

  /// The columns of the parts at the left of the run, before the line between them.
  private static let leftColumns = 52

  /// The blank between those parts and the line.
  private static let besideLine = EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 1)

  /// The rows of the parts over the rule: a title and the seven lines a run prints.
  private static let upperRows = 8

  private var given: some View {
    Col(alignment: .stretch, spacing: Spacing.none) {
      title("What it was given", "harbour \(Content.givenHarbour + 1) of 5")
      focused(
        JSON(text: Content.given, open: 1).prefersDefaultFocus(false), .given
      )
      .tabStopName("given")
    }
  }

  /// What the program printed, drew and was given, and why it stopped, with what comes next
  /// under them.
  @ViewBuilder
  func run(_ student: Student, at now: Duration) -> some View {
    if isWide {
      wideRun(student, at: now)
    } else {
      narrowRun(student, at: now)
    }
  }

  private func wideRun(_ student: Student, at now: Duration) -> some View {
    let left = Self.leftColumns
    let right = columns - left - 1
    // The rules over and under the lower parts, and the three rows of the strip.
    let partRows = max(pageRows - 4, 2)
    let hasLower =
      !desk.runReachedEnd(for: student, at: now) || hasChanges(student, at: now)
    let upper = min(Self.upperRows, max(partRows - 1, 1))
    let lower = max(partRows - upper - 1, 1)
    return Col(alignment: .stretch, spacing: Spacing.none) {
      Row(alignment: .start, spacing: Spacing.none) {
        Col(alignment: .stretch, spacing: Spacing.none) {
          printed(student, at: now, rows: hasLower ? upper : partRows)
          if hasLower {
            Rule()
            if desk.runReachedEnd(for: student, at: now) {
              changesPart(student, at: now, rows: lower).padding(Self.besideLine)
            } else {
              trace(student, at: now)
                .padding(Self.besideLine)
                .frame(height: lower)
            }
          }
        }
        .frame(width: left, height: partRows)
        Upright(rows: partRows, joints: [upper: hasLower ? .cross : .right])
        Col(alignment: .stretch, spacing: Spacing.none) {
          drew(student, at: now, columns: right - 1)
            .padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 0))
            .frame(height: upper)
          Rule()
          given
            .padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 0))
            .frame(height: lower)
        }
        .frame(width: right, height: partRows)
      }
      footRule(left: left)
      strip(student, at: now).frame(height: 3)
    }
  }

  /// The rule under the parts, with the joint of the line between them.
  private func footRule(left: Int) -> some View {
    Row(alignment: .start, spacing: Spacing.none) {
      Rule().frame(width: left)
      Words([TextSpan("┴", ascii: "+", tokens: [.muted])]).frame(width: 1)
      Rule().grow()
    }
  }

  private func narrowRun(_ student: Student, at now: Duration) -> some View {
    let strip = narrowStripRows(student, at: now)
    let part = runPart(student, at: now)
    return Col(alignment: .stretch, spacing: Spacing.none) {
      Scroll(offset: runOffset(student, at: now), spacing: Spacing.none) {
        switch part {
        case .running:
          printed(student, at: now, rows: nil)
          gap
          drew(student, at: now, columns: columns - 2)
        case .ended:
          drew(student, at: now, columns: columns - 2)
          gap
          if hasChanges(student, at: now) {
            title("What changed", "first try to second try")
            comparison
            gap
          }
          printed(student, at: now, rows: nil)
        case .stopped:
          trace(student, at: now)
          gap
          given
          gap
          drew(student, at: now, columns: columns - 2)
          gap
          printed(student, at: now, rows: nil)
        }
      }
      .noun("line")
      .frame(height: max(pageRows - (strip == 0 ? 0 : strip + 1), 1))
      .id(part)
      if strip > 0 {
        Rule()
        self.strip(student, at: now).frame(height: strip)
      }
    }
  }

  private func runPart(_ student: Student, at now: Duration) -> RunPart {
    if desk.printed(for: student, at: now).isRunning {
      return .running
    }
    return desk.runReachedEnd(for: student, at: now) ? .ended : .stopped
  }

  private func runOffset(
    _ student: Student, at now: Duration
  ) -> Binding<TerminalPosition> {
    Binding(
      get: {
        TerminalPosition(column: 0, row: self.desk.runOffset(for: student, at: now))
      },
      set: { self.desk.scrollRun(to: $0.row, at: now) })
  }

  private func hasChanges(_ student: Student, at now: Duration) -> Bool {
    desk.pages(for: student, at: now).contains(.changes)
  }

  // MARK: - The parts

  private func title(_ name: String, _ detail: String) -> some View {
    Words([TextSpan(name, tokens: [.title]), .detail("  \(detail)")])
      .lineLimit(1)
  }

  private func printed(_ student: Student, at now: Duration, rows: Int?) -> some View {
    let printed = desk.printed(for: student, at: now)
    let time = LabClock.string(printed.time)
    return Col(alignment: .stretch, spacing: Spacing.none) {
      Row(alignment: .center, spacing: .sm) {
        title("What it printed", "run \(printed.run) · \(time)")
        if printed.isRunning {
          Spinner()
        }
      }
      if let rows {
        Ansi(printed.lines.joined(separator: "\n")).follow()
          .frame(height: max(rows - 1, 1))
      } else {
        Ansi(printed.lines.joined(separator: "\n"))
      }
    }
  }

  private func drew(_ student: Student, at now: Duration, columns: Int) -> some View {
    let picture = desk.picture(for: student, at: now)
    let words = 16
    let hasStopped = runPart(student, at: now) == .stopped
    let isBeside = columns >= Picture.width + 2 + words
    return Col(alignment: .stretch, spacing: Spacing.none) {
      title("What it drew", "picture 4 of 5")
      Row(alignment: .center, spacing: .sm) {
        Image(blob: picture.name, alt: picture.name)
          .frame(width: Picture.width, height: Picture.height / 2)
          .pictures(Picture.drawn)
        if hasStopped, isBeside {
          Words([TextSpan(Content.whyItEndsThere, tokens: [.muted])]).frame(width: words)
        }
      }
      if hasStopped, !isBeside, !isWide {
        Words([TextSpan(Content.whyItEndsThere, tokens: [.muted])])
      }
    }
  }

  private func trace(_ student: Student, at now: Duration) -> some View {
    let trace = Content.trace
    return focused(
      Stacktrace(
        error: StackError(type: trace.type, message: trace.message),
        frames: trace.frames.map { frame in
          let stack = StackFrame(fn: frame.function, file: frame.file, line: frame.line)
          return frame.source.isEmpty
            ? stack
            : stack.code(
              StackCode(
                start: frame.firstSourceLine, lines: frame.source, line: frame.line))
        },
        selected: desk.frame(for: student),
        language: "python"
      )
      .onSelect { self.desk.chooseFrame($0, at: now) }
      .onActivate { self.showFrame($0, at: now) },
      .trace
    )
    .tabStopName("trace")
  }

  private func changesPart(_ student: Student, at now: Duration, rows: Int) -> some View {
    Col(alignment: .stretch, spacing: Spacing.none) {
      title("What changed", "first try to second try")
      Scroll(
        offset: Binding(
          get: {
            TerminalPosition(column: 0, row: self.desk.changesOffset(for: student))
          },
          set: { self.desk.scrollChanges(to: $0.row, at: now) }),
        spacing: Spacing.none
      ) {
        comparison
      }
      .noun("line")
      .onScrollGeometryChange(for: Extent.self) {
        Extent($0)
      } action: { _, extent in
        self.changesExtent = extent
      }
      .frame(height: max(rows - 1, 1))
    }
  }
}

extension Content {
  /// The harbour at which the first run stopped, as the file has it.
  static var given: String {
    let lines = harbours.split(separator: "\n").filter { $0.hasPrefix("      ") }
    let fields = lines.count / 5
    return "{\n"
      + lines[(givenHarbour * fields)...].prefix(fields).joined(separator: "\n") + "\n}"
  }
}
