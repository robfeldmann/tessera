import Tessera
import TesseraHarness

/// `queue`: the songs up next on a small music player, in a list to play from, trim and empty.
///
/// The arrows select a song, and Enter plays it. The head shows the settings: `r` takes the
/// next look of the rows, `e` what is at their edge, `o` the order, `p` how many presses play
/// a song, and `f` how high the list may be. `x` removes the selected song, `u` puts back what
/// was removed last, `c` clears the list, and `space` pauses. `=` puts every setting and song
/// back, and `q` quits.
final class QueueDemo: Demo {
  private enum Rows: String, CaseIterable { case full, plain, detail }
  private enum Edge: String, CaseIterable { case time, keys }
  private enum Order: String, CaseIterable { case mood, added }
  private enum Press: String, CaseIterable { case twice, once }
  private enum Fit: String, CaseIterable {
    case room
    case six = "6 rows"
  }

  /// The song in the player, since it was last started, paused or let go on.
  private struct Track {
    var song = Song.all[0]
    /// How much of it was heard by then.
    var heard = Duration.zero
    var isPaused = false
    /// Another for each time, so the player counts from that moment.
    var turn = 0
  }

  /// What a person can change, all of which `=` puts back.
  private struct Setup {
    var rows = Rows.full
    var edge = Edge.time
    var order = Order.mood
    var press = Press.twice
    var fit = Fit.room
    /// The first song plays from the start.
    var selection: Song.ID? = Song.all[0].id
    /// The songs taken out, those removed together in one group.
    var removed: [[Song.ID]] = []
    var focus: String? = "list"
  }

  static let name = "queue"
  static let summary = "Songs up next: play, trim, empty"
  static let views = ["List", "Item", "Button", "TimelineView"]
  static let sources = ["DemoSupport/Queue.swift", "DemoSupport/QueueDemo.swift"]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  static let fixtures: [DemoFixture<QueueDemo>] = []

  /// Enter plays a song here, so the legend says so.
  private static let wording: Wording = {
    var wording = Wording()
    wording.legend.open = "play"
    return wording
  }()

  private var setup = Setup()
  private var track = Track()
  private var size = TerminalSize(columns: 80, rows: 24)
  /// Another list for each reset, so it starts at the top again.
  private var resets = 0
  private var quitRequested = false

  var isFinished: Bool { quitRequested }

  private var isWide: Bool { size.columns >= 76 }
  /// The width of the player and the buttons beside the list.
  private var side: Int { min(size.columns / 3, 38) }

  /// The songs in the list, from the top.
  private var songs: [Song] {
    let removed = Set(setup.removed.joined())
    return (setup.order == .mood ? Song.all : Song.added).filter {
      !removed.contains($0.id)
    }
  }

  /// The songs that `1` to `9` play, none while the edge shows how long each song is.
  private var numbered: [Song] {
    Array(songs.filter { $0.seconds != nil }.prefix(setup.edge == .keys ? 9 : 0))
  }

  // MARK: Body

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ViewThatFits(in: .horizontal) {
        settings(.choices, spacing: 2)
        settings(.current, spacing: 3)
        settings(.short, spacing: 1)
      }
      if size.rows >= 16 { Text("") }
      // One tree for every size, so the player keeps its time when the window changes.
      ZStack(alignment: isWide ? .topTrailing : .bottomLeading) {
        list.id(resets)
          .padding(
            isWide
              ? EdgeInsets(top: 0, leading: 0, bottom: 1, trailing: side + 3)
              : EdgeInsets(
                top: 0, leading: 0, bottom: size.rows >= 16 ? 3 : 2, trailing: 0)
          )
          .frame(maxWidth: Int.max, maxHeight: Int.max)
        VStack(alignment: .leading, spacing: isWide ? 1 : 0) {
          player.id(track.turn)
            .padding(EdgeInsets(top: 0, leading: isWide ? 1 : 0, bottom: 0, trailing: 0))
          controls
        }
        .frame(width: isWide ? side : size.columns)
      }
      .layoutPriority(1)
      Spacer()
      KeyLegend()
    }
    .wording(Self.wording)
    .keyBinding("=", label: "reset", priority: 510) {
      self.resets += 1
      self.setup = Setup()
      self.play(Song.all[0])
    }
    .keyBinding("q", label: "quit", priority: 560) { self.quitRequested = true }
  }

  private var list: some View {
    let songs = songs
    let numbers = Dictionary(
      uniqueKeysWithValues: numbered.enumerated().map { ($1.id, String($0 + 1)) })
    let list = List(selection: bind(\.selection)) {
      if setup.order == .mood {
        ForEach(Mood.allCases, id: \.self) { mood in
          let part = songs.filter { $0.mood == mood }
          if !part.isEmpty {
            if self.size.rows >= 24, mood != songs.first?.mood { Text("") }
            Text([TextSpan(mood.rawValue, tokens: [.strong])])
            ForEach(part) { self.row($0, key: numbers[$0.id]) }
          }
        }
      } else {
        ForEach(songs) { self.row($0, key: numbers[$0.id]) }
      }
    }
    .onActivate { id in songs.first { $0.id == id }.map(self.play) }
    .empty("Nothing up next. Put the songs back with u.")
    return (setup.fit == .six ? list.max(lines: 6) : list)
      .rowActivates(on: setup.press == .once ? .firstPress : .secondPress)
      .focused(bind(\.focus), equals: "list")
  }

  private var controls: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 1) {
        Button("Remove") { self.remove(self.setup.selection.map { [$0] } ?? []) }
          .keyboardShortcut("x").disabled(setup.selection == nil)
        Button("Put back") { self.restore() }
          .keyboardShortcut("u").disabled(setup.removed.isEmpty)
        if !isWide { clear }
      }
      if isWide {
        clear
        Text("")
        Text([
          " ",
          TextSpan("\(songs.count) of \(Song.all.count) songs up next", tokens: [.muted]),
        ])
      }
    }
  }

  private var clear: some View {
    Button("Clear") { self.remove(self.songs.map(\.id)) }
      .keyboardShortcut("c").disabled(songs.isEmpty)
  }

  /// The song playing: its bars, name and state, and how much of it was heard.
  ///
  /// In one row there is no room for the state beside the bars, so it takes their place while
  /// they stand still.
  private var player: some View {
    TimelineView(.none) { [self] start in
      let end = start.appeared + track.song.length - track.heard
      let beats: TickRequirement = track.isPaused ? .none : .every(Bars.beat, until: end)
      TimelineView(beats) { [self] context in
        let heard =
          track.isPaused
          ? track.heard
          : min(track.heard + context.now - start.appeared, track.song.length)
        let isOver = heard == track.song.length
        let state = isOver ? "Finished" : track.isPaused ? "Paused" : "Playing"
        let name = Text([TextSpan(track.song.name, tokens: [.strong])])
        VStack(alignment: .leading, spacing: 0) {
          if isWide {
            Bars(
              song: track.song, heard: heard, count: (side - 1) / 3,
              rows: size.rows < 13 ? 2 : size.rows / 4)
            time(heard, width: side - 12)
            name
            Text([TextSpan(state, tokens: [.muted])])
          } else {
            HStack(spacing: 1) {
              if track.isPaused || isOver {
                Text([TextSpan(state, tokens: [.muted])]).frame(
                  width: 8, alignment: .leading)
              } else {
                Bars(song: track.song, heard: heard, count: 3, rows: 1)
              }
              name.frame(width: 25, alignment: .leading)
              if size.columns >= 56 {
                time(heard, width: size.columns - 45)
              } else {
                Text(clock(Int(heard / .seconds(1))))
              }
            }
          }
        }
        .keyBinding(
          "space", label: isOver ? "again" : track.isPaused ? "go on" : "pause",
          priority: isWide ? 540 : 510
        ) {
          self.track.heard = isOver ? .zero : heard
          self.track.isPaused = !isOver && !self.track.isPaused
          self.track.turn += 1
        }
      }
    }
  }

  init() {}

  private func row(_ song: Song, key: String?) -> some View {
    let isPlaying = song.id == track.song.id
    let sign = setup.rows == .full ? song.mood.sign : nil
    let time = [TextSpan(song.seconds.map(clock) ?? "out Friday")]
    let mark =
      isPlaying ? [TextSpan("▶ ", ascii: "> ", tokens: [song.mood.sign.token])] : []
    return Item([TextSpan(song.name, tokens: isPlaying ? [.strong] : [])])
      .detail(setup.rows == .plain ? nil : song.artist)
      .value(key == nil ? mark + time : mark)
      .icon(sign?.icon)
      .hint(key.map { [$0] } ?? [])
      .disabled(song.seconds == nil)
      .tone(sign?.tone)
  }

  private func time(_ heard: Duration, width: Int) -> some View {
    let done = Int(heard / track.song.length * Double(width))
    return Text([
      TextSpan(clock(Int(heard / .seconds(1))) + " "),
      TextSpan(
        String(repeating: "━", count: done), ascii: String(repeating: "=", count: done),
        tokens: [.accent]),
      TextSpan(
        String(repeating: "─", count: width - done),
        ascii: String(repeating: "-", count: width - done), tokens: [.muted]),
      TextSpan(" " + clock(track.song.seconds ?? 0), tokens: [.muted]),
    ])
  }

  private func clock(_ seconds: Int) -> String {
    "\(seconds / 60):\(seconds % 60 < 10 ? "0" : "")\(seconds % 60)"
  }

  private func settings(_ form: DemoSettingForm, spacing: Int) -> some View {
    HStack(spacing: spacing) {
      DemoSetting("Rows", key: "r", choice: setup.rows, form: form)
      DemoSetting("Edge", key: "e", choice: setup.edge, form: form)
      DemoSetting("Order", key: "o", choice: setup.order, form: form)
      DemoSetting("Press", key: "p", choice: setup.press, form: form)
      DemoSetting("Fit", key: "f", choice: setup.fit, form: form)
    }
  }

  // MARK: Changes

  /// The head and the rows show the keys of the settings and the songs, so they are read
  /// here: a key binding would list them in the legend again.
  func apply(_ event: InputEvent) {
    switch event {
    case .resize(let size):
      self.size = size
    case .key(let key) where key.kind != .release && key.modifiers.isEmpty:
      switch key.code {
      case .character("r"): setup.rows = setup.rows.next
      case .character("e"): setup.edge = setup.edge.next
      case .character("o"): setup.order = setup.order.next
      case .character("p"): setup.press = setup.press.next
      case .character("f"): setup.fit = setup.fit.next
      case .character(let digit):
        guard let number = digit.wholeNumberValue, numbered.indices.contains(number - 1)
        else {
          break
        }
        setup.selection = numbered[number - 1].id
        play(numbered[number - 1])
      default: break
      }
    default:
      break
    }
  }

  private func play(_ song: Song) {
    track = Track(song: song, turn: track.turn + 1)
  }

  /// Takes songs out; the list then selects the one that follows by itself.
  private func remove(_ ids: [Song.ID]) {
    if !ids.isEmpty { setup.removed.append(ids) }
  }

  private func restore() {
    let group = setup.removed.removeLast()
    setup.selection = group.count == 1 ? group[0] : setup.selection ?? group[0]
  }

  private func bind<Value>(_ path: WritableKeyPath<Setup, Value>) -> Binding<Value> {
    Binding(get: { self.setup[keyPath: path] }, set: { self.setup[keyPath: path] = $0 })
  }
}
