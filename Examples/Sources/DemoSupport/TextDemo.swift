import Tessera
import TesseraHarness

/// `text`: what `Text` does with a letter, on the postcards a small rover sends from Mars.
///
/// The head shows the settings. `w` takes the next way to wrap, `l` the next limit on the
/// lines of the letter, and `c` the next place of a cut: the end, the middle, or the start of
/// a text that does not fit, which on the first screen is a line of the address. `<` and `>`
/// move the line between the letter and the address, so the one wraps again while the other is
/// cut or whole. On a screen too narrow for both, they make the card narrower and wider.
///
/// `space` wakes the rover and `n` turns to the next card. Around the letter are the views
/// that go with text: `Icon`, `KeyCaps`, and `Badge`. `=` puts the settings and the card
/// back, and `q` quits.
final class TextDemo: Demo {
  private enum Wrap: String, CaseIterable {
    case word
    case letter
    case none

    var value: TextWrap {
      switch self {
      case .word: .word
      case .letter: .character
      case .none: .none
      }
    }
  }

  private enum Lines: String, CaseIterable {
    case all
    case three = "3"
    case one = "1"

    var limit: Int? { Int(rawValue) }
  }

  private enum Cut: String, CaseIterable {
    case end
    case middle
    case start

    var mode: TruncationMode {
      switch self {
      case .end: .tail
      case .middle: .middle
      case .start: .head
      }
    }
  }

  static let name = "text"
  static let summary = "Wrapping and cutting on postcards"
  static let views = ["Text", "Icon", "KeyCaps", "Badge"]
  static let sources = ["DemoSupport/Postcard.swift", "DemoSupport/TextDemo.swift"]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  static let fixtures: [DemoFixture<TextDemo>] = []

  private var wrap = Wrap.word
  private var lines = Lines.all
  private var cut = Cut.end

  /// The columns `<` and `>` have moved the line, or the edge of a card with no address,
  /// on a screen with room for it.
  private var asked = 0
  private var cardIndex = 0
  private var isAwake = false
  private var size = TerminalSize(columns: 80, rows: 24)
  private var quitRequested = false

  var isFinished: Bool {
    quitRequested
  }

  private var card: Postcard { Postcard.all[cardIndex] }

  // MARK: Measures

  private var hasAddress: Bool { size.columns >= 60 }

  private var cardColumns: Int {
    hasAddress ? widestCard : size.columns + moved
  }

  private var widestCard: Int { min(size.columns - 4, 92) }

  private var cardRows: Int {
    let room = size.rows - 2
    return room < 20 ? room : min(room - 2, 18)
  }

  /// The columns of the letter where the address stands beside it.
  private var letterColumns: Int { cardColumns * 21 / 40 + moved }

  /// The rows of the letter: all of the card, or all but the rover's where no address has it.
  private var letterRows: Int { cardRows - (hasAddress ? 2 : 3) }

  /// Whether the card has room for the long letter, before `<` and any setting, so that
  /// neither changes what the rover wrote.
  private var isLong: Bool {
    letterRows * (hasAddress ? widestCard * 21 / 40 : size.columns - 4) >= 390
  }

  /// Whether the card has room for blank lines and a closing around the long letter.
  private var isAiry: Bool { isLong && letterRows >= 16 }

  /// How far the line, or the edge, can move.
  private var moves: ClosedRange<Int> {
    guard hasAddress else {
      return (28 - size.columns)...0
    }
    let start = widestCard * 21 / 40
    return (22 - start)...(widestCard - 26 - start)
  }

  private var moved: Int { min(max(asked, moves.lowerBound), moves.upperBound) }

  // MARK: Body

  var body: some View {
    VStack(spacing: 0) {
      settings
      postcard
        .frame(width: cardColumns, height: cardRows)
        .frame(width: size.columns, height: size.rows - 2, alignment: .center)
      KeyLegend()
    }
    .keyBinding("<", label: "message", priority: 570, isEnabled: moved > moves.lowerBound)
    {
      self.move(-1)
    }
    .keyBinding(">", label: "message", priority: 570, isEnabled: moved < moves.upperBound)
    {
      self.move(1)
    }
    .keyBinding("space", label: isAwake ? "good night" : "wake Pip", priority: 540) {
      self.isAwake.toggle()
    }
    .keyBinding("n", label: "next", priority: 550) {
      self.cardIndex = (self.cardIndex + 1) % Postcard.all.count
    }
    .keyBinding("=", label: "reset", priority: 510) { self.reset() }
    .keyBinding("q", label: "quit", priority: 560) { self.quitRequested = true }
  }

  private var settings: some View {
    ViewThatFits(in: .horizontal) {
      settings(.choices)
      settings(.current)
      settings(.short)
    }
  }

  private var postcard: some View {
    HStack(alignment: .top, spacing: 1) {
      letter
      if hasAddress {
        Divider().style(Style(attributes: .dim))
        address.frame(width: cardColumns - letterColumns - 9)
      }
    }
    .padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
    .border(.rounded)
  }

  /// The rows it has are the letter's limit too: a letter too tall for them is cut.
  private var letter: some View {
    VStack(alignment: .leading, spacing: 0) {
      writing.frame(height: letterRows, alignment: .topLeading)
      if !hasAddress {
        rover
      }
    }
    .frame(width: hasAddress ? letterColumns : cardColumns - 4)
  }

  private var writing: some View {
    VStack(alignment: .leading, spacing: 0) {
      if isAiry {
        Text("")
      }
      Text(card.greeting)
      if isAiry {
        Text("")
      }
      Text(isLong ? card.letter : card.note)
        .wrap(wrap.value).lineLimit(lines.limit).truncationMode(cut.mode)
        .layoutPriority(-1)
      if isAiry && !card.crew.isEmpty {
        Text("")
      }
      ForEach(card.crew, id: \.name) { member in
        HStack(spacing: 1) {
          Text(member.name).lineLimit(1).truncationMode(self.cut.mode)
          Spacer()
          Text(member.job)
        }
      }
      if isAiry {
        Text("")
        closing
      }
    }
  }

  /// The address with all the news, or with the weather alone where the card is low.
  private var address: some View {
    ViewThatFits(in: .vertical) {
      address(newsCount: 3)
      address(newsCount: 1)
    }
  }

  private var stamp: some View {
    VStack(alignment: .center, spacing: 0) {
      HStack(spacing: 1) {
        Icon(card.stamp).tone(.accent)
        Text("MARS").bold()
      }
      Text(card.sol).italic()
    }
    .padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
    .border(.double)
  }

  private var rover: some View {
    HStack(spacing: 1) {
      Text("Pip is")
      Badge(isAwake ? "awake" : "asleep").tone(isAwake ? .success : .muted)
    }
  }

  @ViewBuilder private var closing: some View {
    if isAwake {
      Text("I'm up! I'm up!")
    } else {
      HStack(spacing: 1) {
        Text("Write soon. Press")
        KeyCaps("space")
        Text("to wake me.")
      }
      .wrap()
    }
  }

  init() {}

  /// The head shows the keys of the settings, so they are read here: a key binding would list
  /// them in the legend again.
  func apply(_ event: InputEvent) {
    switch event {
    case .resize(let size):
      self.size = size
    case .key(let key) where key.kind != .release && key.modifiers.isEmpty:
      switch key.code {
      case .character("w"): wrap = wrap.next
      case .character("l"): lines = lines.next
      case .character("c"): cut = cut.next
      case .left: move(-1)
      case .right: move(1)
      default: break
      }
    default: break
    }
  }

  private func move(_ columns: Int) {
    asked = min(max(moved + columns, moves.lowerBound), moves.upperBound)
  }

  private func settings(_ form: DemoSettingForm) -> some View {
    HStack(spacing: 3) {
      DemoSetting("Wrap", key: "w", choice: wrap, form: form)
      DemoSetting("Lines", key: "l", choice: lines, form: form)
      DemoSetting("Cut", key: "c", choice: cut, form: form)
    }
  }

  private func reset() {
    (wrap, lines, cut, asked) = (.word, .all, .end, 0)
    (cardIndex, isAwake) = (0, false)
  }

  private func address(newsCount: Int) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 0) {
        Spacer()
        stamp
      }
      Spacer()
      ForEach(card.address, id: \.self) { line in
        Text(line).wrap(.none).lineLimit(1).truncationMode(self.cut.mode)
      }
      Spacer()
      fact(.warning, .warning, "Dust until Thursday")
      if newsCount > 1 {
        fact(.check, .success, "Wheel oiled")
        fact(.clock, .info, "14 minutes to Earth")
      }
      Spacer()
      rover
    }
  }

  private func fact(_ icon: IconName, _ tone: Tone, _ words: String) -> some View {
    HStack(spacing: 1) {
      Icon(icon).tone(tone)
      Text(words).wrap(.none).lineLimit(1)
    }
  }
}
