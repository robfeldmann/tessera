import Tessera
import TesseraHarness
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

/// `deploy-dashboard`: one service's deploys, driven. The owner picks a deploy in the table,
/// reads its card, and promotes or rolls it back; the pods, the activity feed and the
/// service's config are the other three tabs.
///
/// Every tab keeps the same chrome: the menubar strip over the content, the head row (the
/// breadcrumb, the region, the rollout's badge and Refresh), the tab strip, and the key
/// legend in the dock. The page is built only from Tessera's kinds, and one model holds
/// everything a control changes: the tab, the deploy and its page, the folds of the pod
/// tree, the feed's page, the config section and the state of the rollout.
///
/// The keys, and the view that owns each:
///
/// - Tab and Shift-Tab move focus between the table and the card's checks (Deploys).
/// - Up, Down, Home and End, or `k`, `j`, `g` and `G`, move the current row of the table,
///   the tree and the lists; on Deploys the card follows. Right and Left open and close the pod tree's parents.
/// - Page down and page up turn the page of Deploys and Activity: the table moves to its
///   last row first, then the program turns the page.
/// - `[` and `]` switch tabs (the tab strip); `p` promotes the canary, Shift-R rolls a live
///   or canary deploy back, `l` shows the deploy's logs, `r` refreshes, Shift-S restarts
///   the pod, `e` edits the config section (the buttons). Promote, Roll back and Restart
///   ask first in a confirm in the dock, which takes every key while it shows: `y`
///   confirms, Esc cancels, Left, Right, Tab and Shift-Tab move its highlight, Enter
///   presses the highlighted button, and no other key but Ctrl-C reaches the page (the
///   confirm).
/// - F10 opens the menubar (the menubar). On Config `1` to `5` pick the section, and `2`
///   pressed again on Environments opens its group, whose open menu takes ↑, ↓, Enter and
///   Esc and holds every other key (the nav).
/// - The program declares `q` to quit and Esc to leave editing, each with `keyBinding` on
///   the page, so the legend lists them and a listed key is a handled key.
///   `q` is off while the Config editor shows, so its edit is not lost by a stray key; Esc
///   is on only while the editor shows.
///
/// On Pods the program owns the tree's cursor, so the card shows the row the bar is on: a
/// pod's facts, or on a group row (a zone or a node) the group's name over a hint, with
/// Restart disabled. A restart replaces the pod by a new one on the same node, and the
/// cursor moves to it in the same update; a question about a pod closes when the cursor
/// moves.
///
/// There is no clock, so a refresh shows its spinner until the next thing the owner does
/// and then lands in the feed.
@MainActor
final class DashboardDemo: @MainActor Demo {
  /// A change waiting for the owner's yes in the dock, with what it asked about: the
  /// version of a deploy, or the name of a pod. The yes acts on that and on nothing else.
  enum PendingChange: Equatable {
    case promote(version: String)
    case restart(pod: String)
    case rollBack(version: String)
  }

  static let name = "deploy-dashboard"
  static let minimum = TerminalSize(columns: 40, rows: 30)
  static let viewports: [Viewport] = [
    .desktop, .custom(TerminalSize(columns: 120, rows: 24)),
    .custom(TerminalSize(columns: 40, rows: 30)),
  ]
  static let fixtures: [DemoFixture<DashboardDemo>] = []

  /// The events the feed held before the demo started.
  static let baseEvents = FeedEvent.base.count

  var size = TerminalSize(columns: 80, rows: 24)
  var tab = "deploys"
  var deploys = DashboardDeploy.all
  var selected = "v2.14.0"
  var page = 1
  /// How far the canary of the newest deploy has been promoted.
  var canaryStep = 25
  var checkSelection: String?
  /// What the card's logs show: `deploy`, or a check's name; `nil` while the card shows the
  /// checks.
  var logs: String?
  var folds = Pods.initiallyOpen
  /// The pods under each node, by the node's id: a restart replaces one.
  var pods = Pods.initialPods
  /// The row of the pod tree the cursor is on, which the card shows; a pod or a group.
  var podCursor = Pods.shown
  /// The pods a restart made, by name.
  var replaced: Set<String> = []
  var replacements = 0
  var news: [FeedEvent] = []
  var feedPage = 1
  var selectedEvent: String?
  var configSection = "production"
  var editing = false
  var confirm: PendingChange?
  var openMenu: String?
  var refreshing = false
  var notice: String?
  private var quitRequested = false

  var isFinished: Bool {
    quitRequested
  }

  init() {
    selectedEvent = eventID(at: 3)
  }

  func apply(_ event: InputEvent) {
    switch event {
    case .resize(let size):
      self.size = size
      // The page the selection is on follows the new page size.
      page = Self.page(
        of: deploys.firstIndex { $0.version == selected } ?? 0, size: deployRows)
      if let index = eventIndex(selectedEvent) {
        feedPage = Self.page(of: index, size: feedRows)
      }
    case .key(let key) where key.kind != .release:
      apply(key)
    default:
      break
    }
  }

  private func apply(_ key: Key) {
    guard key.modifiers.isEmpty else {
      return
    }
    switch key.code {
    case .pageDown: turnPage(1)
    case .pageUp: turnPage(-1)
    default: break
    }
  }

  func quit() {
    quitRequested = true
  }
}

// MARK: - Sizes

extension DashboardDemo {
  /// Whether the page is the narrow one: the card stacks under the table and the head row
  /// splits. The wide page needs 80 columns for its head row and 24 rows; the narrow one
  /// needs 30 rows.
  var isCompact: Bool {
    size.columns < 80
  }

  /// The width of the detail card beside the table.
  var cardWidth: Int {
    size.columns >= 100 ? 40 : 32
  }

  /// The rows of the table a page holds: what the screen has left under the table's chrome.
  var deployRows: Int {
    max(size.rows - (isCompact ? 24 : 14), 1)
  }

  /// The rows of the feed a page holds.
  var feedRows: Int {
    max(size.rows - (isCompact ? 10 : 12), 1)
  }

  var deployPages: Int {
    (deploys.count + deployRows - 1) / deployRows
  }

  var feedPages: Int {
    (feedTotal + feedRows - 1) / feedRows
  }

  /// The deploys on the current page.
  var pageDeploys: ArraySlice<DashboardDeploy> {
    let start = min((page - 1) * deployRows, deploys.count)
    return deploys[start..<min(start + deployRows, deploys.count)]
  }

  var deploy: DashboardDeploy {
    deploys.first { $0.version == selected } ?? deploys[0]
  }

  /// The page an item at `index` is on.
  static func page(of index: Int, size: Int) -> Int {
    index / max(size, 1) + 1
  }
}

// MARK: - The feed

extension DashboardDemo {
  var feedTotal: Int {
    Self.baseEvents + news.count
  }

  /// The events on the feed's current page, each with its id.
  var pageEvents: [(id: String, event: FeedEvent)] {
    let start = min((feedPage - 1) * feedRows, feedTotal)
    return (start..<min(start + feedRows, feedTotal)).map {
      (eventID(at: $0), event(at: $0))
    }
  }

  /// The id of the event at `index` from the newest: its serial, which stays as newer
  /// events arrive.
  func eventID(at index: Int) -> String {
    "ev\(feedTotal - index)"
  }

  func eventIndex(_ id: String?) -> Int? {
    guard let id, id.hasPrefix("ev"), let serial = Int(id.dropFirst(2)) else {
      return nil
    }
    return feedTotal - serial
  }

  func event(at index: Int) -> FeedEvent {
    index < news.count ? news[index] : FeedEvent.base[index - news.count]
  }

  /// Puts an event at the top of the feed; the page and the selection stay on what they
  /// showed.
  func record(
    _ icon: IconName, _ tone: Tone, _ title: String, _ detail: String, deploy: String?
  ) {
    let selection = selectedEvent
    news.insert(
      FeedEvent(
        icon: icon, tone: tone, title: title, detail: detail,
        time: "14:\(20 + news.count + 1)", deploy: deploy),
      at: 0)
    selectedEvent = selection
    if let index = eventIndex(selection) {
      feedPage = Self.page(of: index, size: feedRows)
    }
  }
}

// MARK: - Actions

extension DashboardDemo {
  /// The pod the cursor is on, `nil` on a group row.
  var cursorPod: String? {
    pods.values.contains { $0.contains(podCursor) } ? podCursor : nil
  }

  /// Whether the Config editor is open and on screen: the keys that would lose or close its
  /// edit belong to it only then.
  var editorShows: Bool {
    editing && tab == "config"
  }

  /// Runs `change` as something the owner did: a refresh in flight lands first, and the
  /// last notice goes.
  func act(_ change: () -> Void) {
    if refreshing {
      refreshing = false
      record(.check, .success, "Refreshed", "checkout-api in production", deploy: nil)
    }
    notice = nil
    change()
  }

  func chooseTab(_ id: String) {
    act {
      tab = id
      confirm = nil
    }
  }

  func chooseDeploy(_ version: String) {
    act {
      selected = version
      checkSelection = nil
      logs = nil
      confirm = nil
    }
  }

  /// Whether the deploy `version` can be promoted: it is the canary.
  func canPromote(_ version: String) -> Bool {
    deploys.first { $0.version == version }?.state == .canary
  }

  /// Whether the deploy `version` can be rolled back: it is live or the canary.
  func canRollBack(_ version: String) -> Bool {
    let state = deploys.first { $0.version == version }?.state
    return state == .canary || state == .live
  }

  func chooseCheck(_ id: String) {
    act { checkSelection = id }
  }

  /// Shows the logs of the whole deploy, or of one check; the same press again shows the
  /// checks.
  func openLogs(of check: String? = nil) {
    act { logs = logs == nil || check != nil ? (check ?? "deploy") : nil }
  }

  func turnTo(_ newPage: Int) {
    switch tab {
    case "deploys":
      let target = min(max(newPage, 1), deployPages)
      act {
        page = target
        if let first = pageDeploys.first {
          selected = first.version
          checkSelection = nil
          logs = nil
          confirm = nil
        }
      }
    case "activity":
      let target = min(max(newPage, 1), feedPages)
      act {
        feedPage = target
        if let first = pageEvents.first {
          selectedEvent = first.id
        }
      }
    default:
      break
    }
  }

  func turnPage(_ delta: Int) {
    switch tab {
    case "deploys": turnTo(page + delta)
    case "activity": turnTo(feedPage + delta)
    default: break
    }
  }

  func selectEvent(_ id: String) {
    act { selectedEvent = id }
  }

  /// Opens the deploy of an event on the Deploys tab.
  func openDeploy(of eventID: String) {
    guard let index = eventIndex(eventID), let version = event(at: index).deploy else {
      return
    }
    act {
      selectedEvent = eventID
      tab = "deploys"
      selected = version
      page = Self.page(
        of: deploys.firstIndex { $0.version == version } ?? 0, size: deployRows)
      checkSelection = nil
      logs = nil
      confirm = nil
    }
  }

  func chooseSection(_ id: String) {
    act {
      configSection = id
      editing = false
    }
  }

  func toggle(fold id: String, collapsed: Bool) {
    act {
      if collapsed {
        folds.remove(id)
      } else {
        folds.insert(id)
      }
    }
  }

  /// A notice would take room from the legend that lists an open menu's keys, so it
  /// closes when a menu opens. No menu opens while a confirm shows: the confirm takes F10
  /// with every other key, and a press on the menubar is a press outside it, which
  /// cancels it and reaches nothing.
  func setMenu(_ id: String, isOpen: Bool) {
    openMenu = isOpen ? id : nil
    if isOpen {
      notice = nil
    }
  }

  func runMenuAction(_ id: String) {
    openMenu = nil
    switch id {
    case "promote": askPromote()
    case "roll-back": askRollBack()
    case "logs": showLogs()
    case "refresh": refresh()
    case "view-deploys": chooseTab("deploys")
    case "view-pods": chooseTab("pods")
    case "view-activity": chooseTab("activity")
    case "view-config": chooseTab("config")
    case "switch-service": say("Switching service is not part of this demo")
    case "open-browser": say("Opening the browser is not part of this demo")
    case "keys": say("The legend in the dock shows the keys in force")
    case "about": say("Deploy dashboard, a Tessera demo")
    default: break
    }
  }

  func chooseCrumb(_ id: BreadcrumbID) {
    switch id {
    case .string("acme"): say("The services list is not part of this demo")
    case .string("service"): say("The service's environments are not part of this demo")
    default: break
    }
  }

  func say(_ words: String) {
    act {
      confirm = nil
      notice = words
    }
  }

  func refresh() {
    if refreshing {
      return
    }
    notice = nil
    refreshing = true
  }

  func askPromote() {
    act {
      tab = "deploys"
      confirm = .promote(version: selected)
    }
  }

  func askRollBack() {
    act {
      tab = "deploys"
      confirm = .rollBack(version: selected)
    }
  }

  /// The cursor comes to `row`, and a question about the pod it left closes.
  func moveCursor(to row: String) {
    act {
      podCursor = row
      confirm = nil
    }
  }

  func askRestart() {
    guard let pod = cursorPod else {
      return
    }
    act { confirm = .restart(pod: pod) }
  }

  /// The node and zone a pod is on.
  func home(of pod: String) -> (node: String, zone: String)? {
    guard let node = node(of: pod) else {
      return nil
    }
    return (node, Pods.zone(of: node) ?? "")
  }

  /// The node a pod is on, found in the order the tree draws its nodes.
  private func node(of pod: String) -> String? {
    Pods.zones.lazy.flatMap(\.nodes).first { pods[$0.id]?.contains(pod) == true }?.id
  }

  /// Shows the deploy's logs on the Deploys tab, from wherever the owner is.
  func showLogs() {
    act {
      tab = "deploys"
      confirm = nil
      logs = logs == nil ? "deploy" : nil
    }
  }

  func toggleEditing() {
    act {
      if editing {
        record(
          .info, .info, "Config changed", ConfigSection.section(configSection).title,
          deploy: nil)
      }
      editing.toggle()
    }
  }

  /// Closes one layer: the confirm, then the editor.
  func cancel() {
    if confirm != nil {
      act { confirm = nil }
    } else if editing {
      act { editing = false }
    }
  }

  func accept() {
    guard let pending = confirm else {
      return
    }
    act {
      confirm = nil
      switch pending {
      case .promote(let version) where canPromote(version): promote(version)
      case .rollBack(let version) where canRollBack(version): rollBack(version)
      case .restart(let pod): restart(pod)
      default: notice = "That change no longer applies"
      }
    }
  }

  private func promote(_ version: String) {
    guard let index = deploys.firstIndex(where: { $0.version == version }) else {
      return
    }
    if canaryStep < 50 {
      canaryStep = 50
      record(.rocket, .accent, "Canary at 50%", version, deploy: version)
      return
    }
    for other in deploys.indices where deploys[other].state == .live {
      deploys[other].state = .replaced
    }
    deploys[index].state = .live
    deploys[index].checks[3].result = .passed
    record(.check, .success, "Deploy finished", version, deploy: version)
  }

  private func rollBack(_ version: String) {
    guard let index = deploys.firstIndex(where: { $0.version == version }) else {
      return
    }
    let wasLive = deploys[index].state == .live
    deploys[index].state = .reverted
    if wasLive,
      let older = deploys.indices.dropFirst(index + 1).first(where: {
        deploys[$0].state == .replaced
      })
    {
      deploys[older].state = .live
    }
    record(.history, .error, "Rolled back", version, deploy: version)
  }

  /// Replaces the pod by a new one of its replica set on the same node, and states the new
  /// pod as the cursor's row when the cursor was on the old one, so the card never names a
  /// pod that is gone.
  private func restart(_ pod: String) {
    guard let node = node(of: pod),
      let index = pods[node]?.firstIndex(of: pod)
    else {
      notice = "That change no longer applies"
      return
    }
    let successor = "checkout-\(pod.dropFirst(9).prefix(4))-\(Pods.spare(replacements))"
    replacements += 1
    pods[node]?[index] = successor
    replaced.insert(successor)
    if podCursor == pod {
      podCursor = successor
    }
    record(.repeat, .warning, "Pod restarted", pod, deploy: nil)
  }
}
