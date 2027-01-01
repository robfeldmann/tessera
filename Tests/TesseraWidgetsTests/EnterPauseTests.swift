import Observation
import TesseraLayout
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraCore
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// A question and what was done about it.
@Observable
@MainActor
private final class Asker: @unchecked Sendable {
  var asking = false
  var log: [String] = []
}

/// A page that asks a question.
private enum Surface: CaseIterable {
  case confirm
  case destructiveConfirm
  /// A search panel whose question Enter asks.
  case panel

  var question: String {
    self == .panel ? "Really ant?" : "Sure?"
  }

  /// The page before anything is asked.
  @MainActor
  func page(_ asker: Asker, releases: Bool = false) -> TimedPage {
    TimedPage(reportsReleases: releases) { view(asker, shortcut: ["enter"]) }
  }

  @MainActor
  @ViewBuilder
  func view(_ asker: Asker, shortcut: [String]) -> some View {
    switch self {
    case .confirm, .destructiveConfirm:
      VStack {
        List(selection: Binding(get: { "Ask" }, set: { _ in })) {
          ForEach(["Ask"], id: \.self) { Item($0) }
        }
        .onActivate { _ in asker.asking = true }
        .rowActivates(on: .firstPress)
        if asker.asking {
          Confirm(
            "Sure?", action: "Delete",
            role: self == .destructiveConfirm ? .destructive : nil
          ) { answer(asker, "confirm") }
          .onCancel { answer(asker, "cancel") }
        }
      }
    case .panel:
      SearchPanel(items: [SearchPanelItem("ant", value: "ant")])
        .size(.lg)
        .actions([
          SearchPanelAction(
            "Delete", role: .destructive, confirm: { "Really \($0)?" },
            action: { _ in asker.log.append("delete") }
          )
          .keyboardShortcut(shortcut)
        ])
    }
  }

  @MainActor
  private func answer(_ asker: Asker, _ answer: String) {
    asker.log.append(answer)
    asker.asking = false
  }
}

extension TimedPage {
  /// Whether the question of `surface` is on the page.
  fileprivate func asks(_ surface: Surface) -> Bool {
    screen.contains(surface.question)
  }

  /// A press of Enter, `milliseconds` after the input before it.
  fileprivate mutating func enter(after milliseconds: Int) {
    key(.enter, [], .press, after: .milliseconds(milliseconds))
  }
}

@MainActor
@Suite
struct EnterPauseTests {
  @Test(arguments: Surface.allCases)
  private func `a held Enter does not answer the question it asked`(surface: Surface) {
    let asker = Asker()
    var page = surface.page(asker)

    page.enter(after: 2_000)
    #expect(page.asks(surface))
    for pause in [500, 33, 33] {
      page.enter(after: pause)
      #expect(page.asks(surface))
    }
    #expect(asker.log.isEmpty)

    page.enter(after: 734)
    #expect(!page.asks(surface))
  }

  @Test(arguments: Surface.allCases)
  private func `an ignored Enter starts the pause again`(surface: Surface) {
    let asker = Asker()
    var page = surface.page(asker)

    page.enter(after: 2_000)
    for pause in [533, 467] {
      page.enter(after: pause)
      #expect(page.asks(surface))
    }

    page.enter(after: 601)
    #expect(!page.asks(surface))
  }

  @Test(arguments: Surface.allCases)
  private func `Enter answers at once a question a click asked`(surface: Surface) throws {
    let asker = Asker()
    var page = TimedPage(reportsReleases: false) {
      surface.view(asker, shortcut: ["ctrl", "d"])
    }
    let opener = try page.place(of: surface == .panel ? "Delete" : "Ask")

    page.click(column: opener.column, row: opener.row)
    #expect(page.asks(surface))
    page.enter(after: 50)
    #expect(!page.asks(surface))
  }

  @Test(arguments: [Surface.confirm, .destructiveConfirm])
  private func `Enter answers at once a question the program asked`(surface: Surface) {
    let asker = Asker()
    var page = surface.page(asker)
    asker.asking = true
    page.settle()

    page.enter(after: 50)
    #expect(asker.log == [surface == .confirm ? "confirm" : "cancel"])
  }

  @Test(arguments: Surface.allCases)
  private func `with releases reported a quick second press answers`(surface: Surface) {
    let asker = Asker()
    var page = surface.page(asker, releases: true)

    page.enter(after: 2_000)
    page.key(.enter, [], .release, after: .milliseconds(20))
    #expect(page.asks(surface))
    page.enter(after: 80)
    #expect(!page.asks(surface))
  }

  @Test(arguments: Surface.allCases)
  private func `a repeat of Enter does not answer`(surface: Surface) {
    let asker = Asker()
    var page = surface.page(asker, releases: true)

    page.enter(after: 2_000)
    page.key(.enter, [], .repeat, after: .milliseconds(700))
    #expect(page.asks(surface))
    #expect(asker.log.isEmpty)
  }

  @Test(arguments: Surface.allCases)
  private func `an Enter without a time answers`(surface: Surface) {
    let asker = Asker()
    var page = surface.page(asker)

    page.enter(after: 2_000)
    page.sendWithoutTime(.key(Key(code: .enter)))
    #expect(!page.asks(surface))
  }

  @Test(arguments: [Surface.confirm, .destructiveConfirm])
  private func `the confirming key is not made to wait`(surface: Surface) {
    let asker = Asker()
    var page = surface.page(asker)

    page.enter(after: 2_000)
    page.key(.character("y"), [], .press, after: .milliseconds(50))
    #expect(asker.log == ["confirm"])
  }
}
