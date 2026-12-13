import Tessera
@_spi(Looks) import TesseraWidgets

/// One question of the `looks` program: a title, a sentence, and a sample the program draws
/// twice, once under each look.
///
/// **How a page gives its sample.** `sample` is a closure that builds the view once per
/// draw, with no parameter. The program draws it twice, wrapped in
/// `.environment(\.kindLooks, …)` set to the page's property at its first case (A) and at
/// its second (B), so a sample reads nothing about looks itself: it builds the kind and
/// nothing else, and the kind branches on the environment. A sample that needs a width
/// reads it from the layout (`Flex`, a frame), never from the program.
///
/// **How a page says it needs `NO_COLOR` or ASCII.** `drawing` is the mode both samples
/// start in, `.terminal` unless the question is only visible without colour (`.noColor`)
/// or in ASCII (`.ascii`). The program wraps each sample in `.kindLooksDrawing(mode)`,
/// which sets the roles or the charset for that subtree alone, says on the page that the
/// question shows only in that mode, and lets `c` cycle the modes from there. A page whose
/// two looks differ in more than one mode, with the same sample drawn differently in colour
/// and out of it, sets `showsModes` so `c` works there too; on any other page `c` is not
/// offered.
///
/// **How long a title may be.** The list of picks draws `B  kind · title` on one row, so
/// `3 + kind.count + 3 + title.count` is at most 40, the narrowest screen; a test fails on
/// a longer one. Keep a title to about 26 characters.
@MainActor
struct LooksPage {
  /// The `KindLooks` property this page asks about: its name is the page's id, the key of
  /// its pick in the picks file.
  let id: String

  /// The kind the question belongs to, as its design page names it: `kv`, `stats`.
  let kind: String

  /// The question in a few words, for the head row and the list of picks.
  let title: String

  /// The question in one plain sentence, with no role or token names unless the question
  /// is about them.
  let sentence: String

  /// The mode both samples start in.
  let drawing: KindLooksDrawing

  /// Whether `c` cycles the drawing mode on this page.
  let showsModes: Bool

  /// The name of the page's fixture, `looks/<id>` with the id in kebab-case.
  var fixtureName: String {
    var name = "looks/"
    for character in id {
      if character.isUppercase {
        name += "-" + character.lowercased()
      } else {
        name.append(character)
      }
    }
    return name
  }

  private let alternative: (KindLooks) -> KindLooks
  private let build: () -> AnyView

  /// A page for the property `look` of `KindLooks`, which `id` names.
  ///
  /// Both are given because a key path cannot say its own name; the page-list test checks
  /// that `look` changes exactly the property `id` names.
  init<Look: KindLook, Sample: View>(
    id: String,
    _ look: WritableKeyPath<KindLooks, Look>,
    kind: String,
    title: String,
    sentence: String,
    drawing: KindLooksDrawing = .terminal,
    showsModes: Bool = false,
    @ViewBuilder sample: @escaping () -> Sample
  ) {
    self.id = id
    self.kind = kind
    self.title = title
    self.sentence = sentence
    self.drawing = drawing
    self.showsModes = showsModes || drawing != .terminal
    alternative = { looks in
      var looks = looks
      looks[keyPath: look] = .alternative
      return looks
    }
    build = { AnyView(sample()) }
  }

  /// The looks of `side`: every question as drawn, the page's own as `side` says.
  func looks(_ side: LooksSide) -> KindLooks {
    switch side {
    case .drawn: KindLooks()
    case .alternative: alternative(KindLooks())
    }
  }

  /// The sample drawn for `side` in `mode`.
  func sample(_ side: LooksSide, in mode: KindLooksDrawing) -> some View {
    build()
      .kindLooksDrawing(mode)
      .environment(\.kindLooks, looks(side))
  }
}

/// The two versions of a question, A and B.
enum LooksSide: Sendable {
  case alternative
  case drawn

  /// The letter of the side in the program and its pick in the picks file.
  var letter: String {
    switch self {
    case .drawn: "a"
    case .alternative: "b"
    }
  }
}

/// Every page of the program, assembled from one file per kind.
///
/// A kind's file, `LooksPages+<Kind>.swift`, holds `static let <kind>Pages: [LooksPage]`
/// and nothing else; this list names the files in the table's order, so adding a question
/// is one entry in its kind's file and never touches another kind's lines.
@MainActor
enum LooksPages {
  static let all: [LooksPage] =
    avatarPages + avatarsPages + badgePages + cardPages + colPages + kbdPages + kvPages
    + meterPages + progressPages + rowPages + segPages + spacerPages + statsPages
    + statusPages
}
