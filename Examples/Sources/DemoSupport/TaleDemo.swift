import Tessera
import TesseraHarness

/// `tale`: Little Red Riding Hood in five forms, a number or a press away from each other. A
/// page of a storybook, the tale as a program, what the Grimms changed in it, a letter from
/// the wolf to correct and to answer, and what the program prints when it runs.
///
/// `n` in the program goes to the next marked line, and `r` runs it again. In the
/// letter Enter writes at a word, and on words that are selected or have a comment it writes
/// a comment.
///
/// The head shows the settings of the form in view: `w` is how wide prose may be, `m` marks
/// the names in the page or the lines of the program, `o` says what a long line does, `u`
/// numbers the lines, `d` lays the changes out in one column or two, `f` shows the letter as
/// it is written, `t` keeps the end of the run in view and `p` shows a few of its lines. `=`
/// puts everything back, and `q` quits.
final class TaleDemo: Demo {
  private enum Form: Hashable { case page, program, changes, letter, run }
  private enum Width: String, CaseIterable {
    case slim = "36"
    case book = "50"
    case wide = "72"

    var cells: Int { self == .slim ? 36 : self == .book ? 50 : 72 }
  }
  private enum Switch: String, CaseIterable { case on, off }
  private enum Lines: String, CaseIterable {
    case wrap, scroll, cut

    var longLines: LongLines { self == .wrap ? .wrap : self == .scroll ? .scroll : .cut }
  }
  private enum Columns: String, CaseIterable { case auto, one, two }
  private enum Format: String, CaseIterable { case rich, plain }
  private enum Shown: String, CaseIterable { case all, few }

  /// What a person can set and change, all of which `=` puts back.
  private struct Setup {
    var form = Form.page
    var focus: Form? = .page
    var width = Width.book
    var marks = Switch.on
    /// A program is easier to read with its lines whole, a comparison with all of them.
    var programLines = Lines.scroll
    var changedLines = Lines.wrap
    var numbers = Switch.on
    var columns = Columns.auto
    var format = Format.rich
    var tail = Switch.on
    var shown = Shown.all
    /// The first line of the program in view.
    var line = 1
    /// The marked line that `n` went to.
    var mark: Int?
    var pageOffset = TerminalPosition(column: 0, row: 0)
    var changesOffset = TerminalPosition(column: 0, row: 0)
    var letter = Tale.letter
    var comments = Tale.comments
    /// The comments that are written and not saved.
    var drafts: [DocumentCommentDraft] = []
    var commentsMade = Tale.comments.count
  }

  static let name = "tale"
  static let summary = "One folk tale in five forms of text"
  static let views = ["MarkdownView", "Code", "Diff", "DocumentView", "ANSIText"]
  static let sources = [
    "DemoSupport/Tale.swift", "DemoSupport/TaleDemo.swift", "DemoSupport/Wood.swift",
  ]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  static let fixtures: [DemoFixture<TaleDemo>] = []

  private var setup = Setup()
  private var size = TerminalSize(columns: 80, rows: 24)
  /// How often the program was run again, each run a view of its own.
  private var runs = 0
  private var quitRequested = false

  var isFinished: Bool { quitRequested }

  private var hasRoom: Bool { size.rows >= 18 }
  /// The rows the form in view has: all but the settings, the tabs, the keys and two blanks.
  private var room: Int { size.rows - (hasRoom ? 6 : 3) }
  /// The cells beside the page for a picture, once the page has its width.
  private var plate: Int { min(size.columns - setup.width.cells - 3, 64) }

  // MARK: Body

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ViewThatFits(in: .horizontal) {
        settings(.choices, spacing: 3)
        settings(.current, spacing: 2)
        settings(.short, spacing: 1)
      }
      if hasRoom { Text("") }
      TabBar(selection: form) {
        Text("1 Tale").tag(Form.page)
        Text("2 Code").tag(Form.program)
        Text("3 Diff").tag(Form.changes)
        Text("4 Note").tag(Form.letter)
        Text("5 Run").tag(Form.run)
      }
      .keys(.digits)
      .tabBarStyle(hasRoom ? .underlined : .filled)
      shown.frame(height: room, alignment: .topLeading)
      Spacer()
      KeyLegend()
    }
    .syntaxHighlighter(TaleHighlighter())
    .readableWidth(setup.width.cells)
    .keyBinding("=", label: "reset", priority: 510) {
      self.setup = Setup()
      self.runs += 1
    }
    .keyBinding("q", label: "quit", priority: 560) { self.quitRequested = true }
  }

  private var form: Binding<Form> {
    Binding(
      get: { self.setup.form },
      set: { (self.setup.form, self.setup.focus) = ($0, $0) })
  }

  @ViewBuilder private var shown: some View {
    switch setup.form {
    case .page: page
    case .program: program
    case .changes: changes
    case .letter: letter
    case .run: run
    }
  }

  // MARK: The five forms

  private var page: some View {
    HStack(alignment: .top, spacing: 2) {
      ScrollView(offset: bind(\.pageOffset)) {
        setup.marks == .on
          ? MarkdownView(Tale.page).marks(Tale.names) : MarkdownView(Tale.page)
      }
      .focused(bind(\.focus), equals: .page)
      .tabStopName("page")
      .frame(width: plate >= 20 ? setup.width.cells + 1 : nil)
      if plate >= 20 {
        ANSIText(Wood.picture(TerminalSize(columns: plate, rows: room)))
          .frame(width: plate, height: room)
      }
    }
  }

  private var program: some View {
    Code(Tale.program)
      .path("Sources/RidingHood.swift")
      .lineNumbers(setup.numbers == .on)
      .marks(setup.marks == .on ? Tale.marks(current: setup.mark) : [])
      .longLines(setup.programLines.longLines)
      .copyable()
      .scrollPosition(line: bind(\.line))
      .focused(bind(\.focus), equals: .program)
      .tabStopName("program")
      .keyBinding(
        "n", label: "next mark", priority: 505, isEnabled: setup.marks == .on
      ) { self.showNextMark() }
  }

  private var changes: some View {
    ScrollView(offset: bind(\.changesOffset)) {
      Diff(Tale.changes).longLines(setup.changedLines.longLines).copyable()
    }
    .focused(bind(\.focus), equals: .changes)
    .diffStyle(
      setup.columns == .auto ? .automatic : setup.columns == .one ? .unified : .split
    )
    .tabStopName("changes")
  }

  private var letter: some View {
    DocumentView(
      text: bind(\.letter), format: setup.format == .rich ? .markdown : .plainText
    )
    .comments(setup.comments)
    .commentDrafts(bind(\.drafts))
    .onComment { self.keep($1, on: $0) }
    .onDeleteComment { id in self.setup.comments.removeAll { $0.id == id } }
    .focused(bind(\.focus), equals: .letter)
    .tabStopName("letter")
  }

  /// The run, from its first line each time it comes into view or is asked for again.
  private var run: some View {
    let pieces = TaleRun.pieces(TerminalSize(columns: size.columns, rows: room))
    return TimelineView(.none) { [setup] opened in
      // Counted from the beat before, so that every beat prints a piece.
      let start = TaleRun.pace * Int(opened.appeared / TaleRun.pace)
      let end = start + TaleRun.pace * pieces.count
      TimelineView(.every(TaleRun.pace, until: end)) { context in
        let printed = min(Int((context.now - start) / TaleRun.pace) + 1, pieces.count)
        let output = ANSIText(pieces.prefix(printed).joined())
          .followsEnd(setup.tail == .on)
        setup.shown == .few ? output.preview(lines: 6) : output
      }
    }
    .id(runs)
    .focused(bind(\.focus), equals: .run)
    .tabStopName("run")
    .keyBinding("r", label: "run again", priority: 505) { self.runs += 1 }
  }

  // MARK: Changes

  init() {}

  /// The head shows the keys of the settings, so they are read here: a key binding would
  /// list them in the legend again. While the letter is written in, it takes them as text.
  func apply(_ event: InputEvent) {
    switch event {
    case .resize(let size): self.size = size
    case .key(let key) where key.kind != .release && key.modifiers.isEmpty:
      guard case .character(let letter) = key.code else {
        return
      }
      change(letter)
    default: break
    }
  }

  /// Takes the next choice of the setting `key`, where the form in view has it.
  private func change(_ key: Character) {
    switch (key, setup.form) {
    case ("w", .page), ("w", .letter):
      if size.columns >= 60 { setup.width = setup.width.next }
    case ("m", .page), ("m", .program): setup.marks = setup.marks.next
    case ("o", .program): setup.programLines = setup.programLines.next
    case ("o", .changes): setup.changedLines = setup.changedLines.next
    case ("u", .program): setup.numbers = setup.numbers.next
    case ("d", .changes): setup.columns = setup.columns.next
    case ("f", .letter): setup.format = setup.format.next
    case ("t", .run): setup.tail = setup.tail.next
    case ("p", .run): setup.shown = setup.shown.next
    default: break
    }
  }

  /// Goes to the next marked line, and after the last to the first, with the lines before it
  /// in view.
  private func showNextMark() {
    let next = Tale.markedLines.first { $0 > setup.mark ?? 0 } ?? Tale.markedLines[0]
    (setup.mark, setup.line) = (next, max(next - 4, 1))
  }

  private func keep(_ note: String, on target: DocumentCommentTarget) {
    switch target {
    case .comment(let id):
      guard let index = setup.comments.firstIndex(where: { $0.id == id }) else {
        return
      }
      setup.comments[index].note = note
    case .quote(let quote, let place):
      setup.commentsMade += 1
      setup.comments.append(
        DocumentComment(
          id: String(setup.commentsMade), quote: quote, at: place, note: note))
    }
  }

  private func bind<Value>(_ path: WritableKeyPath<Setup, Value>) -> Binding<Value> {
    Binding(get: { self.setup[keyPath: path] }, set: { self.setup[keyPath: path] = $0 })
  }

  private func settings(_ form: DemoSettingForm, spacing: Int) -> some View {
    HStack(spacing: spacing) {
      let isProse = setup.form == .page || setup.form == .letter
      if isProse, size.columns >= 60 {
        DemoSetting("Width", key: "w", choice: setup.width, form: form)
      }
      if setup.form == .page {
        DemoSetting("Names", key: "m", choice: setup.marks, form: form)
      }
      if setup.form == .program {
        DemoSetting("Marks", key: "m", choice: setup.marks, form: form)
        DemoSetting("Overflow", key: "o", choice: setup.programLines, form: form)
        DemoSetting("Numbers", key: "u", choice: setup.numbers, form: form)
      }
      if setup.form == .changes {
        DemoSetting("Columns", key: "d", choice: setup.columns, form: form)
        DemoSetting("Overflow", key: "o", choice: setup.changedLines, form: form)
      }
      if setup.form == .letter {
        DemoSetting("Format", key: "f", choice: setup.format, form: form)
      }
      if setup.form == .run {
        DemoSetting("Follow the end", key: "t", choice: setup.tail, form: form)
        DemoSetting("Lines", key: "p", choice: setup.shown, form: form)
      }
    }
  }
}
