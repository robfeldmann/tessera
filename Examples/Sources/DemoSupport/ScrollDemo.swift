import Tessera
import TesseraHarness
import TesseraWidgets

/// `scroll`: a runbook page for rotating a service's signing keys, one column taller than
/// the screen, with a viewport of each kind inside it.
///
/// The page is a scroll view that fills the screen between a head row (the run's state and
/// how many steps are done) and the dock. Its column holds, top to bottom, the four steps,
/// each a line of text and a button; the recent rotations, a list capped at four rows; the
/// audit trail, a scroll view of its own five rows tall; and the action bar, a row of
/// buttons wider than the screen in a scroll view that scrolls columns, two rows tall so
/// that its mark has a row under the buttons. A turn of the wheel moves the viewport under
/// the pointer one row, three in the list, or one column in the bar, and at an end of that
/// viewport it moves the one around it.
///
/// Each scroll view that overflows draws its mark in its last column, the bar in its last
/// row: the page's at the screen's edge, the trail's at the edge of its five rows.
///
/// A step's button marks the step done, and an action in the bar sets the run's state in
/// the head. Every button has its key, which `n f r v` and `p u x e t o a R` spell out on
/// the button itself. `q` quits.
///
/// A fixture with a thousand audit lines, `scroll/1000-rows`, is what the cost of a notch
/// of the wheel is measured over, and one with five, `scroll/5-rows`, shows the trail
/// without a mark.
///
/// A third, `scroll/sign-off`, puts a switch under each step for the person on call to
/// confirm it, so the page holds views that take focus above and below its fold.
///
/// A fourth, `scroll/log`, is the audit trail alone, in a box as tall as the screen. It
/// follows its last line until it is moved up. `w` writes a line and `F` follows again.
final class ScrollDemo: Demo {
  /// A step of the runbook.
  private struct Step: Identifiable {
    var id: String
    var title: String
    var detail: String
    var button: String
    var key: String
  }

  /// A rotation done before, the people who ran it in the list's value column.
  private struct Rotation: Identifiable {
    var id: String
    var who: String
  }

  /// A line of the audit trail.
  private struct Entry: Identifiable {
    var id: Int
    var text: String
  }

  /// A button of the action bar and the state it leaves the run in.
  private struct Action: Identifiable {
    var id: String
    var key: String
    var state: String
    var isDanger = false
  }

  static let name = "scroll"
  static let summary = "A runbook taller than the screen"
  static let views = ["ScrollView", "ScrollIndicator", "List", "Toggle"]
  static let sources = ["DemoSupport/ScrollDemo.swift"]
  static let minimum = TerminalSize(columns: 40, rows: 14)
  static let viewports: [Viewport] = [
    .desktop, .custom(TerminalSize(columns: 40, rows: 14)),
  ]
  static let fixtures: [DemoFixture<ScrollDemo>] = [
    DemoFixture("scroll/1000-rows") { ScrollDemo(auditLines: 1_000) },
    DemoFixture("scroll/5-rows") { ScrollDemo(auditLines: 5) },
    DemoFixture("scroll/log") { ScrollDemo(auditLines: 24, showsLog: true) },
    DemoFixture("scroll/sign-off") { ScrollDemo(auditLines: 24, signsOff: true) },
  ]

  /// The widest the page's column grows. The cells to its right before the page's mark, at
  /// least three on the narrowest screen, belong to the page alone, so a turn of the wheel
  /// there moves the page whatever it shows.
  private static let columnWidth = 36

  private static let steps = [
    Step(
      id: "announce", title: "Announce the window",
      detail: "Tell on-call before keys move.", button: "Notify", key: "n"),
    Step(
      id: "freeze", title: "Freeze deploys",
      detail: "Nothing ships while keys move.", button: "Freeze", key: "f"),
    Step(
      id: "rotate", title: "Rotate the keys",
      detail: "Issue signing-2027-q1.", button: "Rotate", key: "r"),
    Step(
      id: "verify", title: "Verify the signatures",
      detail: "Check one build against it.", button: "Verify", key: "v"),
  ]

  private static let rotations = [
    Rotation(id: "signing-2026-q4", who: "Ada"),
    Rotation(id: "signing-2026-q3", who: "Grace"),
    Rotation(id: "signing-2026-q2", who: "Katherine"),
    Rotation(id: "signing-2026-q1", who: "Margaret"),
    Rotation(id: "signing-2025-q4", who: "Dorothy"),
    Rotation(id: "signing-2025-q3", who: "Hedy"),
    Rotation(id: "signing-2025-q2", who: "Edith"),
    Rotation(id: "signing-2025-q1", who: "Radia"),
    Rotation(id: "signing-2024-q4", who: "Barbara"),
  ]

  private static let actions = [
    Action(id: "Pause", key: "p", state: "paused"),
    Action(id: "Resume", key: "u", state: "running"),
    Action(id: "Export", key: "x", state: "exported"),
    Action(id: "Escrow", key: "e", state: "escrowed"),
    Action(id: "Report", key: "t", state: "reported"),
    Action(id: "Revoke", key: "o", state: "revoked", isDanger: true),
    Action(id: "Archive", key: "a", state: "archived"),
    Action(id: "Roll back", key: "R", state: "rolled back", isDanger: true),
  ]

  private static let events = [
    "window announced", "deploys frozen", "key issued", "key published",
    "signature checked", "deploys resumed", "old key retired", "window closed",
  ]

  private let showsLog: Bool
  private let signsOff: Bool
  private var trail: [Entry]
  private var followsLog = true
  private var done: Set<String> = []
  private var confirmed: Set<String> = []
  private var run = "running"
  private var selected: String? = "signing-2026-q4"
  private var quitRequested = false

  var isFinished: Bool {
    quitRequested
  }

  var body: some View {
    VStack {
      head
        .frame(height: 1)
      if showsLog {
        logView
      } else {
        page
      }
      Status {
        KeyLegend()
      }
      .frame(height: 2)
    }
    .frame(minWidth: .fraction(1), minHeight: .fraction(1))
    .keyBinding("q", label: "quit", priority: 510) {
      self.quitRequested = true
    }
  }

  convenience init() {
    self.init(auditLines: 24)
  }

  private init(auditLines: Int, showsLog: Bool = false, signsOff: Bool = false) {
    self.showsLog = showsLog
    self.signsOff = signsOff
    trail = (0..<auditLines).map(Self.entry)
  }

  private static func entry(_ index: Int) -> Entry {
    let minutes = 9 * 60 + index
    let clock = "\(pad(minutes / 60 % 24)):\(pad(minutes % 60))"
    let event = events[index % events.count]
    return Entry(id: index, text: "\(clock)  #\(index + 1)  \(event)")
  }

  private static func pad(_ number: Int) -> String {
    number < 10 ? "0\(number)" : "\(number)"
  }

  func apply(_ event: InputEvent) {
    guard case .key(let key) = event, isQuitKey(key) else {
      return
    }
    quitRequested = true
  }
}

// MARK: - The parts of the page

extension ScrollDemo {
  /// The run's state on the left of the head and the steps done on the right.
  private var head: some View {
    HStack(spacing: 1) {
      Text("Key rotation", style: Style(attributes: [.bold]))
      Spacer()
      Text(
        "\(run) · \(done.count) of \(Self.steps.count) done",
        style: Style(attributes: [.dim]))
    }
  }

  private var page: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 1) {
        ForEach(Self.steps) { step in
          self.stepView(step)
        }
        rotationsView
        trailView
        actionsView
      }
      .frame(maxWidth: Self.columnWidth)
    }
    .id("page")
  }

  /// The audit trail as the whole page, following its last line.
  private var logView: some View {
    Box(title: "Audit trail") {
      ScrollView {
        ForEach(trail) { entry in
          Text(entry.text)
        }
      }
      .followsEnd(Binding(get: { self.followsLog }, set: { self.followsLog = $0 }))
      .noun("line")
      .id("log")
    }
    .keyBinding("w", label: "write") {
      self.trail.append(Self.entry(self.trail.count))
    }
    .keyBinding("F", label: "follow") {
      self.followsLog = true
    }
  }

  private var rotationsView: some View {
    VStack(alignment: .leading, spacing: 0) {
      section("Recent rotations", count: "\(Self.rotations.count)")
      List(selection: selected) {
        ForEach(Self.rotations) { rotation in
          Item(rotation.id).value(rotation.who).id(rotation.id)
        }
      }
      .max(lines: 4)
      .onSelect { self.selected = $0 }
    }
  }

  private var trailView: some View {
    VStack(alignment: .leading, spacing: 0) {
      section("Audit trail", count: "\(trail.count) lines")
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(trail) { entry in
            Text(entry.text)
          }
        }
      }
      .id("trail")
      .frame(height: 5)
    }
  }

  private var actionsView: some View {
    VStack(alignment: .leading, spacing: 0) {
      section("Actions", count: "\(Self.actions.count)")
      ScrollView(.horizontal) {
        HStack(spacing: 1) {
          ForEach(Self.actions) { action in
            Button(action.id, role: action.isDanger ? .destructive : nil) {
              self.run = action.state
            }
            .keyboardShortcut(action.key)
          }
        }
      }
      .id("actions")
      .frame(height: 2)
    }
  }

  private func stepView(_ step: Step) -> some View {
    let mark = done.contains(step.id) ? "[x]" : "[ ]"
    let number = (Self.steps.firstIndex { $0.id == step.id } ?? 0) + 1
    return VStack(alignment: .leading, spacing: 0) {
      Text("\(mark) \(number) \(step.title)", style: Style(attributes: [.bold]))
      Text("    \(step.detail)", style: Style(attributes: [.dim]))
      Button(step.button) { self.done.insert(step.id) }
        .keyboardShortcut(step.key)
        .padding(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 0))
      if signsOff {
        Toggle("\(step.title): confirmed", isOn: confirmed.contains(step.id))
          .onChange { isOn in
            if isOn {
              self.confirmed.insert(step.id)
            } else {
              self.confirmed.remove(step.id)
            }
          }
          .padding(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 0))
      }
    }
  }

  private func section(_ title: String, count: String) -> some View {
    HStack(spacing: 1) {
      Text(title, style: Style(attributes: [.bold]))
      Text(count, style: Style(attributes: [.dim]))
    }
  }
}
