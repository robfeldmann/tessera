import Tessera
import TesseraHarness
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

/// `deploy-dashboard`: one service's deploys, driven. The owner picks a deploy in the table,
/// reads its card, and promotes or rolls it back; the pods, the activity feed and the
/// service's config are the other three tabs.
///
/// Every tab keeps the same chrome: the menu bar strip over the content, the head row (the
/// breadcrumb, the region, the rollout's badge and Refresh), the tab strip, and the key
/// legend in the dock. The page is built only from Tessera's kinds, and one model holds
/// everything a control changes: the tab, the deploy, the folds of the pod tree, the
/// selected event, the config section, how far each card is scrolled and the state of the
/// rollout. The table holds all the deploys and scrolls them under its heads; the feed is
/// one list of every event, which scrolls the same way.
///
/// The page fits any height from 14 rows, a phone's screen with its keyboard up. The card
/// of Deploys and Pods, and the section of Config, sit in a scroll view, so a short page
/// cuts them; see ``PageFit`` for what gives way, in order, as the height shrinks. Under 80
/// columns the table or the tree takes the tab alone, and a row's card is a screen of its
/// own: Enter shows it, and on Deploys so does a tap on the row already chosen, with Back
/// on its head, and Esc or Back goes back to the row chosen before.
///
/// The keys, and the view that owns each:
///
/// - Tab and Shift-Tab move focus between the head's breadcrumb, the table and the
///   card's checks (Deploys). The table, the tree and the feed have focus first; on the
///   breadcrumb Left and Right move and Enter goes (the breadcrumb).
/// - Up, Down, Home and End, or `k`, `j`, `g` and `G`, move the current row of the table,
///   the tree and the lists; on Deploys the card beside the table follows. Right and Left
///   open and close the pod tree's parents.
/// - Under 80 columns Enter on a deploy shows its card as a screen of its own (the table),
///   Enter on a pod does (the program), and Esc goes back (the program).
/// - Page down and page up move the selection of the table, the feed and a tree cut off by
///   its height a view of rows, the rows scrolling as far. The wheel scrolls the rows of
///   the table, the tree and the feed and leaves the selection where it is.
/// - The wheel over a card (or Config's section) scrolls it a row, and while focus is in
///   the card the scroll keys page it (the scroll view). Shift-J and Shift-K scroll it a
///   view of rows less one, down and up, whatever has focus (the program); the View menu
///   lists them, as the legend does where it shows.
/// - `[` and `]` switch tabs (the tab strip); `p` promotes the canary, Shift-R rolls a live
///   or canary deploy back, `o` shows the deploy's logs, `r` refreshes, Shift-S restarts
///   the pod, `e` edits the config section (the buttons); under 80 columns, where the
///   card's buttons are off the page, the program declares `p`, Shift-R, `o` and Shift-S
///   itself, so the legend lists them. The card's Logs button names what a press shows
///   next: `Logs` over the checks, `Checks` over a log. Promote, Roll back and Restart
///   ask first in a confirm in the dock, which takes every key while it shows: `y`
///   confirms, Esc cancels, Left, Right, Tab and Shift-Tab move its highlight, Enter
///   presses the highlighted button, and no other key but Ctrl-C reaches the page (the
///   confirm).
/// - F10 opens the menu bar (the menu bar). On Config `1` to `5` pick the section, and `2`
///   pressed again on Environments opens its group, whose open menu takes ↑, ↓, Enter and
///   Esc and holds every other key (the nav).
/// - The program declares `q` to quit, Esc to cancel the Config edit, Shift-J and Shift-K
///   to scroll the card, and under 80 columns Esc to go back from a card, Enter to open a
///   pod, and `p`, Shift-R, `o` and Shift-S, each with `keyBinding`, so the legend lists
///   them and a listed key is a handled key; Shift-J and Shift-K share one label, so the
///   legend reads them as one entry, and are on only while the card's scroll view has rows
///   to scroll.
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
  static let minimum = TerminalSize(columns: 40, rows: 14)
  static let viewports: [Viewport] = [
    .desktop, .custom(TerminalSize(columns: 120, rows: 24)),
    .custom(TerminalSize(columns: 40, rows: 30)),
    .custom(TerminalSize(columns: 40, rows: 14)),
  ]
  static let fixtures: [DemoFixture<DashboardDemo>] = []

  /// The events the feed held before the demo started.
  static let baseEvents = FeedEvent.base.count

  var size = TerminalSize(columns: 80, rows: 24) {
    didSet { forgetRemadeCard(wasCompact: oldValue.columns < 80) }
  }
  var tab = "deploys" {
    // The new tab's scroll view reports its own rows to scroll; the same tab's has
    // nothing new to report. The new tab's table, tree or feed takes focus, also from the
    // head's breadcrumb, which every tab shows.
    didSet {
      if tab != oldValue {
        cardMaximum = 0
        focus = .rows
      }
    }
  }
  /// Which named view has focus: the tab's rows, the card's checks, else `nil`.
  var focus: DashboardFocus?
  var deploys = DashboardDeploy.all
  var selected = "v2.14.0"
  /// How far the canary of the newest deploy has been promoted.
  var canaryStep = 25
  /// The check the owner chose, which only ``chooseCheck(_:)`` writes; `nil` until one is
  /// chosen. A scroll never changes it.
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
  var selectedEvent: String?
  var configSection = "production"
  var editing = false
  var confirm: PendingChange?
  var openMenu: String?
  var refreshing = false
  var notice: String?
  /// The offset each tab's scroll view is asked for, by the tab's id: its binding's value.
  var scrolls: [String: Int] = [:]
  /// The furthest the shown tab's scroll view scrolls, as it last reported: 0, as an empty
  /// geometry reads, until it reports rows to scroll. A scroll view reports only a change
  /// from that 0, so the number goes to 0 whenever the view that reported it goes: on a
  /// change of tab, and when the narrow page shows its table or tree with no card.
  var cardMaximum = 0
  /// The tabs whose card shows as a screen of its own on the narrow page, from Enter or a
  /// tap on a row until Back or Esc. Each tab keeps its own through a tab change and a
  /// resize.
  var cardScreens: Set<String> = [] {
    didSet { forgetGoneCard() }
  }
  private var quitRequested = false

  var isFinished: Bool {
    quitRequested
  }

  init() {
    selectedEvent = eventID(at: 3)
  }

  private func forgetGoneCard() {
    if showsPageAlone {
      cardMaximum = 0
    }
  }

  /// A deploy's or a pod's card is one view beside its page and another as a screen, so a
  /// resize between the two widths leaves the number of the view that went.
  private func forgetRemadeCard(wasCompact: Bool) {
    if isCompact != wasCompact, tab == "deploys" || tab == "pods" {
      cardMaximum = 0
    }
    // Beside its page again the card is an aside, and the rows have the keys.
    if wasCompact, !isCompact, focus == .checks {
      focus = .rows
    }
  }

  func apply(_ event: InputEvent) {
    if case .resize(let size) = event {
      self.size = size
    }
  }

  func quit() {
    quitRequested = true
  }
}

// MARK: - Sizes

extension DashboardDemo {
  /// Whether the page is the narrow one: a row's card is a screen of its own and the head
  /// row splits. The wide page needs 80 columns for its head row.
  var isCompact: Bool {
    size.columns < 80
  }

  /// The width of the detail card beside the table: 34 columns from 80 to 99, so its
  /// buttons, `Roll back` and `Checks` with their keys, fit on one row, and 40 from 100;
  /// `nil` under 80 columns, where the card takes the page in the table's place.
  var cardWidth: Int? {
    isCompact ? nil : size.columns >= 100 ? 40 : 34
  }

  /// Whether the tab's card shows as a screen of its own in place of its table or tree.
  var showsCardScreen: Bool {
    isCompact && cardScreens.contains(tab)
  }

  /// Whether the tab's table or tree shows with no card: the narrow page before a row's
  /// card is asked for, where the program takes the card's keys.
  var showsPageAlone: Bool {
    isCompact && (tab == "deploys" || tab == "pods") && !cardScreens.contains(tab)
  }

  var fit: PageFit {
    PageFit(size: size, dockTaken: confirm != nil || notice != nil)
  }

  /// Whether Config keeps its blank rows: over the section's title and under it. They stay
  /// only while they cost the section none of its fact rows.
  var configPadded: Bool {
    fit.tabRows - 4 >= factRows(of: ConfigSection.section(configSection))
  }

  /// Whether Edit sits under the facts, a blank row between, as it does when the tab holds
  /// the nav, the title, the longest section's six facts and Edit with every blank row.
  /// Shorter, it moves up to the title's row, so the facts scroll under it and it stays in
  /// sight.
  var configEditBelow: Bool {
    let longest = ConfigSection.all.map { factRows(of: $0) }.max() ?? 0
    return fit.tabRows >= longest + 6
  }

  /// Whether the shown tab's scroll view is on screen and has rows to scroll. The table's
  /// or the tree's screen holds no scroll view, whatever the card last reported.
  var isCut: Bool {
    cardMaximum > 0 && tab != "activity" && !showsPageAlone
  }

  /// The rows of the deploy card, its border's two included: the change, the facts, a blank
  /// row, the four checks or log lines, a blank row and the buttons. ``deployCard`` is
  /// built of the same rows.
  var deployCardRows: Int {
    2 + 1 + facts(of: deploy).count + 1 + 4 + 1 + 1
  }

  /// The rows of the pod card, its border's two included: a pod's facts or a group's hint,
  /// a blank row and Restart.
  var podCardRows: Int {
    2 + (cursorPod.map { podFactItems(of: $0).count } ?? 1) + 2
  }

  /// The rows of Config's facts in sight, under the nav's row and the section's title: all
  /// of them while Edit sits under them.
  var configViewport: Int {
    configEditBelow
      ? factRows(of: ConfigSection.section(configSection))
      : max(fit.tabRows - (configPadded ? 4 : 2), 0)
  }

  var deploy: DashboardDeploy {
    deploys.first { $0.version == selected } ?? deploys[0]
  }

  /// The rows the scroll view of the tab `id` shows: a card's, its own height held to the
  /// tab's, the deploy card's the whole tab on the narrow page, where it is the screen; or
  /// Config's facts. A card's scroll view is inside its border, so it shows two rows fewer.
  func viewport(of id: String) -> Int {
    let border = 2
    switch id {
    case "deploys":
      return max(min(isCompact ? fit.tabRows : deployCardRows, fit.tabRows) - border, 0)
    case "pods": return max(min(podCardRows, fit.tabRows) - border, 0)
    default: return configViewport
    }
  }

  /// The rows `section`'s facts take at this width: the grid indents them two columns and
  /// leaves two between the longest key and the values, which wrap at spaces.
  func factRows(of section: ConfigSection) -> Int {
    let keys = section.facts.map(\.key.count).max() ?? 0
    let width = max(size.columns - 2 - keys - 2, 1)
    return section.facts.reduce(0) { rows, fact in
      var lines = 1
      var used = 0
      for word in fact.value.split(separator: " ") {
        if used == 0 {
          used = word.count
        } else if used + 1 + word.count <= width {
          used += 1 + word.count
        } else {
          lines += 1
          used = word.count
        }
      }
      return rows + lines
    }
  }
}

/// How the page fits its height: which of its rows give way, in order, as it shrinks.
///
/// Under 80 columns a table, a tree or a row's card takes the tab alone, and the legend
/// shows from 21 rows, as it did when the card stacked under the table. At 80 columns and
/// more the card sits beside the table: the three blank rows of the chrome go once the card
/// no longer fits whole, and the legend once the table would keep fewer than 5 rows. The
/// menu bar, the breadcrumb (which names the environment a change acts on) and the badge
/// with Refresh never go. A confirm or a notice takes the dock's two rows from the tab.
struct PageFit {
  var size: TerminalSize
  /// Whether a confirm or a notice holds the dock.
  var dockTaken: Bool

  var isCompact: Bool {
    size.columns < 80
  }

  /// Whether the wide page keeps its blank rows: under the head, under the tabs and under
  /// the tab's view. They go first, once the card of Deploys no longer fits whole.
  var isAiry: Bool {
    !isCompact && size.rows >= 24
  }

  /// Whether the dock shows the legend: narrow, from 21 rows; wide, while the table keeps
  /// 5 rows with it.
  var showsLegend: Bool {
    isCompact ? size.rows >= 21 : size.rows >= 14
  }

  /// The rows of chrome over the tab's view: the menu bar strip, the head and the tabs.
  var chromeRows: Int {
    isCompact ? 6 : (isAiry ? 7 : 5)
  }

  var dockRows: Int {
    dockTaken || showsLegend ? 2 : 0
  }

  /// The rows the tab's view gets.
  var tabRows: Int {
    max(size.rows - chromeRows - (isAiry ? 1 : 0) - dockRows, 0)
  }
}

// MARK: - The feed

extension DashboardDemo {
  var feedTotal: Int {
    Self.baseEvents + news.count
  }

  /// Every event of the feed, the newest first, each with its id.
  var feedEvents: [(id: String, event: FeedEvent)] {
    (0..<feedTotal).map { (eventID(at: $0), event(at: $0)) }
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

  /// Puts an event at the top of the feed; the selection stays on the event it was on.
  func record(
    _ icon: IconName, _ tone: Tone, _ title: String, _ detail: String, deploy: String?
  ) {
    news.insert(
      FeedEvent(
        icon: icon, tone: tone, title: title, detail: detail,
        time: "14:\(20 + news.count + 1)", deploy: deploy),
      at: 0)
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

  /// Shows the tab's card as a screen of its own, from its top.
  func showCard() {
    act {
      cardScreens.insert(tab)
      scrolls[tab] = 0
    }
  }

  /// Leaves the card's screen for the table or the tree, on the row chosen before.
  func back() {
    act {
      cardScreens.remove(tab)
      focus = .rows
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

  /// Scrolls the tab's scroll view a view of rows less one, down or up, from the offset it
  /// draws and held to what its content reaches. A scroll leaves the notice where it is:
  /// it changes what shows, not the deploy.
  func page(down: Bool) {
    guard isCut else {
      return
    }
    let step = max(viewport(of: tab) - 1, 1)
    let drawn = min(scrolls[tab, default: 0], cardMaximum)
    scrolls[tab] = min(max(drawn + (down ? step : -step), 0), cardMaximum)
  }

  /// Shows the logs of the whole deploy, or of one check; the same press again shows the
  /// checks.
  func openLogs(of check: String? = nil) {
    act {
      logs = logs == nil || check != nil ? (check ?? "deploy") : nil
      // The checks went for the log, and on the card's own screen took the focus along.
      if logs == nil, showsCardScreen {
        focus = .checks
      }
    }
  }

  func selectEvent(_ id: String) {
    act { selectedEvent = id }
  }

  /// Opens the deploy of an event on the Deploys tab; on the narrow page, its card.
  func openDeploy(of eventID: String) {
    guard let index = eventIndex(eventID), let version = event(at: index).deploy else {
      return
    }
    act {
      selectedEvent = eventID
      tab = "deploys"
      if isCompact {
        cardScreens.insert("deploys")
      }
      selected = version
      checkSelection = nil
      logs = nil
      confirm = nil
    }
  }

  func chooseSection(_ id: String) {
    act {
      configSection = id
      editing = false
      scrolls["config"] = 0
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
  /// with every other key, and a press on the menu bar is a press outside it, which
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
    case "scroll-down": page(down: true)
    case "scroll-up": page(down: false)
    case "switch-service": say("Switching service is not part of this demo")
    case "open-browser": say("Opening the browser is not part of this demo")
    case "keys":
      say(
        fit.showsLegend
          ? "The legend in the dock shows the keys in force"
          : "Each menu lists its keys: F10")
    case "about": say("Deploy dashboard, a Tessera demo")
    default: break
    }
  }

  func chooseCrumb(_ id: BreadcrumbID) {
    switch id {
    case .string("vale"): say("The services list is not part of this demo")
    case .string("service"): say("The service's environments are not part of this demo")
    default: break
    }
    // A crumb is a step aside: the keys go back to what the page is about.
    focus = showsCardScreen && tab == "deploys" ? .checks : .rows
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

  /// The cursor comes to `row`, and a question about the pod it left closes. A group has no
  /// card of its own to show, so on a group the narrow page goes back to the tree.
  func moveCursor(to row: String) {
    act {
      podCursor = row
      confirm = nil
      if cursorPod == nil {
        cardScreens.remove("pods")
      }
    }
  }

  func askRestart() {
    guard let pod = cursorPod else {
      return
    }
    act { confirm = .restart(pod: pod) }
  }

  /// The facts the pod card lists.
  func podFactItems(of pod: String) -> [KeyValueItem] {
    let home = home(of: pod)
    return [
      KeyValueItem("image", Pods.image(of: pod)),
      KeyValueItem("status", "ready", icon: .enabled, tone: .success),
      KeyValueItem("node", home?.node ?? ""),
      KeyValueItem("zone", home?.zone ?? ""),
      KeyValueItem("age", replaced.contains(pod) ? "just now" : "26m"),
      KeyValueItem("restarts", "\(Pods.restarted[pod, default: 0])"),
      KeyValueItem("cpu", "310m of 1"),
      KeyValueItem("memory", "612 MiB of 1 GiB"),
    ]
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

  /// Shows the deploy's logs on the Deploys tab, from wherever the owner is; on the
  /// narrow page, on the card's screen. The same press again shows the checks, while the
  /// card is in sight.
  func showLogs() {
    act {
      let unseen = isCompact && !cardScreens.contains("deploys")
      tab = "deploys"
      confirm = nil
      if isCompact {
        cardScreens.insert("deploys")
      }
      logs = logs == nil || unseen ? "deploy" : nil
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
    record(.revert, .error, "Rolled back", version, deploy: version)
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
