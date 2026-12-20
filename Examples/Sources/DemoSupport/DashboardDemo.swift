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
/// everything a control changes: the tab, the deploy, the folds of the pod tree, the
/// selected event, the config section, how far each card is scrolled and the state of the
/// rollout. The table holds all the deploys and scrolls them under its heads; the feed is
/// one list of every event, which scrolls the same way.
///
/// The page fits any height from 14 rows, a phone's screen with its keyboard up. The card
/// of Deploys and Pods, and the section of Config, sit in a scroll view, so a short page
/// cuts them and a part of them peeks under the table or the tree; see ``PageFit`` for
/// what gives way, in order, as the height shrinks.
///
/// The keys, and the view that owns each:
///
/// - Tab and Shift-Tab move focus between the table and the card's checks (Deploys).
/// - Up, Down, Home and End, or `k`, `j`, `g` and `G`, move the current row of the table,
///   the tree and the lists; on Deploys the card follows. Right and Left open and close the
///   pod tree's parents.
/// - Page down and page up move the selection of the table and the feed a view of rows, the
///   rows scrolling as far. The wheel scrolls the rows of the table and the feed and leaves
///   the selection where it is.
/// - The wheel over a card (or Config's section) scrolls it a row, and Shift-J and Shift-K
///   scroll it a view of rows less one, down and up, whatever has focus (the program); the
///   View menu lists them, as the legend does where it shows. The card's checks take focus
///   and a tap only while a row of them is in sight, so Tab never leaves the focus on a row
///   the card has scrolled away. A scroll never changes the chosen check: while it is out
///   of sight the list shows the nearest check in sight selected, and scrolling back shows
///   the chosen one again. Up and Down on the checks, a resize and a confirm or notice
///   that shrinks the card scroll it to keep the chosen check in sight.
/// - `[` and `]` switch tabs (the tab strip); `p` promotes the canary, Shift-R rolls a live
///   or canary deploy back, `l` shows the deploy's logs, `r` refreshes, Shift-S restarts
///   the pod, `e` edits the config section (the buttons). The card's Logs button names
///   what a press shows next: `Logs` over the checks, `Checks` over a log. Promote, Roll
///   back and Restart
///   ask first in a confirm in the dock, which takes every key while it shows: `y`
///   confirms, Esc cancels, Left, Right, Tab and Shift-Tab move its highlight, Enter
///   presses the highlighted button, and no other key but Ctrl-C reaches the page (the
///   confirm).
/// - F10 opens the menubar (the menubar). On Config `1` to `5` pick the section, and `2`
///   pressed again on Environments opens its group, whose open menu takes ↑, ↓, Enter and
///   Esc and holds every other key (the nav).
/// - The program declares `q` to quit, Esc to leave editing and Shift-J and Shift-K to
///   scroll the card, each with `keyBinding`, so the legend lists them and a listed key is
///   a handled key; Shift-J and Shift-K share one label, so the legend reads them as one
///   entry, and are on only while the card is cut.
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

  var size = TerminalSize(columns: 80, rows: 24)
  var tab = "deploys"
  var deploys = DashboardDeploy.all
  var selected = "v2.14.0"
  /// How far the canary of the newest deploy has been promoted.
  var canaryStep = 25
  /// The check the owner chose, which only ``chooseCheck(_:)`` writes; `nil` until one is
  /// chosen. The list shows ``shownCheck``.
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
  /// How many rows each tab's scroll view is scrolled, by the tab's id.
  var scrolls: [String: Int] = [:]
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
      // On a phone a resize is the keyboard coming up: the check in sight stays in sight.
      let keepCheck = chosenCheckInSight
      self.size = size
      revealCursor()
      if keepCheck {
        revealCheck()
      }
    case .mouse(let mouse):
      // A wheel no view took, over the tab's scroll view: the table and the lists take
      // their own.
      let rows =
        switch mouse.kind {
        case .scroll(.down): 1
        case .scroll(.up): -1
        default: 0
        }
      if rows != 0, tab == "pods", treeFrame.contains(mouse.position) {
        scrolls["tree"] = max(treeScroll + rows, 0)
        scrolls["tree"] = treeScroll
      } else if rows != 0, scrolls(tab), scrollFrame.contains(mouse.position) {
        scroll(by: rows)
      }
    default:
      break
    }
  }

  func quit() {
    quitRequested = true
  }
}

// MARK: - Sizes

extension DashboardDemo {
  /// Whether the page is the narrow one: the card stacks under the table and the head row
  /// splits. The wide page needs 80 columns for its head row.
  var isCompact: Bool {
    size.columns < 80
  }

  /// The width of the detail card beside the table: 34 columns from 80 to 99, so its
  /// buttons, `Roll back` and `Checks` with their keys, fit on one row, and 40 from 100.
  /// Under 80 columns the card stacks under the table at the page's full width.
  var cardWidth: Int {
    size.columns >= 100 ? 40 : 34
  }

  var fit: PageFit {
    PageFit(size: size, dockTaken: confirm != nil || notice != nil)
  }

  /// The lines the deploys table takes, its heads and the rows in view: beside the card,
  /// the height of the tab; over it, the rows ``PageFit`` leaves the table. A column gives
  /// a view at least its content's height, so the table holds all the deploys and scrolls
  /// them in this many lines.
  var deployLines: Int {
    isCompact
      ? fit.split(fit.tabRows - 2, card: deployCardRows).main + 2 : fit.tabRows
  }

  /// The rows the deploy card's scroll view shows: under the table, what ``PageFit``
  /// leaves it; beside the table, the height of the tab.
  var deployCardViewport: Int {
    isCompact ? fit.split(fit.tabRows - 2, card: deployCardRows).card : fit.tabRows
  }

  /// The rows of the deploy card, its border's two included: the change while it is
  /// beside the table, the facts, a blank row, the four checks or log lines, a blank row
  /// beside the table, and the buttons. ``deployCard`` is built of the same rows.
  var deployCardRows: Int {
    2 + (isCompact ? 0 : 1) + facts(of: deploy).count + 1 + 4 + (isCompact ? 0 : 1) + 1
  }

  /// The first row of the checks in the deploy card's content.
  var checksTop: Int {
    1 + (isCompact ? 0 : 1) + facts(of: deploy).count + 1
  }

  /// The rows of the pod card, its border's two included: a pod's facts or a group's hint,
  /// a blank row and Restart.
  var podCardRows: Int {
    2 + (cursorPod.map { podFactItems(of: $0).count } ?? 1) + 2
  }

  /// The rows the pod card's scroll view shows: under the tree, what the tree's rows in
  /// sight and the blank row leave it, so a tree folded shorter than ``PageFit`` gives it
  /// lets the card move up; beside the tree, the card's height, held to the tab's.
  var podCardViewport: Int {
    isCompact
      ? min(podCardRows, max(fit.tabRows - (fit.hasGap ? 1 : 0) - treeShown, 0))
      : min(podCardRows, fit.tabRows)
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

  /// The rows of Config's facts in sight, under the nav's row and the section's title: all
  /// of them while Edit sits under them.
  var configViewport: Int {
    configEditBelow
      ? factRows(of: ConfigSection.section(configSection))
      : max(fit.tabRows - (configPadded ? 4 : 2), 0)
  }

  /// Whether the scroll view of the tab shows less than all it holds.
  var isCut: Bool {
    scrolls(tab) && contentRows(of: tab) > viewport(of: tab)
  }

  /// Where the tab's scroll view is on the screen, for the wheel: the row the tab's view
  /// starts on is the chrome's last row plus one, and a card stacks under the view over it
  /// and the blank row, or sits at the page's right edge.
  var scrollFrame: Rect {
    let top = fit.chromeRows
    let columns = size.columns
    func card(main: Int) -> Rect {
      isCompact
        ? Rect(
          origin: TerminalPosition(column: 0, row: top + main + (fit.hasGap ? 1 : 0)),
          size: TerminalSize(columns: columns, rows: viewport(of: tab)))
        : Rect(
          origin: TerminalPosition(column: columns - cardWidth, row: top),
          size: TerminalSize(columns: cardWidth, rows: viewport(of: tab)))
    }
    switch tab {
    case "deploys": return card(main: deployLines)
    case "pods": return card(main: treeShown)
    default:
      return Rect(
        origin: TerminalPosition(column: 0, row: top + (configPadded ? 4 : 2)),
        size: TerminalSize(columns: columns, rows: configViewport))
    }
  }

  /// The ids of the pod tree's rows, in the order it draws them: a zone, then while it is
  /// open its nodes, each followed while it is open by its pods.
  var treeRows: [String] {
    Pods.zones.flatMap { zone -> [String] in
      guard folds.contains(zone.id) else {
        return [zone.id]
      }
      return [zone.id]
        + zone.nodes.flatMap { node -> [String] in
          folds.contains(node.id) ? [node.id] + (pods[node.id] ?? []) : [node.id]
        }
    }
  }

  /// The rows of the pod tree in sight: over the card, what ``PageFit`` leaves it; beside
  /// the card, the tab's.
  var treeViewport: Int {
    isCompact ? fit.split(fit.tabRows, card: podCardRows).main : fit.tabRows
  }

  /// The rows the pod tree takes on screen: its viewport, or fewer while its open rows
  /// are fewer.
  var treeShown: Int {
    min(treeViewport, treeRows.count)
  }

  /// The rows the pod tree is scrolled, held to what it reaches. The tree never scrolls
  /// itself, so the program scrolls it in a scroll view.
  var treeScroll: Int {
    min(scrolls["tree", default: 0], max(treeRows.count - treeViewport, 0))
  }

  /// Where the pod tree is on the screen, for the wheel.
  var treeFrame: Rect {
    Rect(
      origin: TerminalPosition(column: 0, row: fit.chromeRows),
      size: TerminalSize(
        columns: isCompact ? size.columns : size.columns - cardWidth - 2,
        rows: treeShown))
  }

  var deploy: DashboardDeploy {
    deploys.first { $0.version == selected } ?? deploys[0]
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

  /// The rows the scroll view of the tab `id` shows.
  func viewport(of id: String) -> Int {
    switch id {
    case "deploys": deployCardViewport
    case "pods": podCardViewport
    default: configViewport
    }
  }

  /// Whether the tab `id` has a scroll view: Activity's feed scrolls itself.
  func scrolls(_ id: String) -> Bool {
    id != "activity"
  }

  /// The rows the scroll view of the tab `id` holds: a card's rows as it is built, or
  /// Config's facts.
  func contentRows(of id: String) -> Int {
    switch id {
    case "deploys": deployCardRows
    case "pods": podCardRows
    default: factRows(of: ConfigSection.section(configSection))
    }
  }

  /// The rows the scroll view of the tab `id` is scrolled, held to what its content
  /// reaches.
  func scroll(of id: String) -> Int {
    min(scrolls[id, default: 0], max(contentRows(of: id) - viewport(of: id), 0))
  }

  /// Whether `row` of the tab's scroll view is in sight. A control the view has scrolled
  /// away is inert, so Tab never puts the focus where it cannot be seen; the program
  /// takes its key in its place.
  func inSight(_ row: Int, of id: String) -> Bool {
    let shown = row - scroll(of: id)
    return shown >= 0 && shown < viewport(of: id)
  }
}

/// How the page fits its height: which of its rows give way, in order, as it shrinks.
///
/// At 40 columns the table and the card stack, and as the height shrinks: the table keeps
/// 7 rows while the card shows whole, then gives up its rows to 5 while the card stays
/// whole; the card is cut to 5 rows (its head and every fact); the legend and the blank
/// row over the card go together; the card is cut to 2 rows, its head with Promote and
/// its first fact; the table gives up its rows to 3. The menubar, the breadcrumb (which
/// names the environment a change acts on) and the badge with Refresh never go. At 80
/// columns and more the card sits beside the table: the three blank rows of the chrome go
/// once the card no longer fits whole, and the legend once the table would keep fewer
/// than 5 rows. A confirm or a notice takes the dock's two rows from the tab.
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

  /// Whether the dock shows the legend. It goes when the tab would keep fewer rows than
  /// the table's 5 and the card's head and facts (wide: the table's 5) without it.
  var showsLegend: Bool {
    isCompact ? size.rows >= 21 : size.rows >= 14
  }

  /// Whether a blank row parts the card from the table over it: with the legend.
  var hasGap: Bool {
    isCompact && showsLegend
  }

  /// The rows of chrome over the tab's view: the menubar strip, the head and the tabs.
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

  /// How the stacked page parts `rows` between the view over the card and a card of
  /// `card` rows, the blank row between them taken first: 3 rows over a peek of 2, the
  /// view up to 5, the card up to 5, the card whole, then the view takes the rest.
  func split(_ rows: Int, card: Int) -> (main: Int, card: Int) {
    var left = max(rows - (hasGap ? 1 : 0), 0)
    func take(_ wanted: Int) -> Int {
      let taken = min(max(wanted, 0), left)
      left -= taken
      return taken
    }
    var main = take(3)
    var shown = take(min(2, card))
    main += take(2)
    shown += take(min(5, card) - shown)
    shown += take(card - shown)
    return (main + left, shown)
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

  /// Whether a row of the card's checks is in sight: the checks take focus and a tap only
  /// then, so Tab never puts the focus on a row the card has scrolled away.
  var checksInSight: Bool {
    deploy.checks.indices.contains { inSight(checksTop + $0, of: "deploys") }
  }

  /// The index of the chosen check, `nil` until one is chosen.
  var chosenCheck: Int? {
    checkSelection.flatMap { Int($0.dropFirst(5)) }
  }

  /// Whether the card shows its checks and the chosen one is on a row in sight.
  var chosenCheckInSight: Bool {
    guard logs == nil, let index = chosenCheck else {
      return false
    }
    return inSight(checksTop + index, of: "deploys")
  }

  /// The check the list shows selected: the chosen check while it is in sight, else the
  /// check in sight nearest it, so the focus and Up and Down start from a row on screen
  /// and scrolling back shows the chosen check again. `nil` until a check is chosen.
  var shownCheck: String? {
    guard let chosen = chosenCheck, !chosenCheckInSight else {
      return checkSelection
    }
    let shown = deploy.checks.indices.filter { inSight(checksTop + $0, of: "deploys") }
    let nearest = shown.min { abs($0 - chosen) < abs($1 - chosen) }
    return nearest.map { "check\($0)" } ?? checkSelection
  }

  /// Runs `change` as something the owner did: a refresh in flight lands first, and the
  /// last notice goes.
  func act(_ change: () -> Void) {
    if refreshing {
      refreshing = false
      record(.check, .success, "Refreshed", "checkout-api in production", deploy: nil)
    }
    let keepCheck = chosenCheckInSight
    notice = nil
    change()
    // A confirm or a notice takes the dock's rows from the tab: the tree's cursor, and the
    // chosen check if it was in sight, stay in sight.
    revealCursor()
    if keepCheck {
      revealCheck()
    }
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

  /// Selects a check and scrolls the card the fewest rows that bring it into sight.
  func chooseCheck(_ id: String) {
    act {
      checkSelection = id
      revealCheck()
    }
  }

  /// Scrolls the deploy card the fewest rows that bring the chosen check into sight.
  func revealCheck() {
    guard let index = chosenCheck else {
      return
    }
    let row = checksTop + index
    let top = scroll(of: "deploys")
    let rows = deployCardViewport
    if row < top {
      scrolls["deploys"] = row
    } else if row >= top + rows {
      scrolls["deploys"] = row - rows + 1
    }
  }

  /// Scrolls the tab's scroll view `rows` rows, held to what its content reaches. A scroll
  /// leaves the notice where it is: it changes what shows, not the deploy.
  func scroll(by rows: Int) {
    scrolls[tab] = max(scroll(of: tab) + rows, 0)
    scrolls[tab] = scroll(of: tab)
  }

  /// Scrolls the tab's scroll view a view of rows less one, down or up.
  func page(down: Bool) {
    let step = max(viewport(of: tab) - 1, 1)
    scroll(by: down ? step : -step)
  }

  /// Shows the logs of the whole deploy, or of one check; the same press again shows the
  /// checks.
  func openLogs(of check: String? = nil) {
    act { logs = logs == nil || check != nil ? (check ?? "deploy") : nil }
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
      revealCursor()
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
      revealCursor()
    }
  }

  /// Scrolls the pod tree the fewest rows that bring the cursor's row into sight.
  func revealCursor() {
    guard let index = treeRows.firstIndex(of: podCursor) else {
      return
    }
    let top = treeScroll
    if index < top {
      scrolls["tree"] = index
    } else if index >= top + treeViewport {
      scrolls["tree"] = index - treeViewport + 1
    }
  }

  func askRestart() {
    guard let pod = cursorPod else {
      return
    }
    act { confirm = .restart(pod: pod) }
  }

  /// The facts the pod card lists: the zone, the CPU and the memory only beside the tree.
  func podFactItems(of pod: String) -> [KVItem] {
    let home = home(of: pod)
    var facts = [
      KVItem("image", Pods.image(of: pod)),
      KVItem("status", "ready", icon: .enabled, tone: .success),
      KVItem("node", home?.node ?? ""),
    ]
    if !isCompact {
      facts.append(KVItem("zone", home?.zone ?? ""))
    }
    facts += [
      KVItem("age", replaced.contains(pod) ? "just now" : "26m"),
      KVItem("restarts", "\(Pods.restarted[pod, default: 0])"),
    ]
    if !isCompact {
      facts += [
        KVItem("cpu", "310m of 1"),
        KVItem("memory", "612 MiB of 1 GiB"),
      ]
    }
    return facts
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
