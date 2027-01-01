import Foundation
import Tessera
import TesseraHarness

/// `capsule`: a letter to yourself in some years, with an envelope to address and a seal.
///
/// Each field says what is wrong while it is typed into, and all of them have to be right
/// before the seal takes a code: the year the letter opens. The right one closes the letter,
/// and a digit less opens it again.
///
/// Letters and digits are text here, so the settings in the head have `Ctrl`: `F` places the
/// labels, `L` is the look of the fields, `O` that of the seal, `G` what it shows of its
/// digits, and `N` how the letter shows its lines. `Ctrl-P` adds a sentence to the letter,
/// `Ctrl-T` puts everything back, and `Ctrl-Q` quits.
final class CapsuleDemo: Demo {
  private enum Fields: String, CaseIterable { case stacked, grid, row }
  private enum Look: String, CaseIterable { case well, field }
  private enum Code: String, CaseIterable { case tiles, joined, underline }
  private enum Digits: String, CaseIterable { case shown, dots, stars }
  private enum Lines: String, CaseIterable { case wrap, numbered, cut }

  private enum Place { case name, years, password, enclosed, letter, seal }

  /// What a person can change, all of which `Ctrl-T` puts back.
  private struct Setup {
    var fields = Fields.stacked
    var look = Look.well
    var code = Code.tiles
    var digits = Digits.shown
    var lines = Lines.wrap
    var capsule: Capsule
    var focus: Place? = .name
  }

  static let name = "capsule"
  static let summary = "A letter to yourself, then sealed"
  static let views = ["Input", "Editor", "Calendar", "OneTimeCodeField"]
  static let sources = ["DemoSupport/Capsule.swift", "DemoSupport/CapsuleDemo.swift"]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  /// The same letter in a year that never changes, for pictures and checks.
  static let fixtures = [DemoFixture("capsule/2026") { CapsuleDemo(thisYear: 2_026) }]

  /// Why the seal takes no digits yet.
  private static let blocked = "First mend what is wrong"

  private let thisYear: Int
  private var setup: Setup
  private var size = TerminalSize(columns: 80, rows: 24)
  /// Other fields for each reset, so a caret and a shown password are put back too.
  private var resets = 0
  private var quitRequested = false

  var isFinished: Bool { quitRequested }

  private var capsule: Capsule { setup.capsule }

  /// Whether the letter stands beside the envelope.
  private var isWide: Bool { size.columns >= 80 }

  /// Whether there is room for hints, and for a seal three rows high.
  private var isHigh: Bool { size.rows >= (isWide ? 24 : 28) }

  /// Whether there is room for each way to place the labels.
  private var isOpen: Bool { isWide && isHigh }

  /// Whether there is room for rings, which take two rows more each.
  private var hasLooks: Bool { isHigh && (isWide || size.rows >= 36) }

  private var fields: Fields { isOpen ? setup.fields : .grid }
  private var look: Look { hasLooks ? setup.look : .well }

  /// The rows of the fields on the envelope: with a row between them, or as few as they need.
  private var addressRows: Int {
    guard isHigh else {
      let notes = [
        capsule.nameError, capsule.yearsError ?? capsule.yearsWarning,
        capsule.passwordError ?? capsule.passwordWarning,
      ]
      return 3 + notes.count { $0 != nil }
    }
    return 4 * ((fields == .stacked ? 3 : 2) + (look == .field ? 2 : 0)) + 3
  }

  /// The rows between the head and the legend.
  private var bodyRows: Int { size.rows - 3 }

  /// The width of the envelope and the fields above it, beside the letter. Labels beside the
  /// fields take more of it.
  private var side: Int { min(size.columns * (fields == .stacked ? 34 : 42) / 80, 50) }

  // MARK: Body

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if hasLooks && !isWide {
        looks(.current)
        contents(.current)
      } else {
        ViewThatFits(in: .horizontal) {
          settings(.choices)
          settings(.current)
          settings(.short)
        }
      }
      if isHigh { Text("") }
      // One tree for every size, so a caret stays where it is when the window changes.
      ZStack(alignment: .topLeading) {
        VStack(alignment: .leading, spacing: 1) {
          address
          if isOpen, bodyRows >= addressRows + 6 { envelope }
        }
        .frame(width: isWide ? side : size.columns)
        VStack(alignment: .leading, spacing: isWide || isHigh ? 1 : 0) {
          // The seal stands beside the envelope.
          letter.frame(
            minHeight: isOpen ? (fields == .stacked ? 15 : 11) : 0, alignment: .top)
          seal
        }
        .frame(maxWidth: 66)
        .padding(
          EdgeInsets(
            top: isWide ? 0 : addressRows + (isHigh ? 1 : 0),
            leading: isWide ? side + 3 : 0,
            bottom: 0, trailing: 0))
      }
      .id(resets)
      Spacer()
      KeyLegend()
    }
    .inputStyle(look == .well ? .well : .field)
    .editorStyle(look == .well ? .well : .field)
    .keyBinding("ctrl", "t", label: "reset", priority: 550) { self.reset() }
    .keyBinding("ctrl", "q", label: "quit", priority: 560) { self.quitRequested = true }
  }

  // MARK: The envelope

  private var address: some View {
    VStack(
      alignment: .leading,
      spacing: isHigh && fields != .row && bodyRows >= addressRows ? 1 : 0
    ) {
      field("To", hint: "Will you answer to it?", error: capsule.nameError) {
        Input(text: bind(\.capsule.name))
          .suggestedText(capsule.suggestedName)
          .suffix(capsule.opening.map(String.init) ?? "one day")
          .clearable()
          .focused(bind(\.focus), equals: .name)
      }
      field(
        "Open in", hint: "It is \(thisYear) now", error: capsule.yearsError,
        warning: capsule.yearsWarning
      ) {
        Input(text: bind(\.capsule.years))
          .unit(capsule.wait == 1 ? "year" : "years")
          .stepper(
            onIncrement: { self.setup.capsule.step(by: 1) },
            onDecrement: { self.setup.capsule.step(by: -1) }
          )
          .focused(bind(\.focus), equals: .years)
      }
      field(
        "Password", hint: "Needed to open it", error: capsule.passwordError,
        warning: capsule.passwordWarning
      ) {
        Input(text: bind(\.capsule.password)).secret()
          .focused(bind(\.focus), equals: .password)
      }
      if isHigh {
        field("Enclosed", hint: hasSock ? "So it was you" : "Optional", isRequired: false)
        {
          Input(text: bind(\.capsule.enclosed)).placeholder("A photo, some crumbs")
            .focused(bind(\.focus), equals: .enclosed)
        }
      }
    }
    .fieldStyle(fields == .stacked ? .stacked : fields == .grid ? .grid : .row)
    .disabled(capsule.isSealed)
  }

  private var hasSock: Bool { capsule.enclosed.lowercased().contains("sock") }

  private var envelope: some View {
    let year = capsule.opening.map(String.init) ?? "one day"
    let state =
      capsule.isSealed
      ? TextSpan("● sealed", ascii: "* sealed", tokens: [.success])
      : TextSpan("○ open", ascii: "o open", tokens: [.muted])
    return VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 2) {
        Text([TextSpan(capsule.name, tokens: [.strong])]).lineLimit(1)
        Spacer()
        Text(year)
      }
      Text([TextSpan("Not before \(year)", tokens: [.muted])])
      HStack(spacing: 0) {
        Spacer()
        Text([state])
      }
    }
    .padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
    .border(.rounded)
  }

  // MARK: The letter

  private var letter: some View {
    let sealed = capsule.opening.map { "Sealed until \($0)" } ?? ""
    let editor = Editor(text: bind(\.capsule.letter))
      .placeholder("Dear me,")
      .lineLimit(letterRows)
      .wrap(setup.lines != .cut)
      .lineNumbers(setup.lines == .numbered)
      .buttons {
        if isHigh {
          Button("Clear") { self.setup.capsule.letter = "" }
            .disabled(capsule.letter.isEmpty)
        }
        Button("Another line") { self.setup.capsule.addSentence() }
          .keyboardShortcut("ctrl", "p").disabled(capsule.nextSentence == nil)
      }
    return field(
      "Letter", hint: capsule.isSealed ? nil : "Nobody reads it before then",
      error: capsule.letterError, isRequired: false
    ) {
      (capsule.isSealed ? editor.disabled(reason: sealed) : editor)
        .focused(bind(\.focus), equals: .letter)
    }
    .characterLimit(Capsule.limit)
    .fieldStyle(isWide ? .stacked : .grid)
  }

  /// The most rows the letter may take: what the head, the fields, the seal and the notes
  /// leave. A seal that waits for a mended letter has the row of its note to spare.
  private var letterRows: Int {
    let ring = look == .field ? 2 : 0
    guard !isWide else {
      return min(size.rows - (isHigh ? 12 : capsule.isSealed ? 10 : 9) - ring, 20)
    }
    let hasNote = capsule.letterError != nil || capsule.isSealed
    let others =
      isHigh
      ? 12 + ring + (hasLooks ? 1 : 0)
      : 3 + (hasNote ? 1 : 0) + (capsule.isReady ? 3 : 1)
    return max(size.rows - addressRows - others, 1)
  }

  // MARK: The seal

  private var seal: some View {
    field("Seal", hint: nil, isRequired: false) {
      if capsule.isReady || isHigh {
        code
      } else {
        Text([TextSpan(Self.blocked, tokens: [.muted])])
      }
    }
    .fieldStyle(isWide ? .stacked : .grid)
    .oneTimeCodeFieldStyle(
      setup.code == .underline || !isHigh
        ? .underline : setup.code == .joined ? .joined : .cells)
  }

  private var code: some View {
    let mask: OneTimeCodeFieldMask =
      switch setup.digits {
      case .shown: .visible
      case .dots: .dot
      case .stars: .character("*")
      }
    return OneTimeCodeField(text: bind(\.capsule.seal), length: 4)
      .group(4)
      .mask(mask)
      .state(capsule.isSealed ? .success : capsule.isSealWrong ? .error : nil)
      .hint(sealHint)
      .focused(bind(\.focus), equals: .seal)
      .disabled(!capsule.isReady)
  }

  private var sealHint: String {
    guard capsule.isReady else {
      return Self.blocked
    }
    guard !capsule.isSealed else {
      return "Sealed. Backspace opens"
    }
    return capsule.isSealWrong ? "The wax slid. Wrong year." : "Type the year it opens"
  }

  // MARK: Parts

  init(thisYear: Int) {
    self.thisYear = thisYear
    setup = Setup(capsule: Capsule(thisYear: thisYear))
  }

  convenience init() {
    self.init(thisYear: Calendar(identifier: .gregorian).component(.year, from: Date()))
  }

  /// A field with what is wrong under it, or its hint where there is room for one.
  private func field(
    _ label: String, hint: String?, error: String? = nil, warning: String? = nil,
    isRequired: Bool = true, @ViewBuilder content: () -> some View
  ) -> some View {
    Field(label, content: content)
      .hint(isHigh ? hint : nil).error(error).warning(warning)
      .required(isRequired)
      .labelWidth(.characters(10))
      .tabStopName(label.lowercased())
  }

  private func settings(_ form: DemoSettingForm) -> some View {
    HStack(spacing: 2) {
      if isHigh { looks(form) }
      contents(form)
    }
  }

  /// The settings of how the fields and the seal look, where there is room for them.
  private func looks(_ form: DemoSettingForm) -> some View {
    HStack(spacing: 2) {
      if isOpen {
        DemoSetting("Fields", key: "f", control: true, choice: setup.fields, form: form)
      }
      if hasLooks {
        DemoSetting("Look", key: "l", control: true, choice: setup.look, form: form)
      }
      if isHigh {
        DemoSetting("Code", key: "o", control: true, choice: setup.code, form: form)
      }
    }
  }

  /// The settings of what the seal and the letter show.
  private func contents(_ form: DemoSettingForm) -> some View {
    HStack(spacing: 2) {
      DemoSetting("Digits", key: "g", control: true, choice: setup.digits, form: form)
      DemoSetting("Lines", key: "n", control: true, choice: setup.lines, form: form)
    }
  }

  // MARK: Changes

  /// The head shows the keys of the settings, so they are read here: a key binding would list
  /// them in the legend again.
  func apply(_ event: InputEvent) {
    switch event {
    case .resize(let size): self.size = size
    case .key(let key) where key.kind != .release && key.modifiers == .control:
      switch key.code {
      case .character("f") where isOpen: setup.fields = setup.fields.next
      case .character("l") where hasLooks: setup.look = setup.look.next
      case .character("o") where isHigh: setup.code = setup.code.next
      case .character("g"): setup.digits = setup.digits.next
      case .character("n"): setup.lines = setup.lines.next
      default: break
      }
    default: break
    }
  }

  private func reset() {
    resets += 1
    setup = Setup(capsule: Capsule(thisYear: thisYear))
  }

  private func bind<Value>(_ path: WritableKeyPath<Setup, Value>) -> Binding<Value> {
    Binding(get: { self.setup[keyPath: path] }, set: { self.setup[keyPath: path] = $0 })
  }
}
