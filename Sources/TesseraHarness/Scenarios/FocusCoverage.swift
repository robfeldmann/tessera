import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// The search behind `tessera coverage`: which focusable views a person can reach with the
/// keyboard, and the shortest key route to each.
///
/// The search explores the application's states, going deep before wide: it keeps pressing
/// keys from the state it stands at, and moves to the nearest state with a key left only
/// when its own are tried. When a bound on the states cuts that walk, it searches again,
/// expanding the state fewest presses from the launch state first. At each state it presses
/// Tab, Shift-Tab, every key the graph declares there (``ViewGraph/keyDeclarations()``),
/// and the keys the caller names, so a view that appears only after a declared key, such
/// as a tab switch, is found by pressing that key. A state is its focused identity and a
/// hash of what the projection shows, so a key that changes nothing, or a cycle, ends the
/// branch.
///
/// A launch is expensive and a key press is not, so one launch walks as far as it can: it
/// presses the next key not yet tried at the state it stands at, or at the nearest state
/// that has one, follows keys already seen to reach it, and starts a new application only
/// when no seen keys lead there from where it stands. The routes are the shortest paths
/// over the keys seen, from a launch. A state is what the projection shows, and state it
/// does not show, including the state a kind owns, is merged, so a route built from keys
/// seen under different hidden state may not hold; the search therefore plays each route
/// from a fresh launch, and reports a view as reached only when its route focuses it
/// there. Those launches count against the bound.
@MainActor
enum FocusCoverage {
  /// How far the search goes before it stops and says so.
  struct Bounds: Equatable {
    /// The most keys in a route, or `nil` for no bound.
    var depth: Int?

    /// The most distinct states the search visits.
    var states: Int

    /// The most applications the search starts.
    var launches: Int
  }

  /// A focusable view the search saw.
  struct View: Equatable {
    /// Whether and how the search got to the view.
    enum Status: String {
      /// A route was found and focused the view when played from a fresh launch.
      case reached

      /// The search ran to its end and found no route.
      case unreachable

      /// A route was found and did not focus the view when played from a fresh launch.
      case unverified

      /// A bound stopped the search before it found a route, or before it played the one it
      /// found.
      case unsearched
    }

    /// The identity path of the node.
    var path: String
    var role: String?
    var label: String?

    /// A locator, as a scenario writes one after `focus` or `expect focused`, that selects
    /// the view among the focusable nodes of the state it was focused in.
    var locator: String

    /// The scenario `key` statements that focus the view from a launch, played and found to
    /// do so, or `nil` when the view is not `reached`.
    var route: [String]?  // swiftlint:disable:this discouraged_optional_collection

    var status: Status
  }

  /// What the search found.
  struct Result: Equatable {
    var size: TerminalSize
    var views: [View]

    /// The states visited, the launch state included.
    var states: Int

    /// The applications the search started.
    var launches: Int

    /// Whether a state at the depth bound was left unexpanded, so a longer route may exist.
    var depthBoundHit: Bool

    /// Whether the search met a state beyond the states bound and stopped.
    var statesBoundHit: Bool

    /// Whether the search stopped with keys left to try because it had started as many
    /// applications as it may.
    var launchesBoundHit: Bool

    /// Whether routes were left unplayed because the applications allowed were all started.
    var verificationBoundHit: Bool

    /// Declared keys the scenario grammar cannot spell, so no route can press them.
    var unspelledKeys: [String]

    /// Whether the search ran to its end: no bound stopped it, so a view without a route has
    /// none over the keys it pressed, and each route is a shortest one.
    var isExhaustive: Bool {
      !depthBoundHit && !statesBoundHit && !launchesBoundHit
    }
  }

  /// One state of the application: who holds focus and what is on screen.
  private struct State: Hashable {
    var focused: String?
    var fingerprint: UInt64
  }

  /// A state the search visited, and what pressing each of its keys led to.
  private struct Node {
    var state: State
    var projection: Projection

    /// The `key` names to try, in order: Tab, Shift+Tab, the declared keys, then the extra
    /// keys. Empty when the application had finished.
    var keys: [String]

    /// The node each key led to, for the keys pressed so far.
    var edges: [String: Int] = [:]

    var firstUntried: String? {
      keys.first { edges[$0] == nil }
    }
  }

  /// What a launch shows after a step.
  private struct Observation {
    var size: TerminalSize
    var projection: Projection
    var state: State
    var keys: [String]
    var unspelled: [String]
  }

  /// The states visited so far, the bounds that stopped the search, and where to press next.
  private final class Explorer {
    let bounds: Bounds

    /// Whether to expand the state fewest presses from the launch state that has a key left,
    /// rather than the nearest one to where the walk stands.
    let breadthFirst: Bool
    var nodes: [Node] = []
    var index: [State: Int] = [:]
    var statesBoundHit = false
    var size: TerminalSize?
    var unspelled: [String] = []

    /// Whether a node with keys left to try is too far from the launch state to try them.
    var depthBoundHit: Bool {
      guard let limit = bounds.depth else {
        return false
      }
      let depths = depths()
      return nodes.indices.contains {
        nodes[$0].firstUntried != nil && (depths[$0] ?? Int.max) >= limit
      }
    }

    init(bounds: Bounds, breadthFirst: Bool) {
      self.bounds = bounds
      self.breadthFirst = breadthFirst
    }

    /// The node for what a launch shows, added when it is new, or `nil` when it is new and
    /// the states bound is reached.
    func admit(_ observation: Observation) -> Int? {
      size = size ?? observation.size
      for name in observation.unspelled where !unspelled.contains(name) {
        unspelled.append(name)
      }
      if let known = index[observation.state] {
        return known
      }
      guard nodes.count < bounds.states else {
        statesBoundHit = true
        return nil
      }
      nodes.append(
        Node(
          state: observation.state, projection: observation.projection,
          keys: observation.keys))
      index[observation.state] = nodes.count - 1
      return nodes.count - 1
    }

    /// For each node, the keys of a shortest path to it from the first launch state and the
    /// nodes along it, in the order a breadth-first walk reaches them. A node that walk does
    /// not reach is absent.
    func paths() -> [(node: Int, route: [String])] {
      guard !nodes.isEmpty else {
        return []
      }
      var seen: Set<Int> = [0]
      var found: [(node: Int, route: [String])] = [(0, [])]
      var head = 0
      while head < found.count {
        let (node, route) = found[head]
        head += 1
        for key in nodes[node].keys {
          if let next = nodes[node].edges[key], seen.insert(next).inserted {
            found.append((next, route + [key]))
          }
        }
      }
      return found
    }

    /// How many keys a shortest path from the first launch state to each node takes.
    private func depths() -> [Int: Int] {
      guard !nodes.isEmpty else {
        return [:]
      }
      var depths: [Int: Int] = [0: 0]
      var queue = [0]
      var head = 0
      while head < queue.count {
        let node = queue[head]
        head += 1
        for key in nodes[node].keys {
          if let next = nodes[node].edges[key], depths[next] == nil {
            depths[next] = depths[node, default: 0] + 1
            queue.append(next)
          }
        }
      }
      return depths
    }

    /// Whether `node` has a key to try and is near enough the launch state to try it.
    private func canExpand(_ node: Int, depths: [Int: Int]) -> Bool {
      guard nodes[node].firstUntried != nil else {
        return false
      }
      guard let depth = depths[node] else {
        return false
      }
      return depth < (bounds.depth ?? Int.max)
    }

    /// The key to press next from `node`: its first untried key, or the first key of a
    /// shortest path over keys already seen to the nearest state that has one. In the
    /// breadth-first search, only states fewest presses from the launch state count,
    /// wherever `node` is. `nil` when no seen keys lead from `node` to such a state, so a
    /// new launch must start, or when none has a key left.
    func nextKey(from node: Int) -> String? {
      let depths = depths()
      let candidates = nodes.indices.filter { canExpand($0, depths: depths) }
      guard let nearest = candidates.compactMap({ depths[$0] }).min() else {
        return nil
      }
      func wanted(_ candidate: Int) -> Bool {
        canExpand(candidate, depths: depths)
          && (!breadthFirst || depths[candidate] == nearest)
      }
      if wanted(node) {
        return nodes[node].firstUntried
      }
      var seen: Set<Int> = [node]
      var queue: [(node: Int, first: String)] = []
      func visit(_ from: Int, first: String?) {
        for key in nodes[from].keys {
          if let next = nodes[from].edges[key], seen.insert(next).inserted {
            queue.append((next, first ?? key))
          }
        }
      }
      visit(node, first: nil)
      var head = 0
      while head < queue.count {
        let (next, first) = queue[head]
        head += 1
        if wanted(next) {
          return first
        }
        visit(next, first: first)
      }
      return nil
    }
  }

  /// What playing the routes showed.
  struct Verification {
    /// The views whose route focused them.
    var holds: Set<String> = []

    /// The views whose route did not.
    var failed: Set<String> = []

    var launches = 0

    /// Whether routes were left unplayed for want of launches.
    var boundHit = false
  }

  @MainActor private final class Tally {
    var holds: [String: Bool] = [:]
  }

  static let tab = "Tab"
  static let shiftTab = "Shift+Tab"

  /// Searches `entry` at `viewport` within `bounds`, pressing `extraKeys`, key names a
  /// scenario spells, at every state beside Tab, Shift+Tab, and the declared keys, then plays
  /// each route found from a fresh launch.
  static func search(
    _ entry: ApplicationRegistry.Entry, at viewport: Viewport, within bounds: Bounds,
    extraKeys: [String] = []
  ) async throws -> Result {
    var launches = 0
    var (explorer, launchesBoundHit) = try await explore(
      entry, at: viewport, within: bounds, extraKeys: extraKeys, breadthFirst: false,
      launches: &launches)
    if explorer.statesBoundHit, launches < bounds.launches {
      // The cheap walk went deep before wide, so the states it kept are not the shallowest.
      // Search again, a state at a time from the launch state, for the states bound to cut.
      (explorer, launchesBoundHit) = try await explore(
        entry, at: viewport, within: bounds, extraKeys: extraKeys, breadthFirst: true,
        launches: &launches)
    }

    let (seen, routes) = seenViews(of: explorer)
    var views = seen
    let played = try await verify(
      views.filter { routes[$0.path] != nil }, along: routes, of: entry, at: viewport,
      launchesLeft: bounds.launches - launches)
    launches += played.launches
    let exhaustive =
      !explorer.depthBoundHit && !explorer.statesBoundHit && !launchesBoundHit
    for index in views.indices {
      let path = views[index].path
      if views[index].route == nil {
        views[index].status = exhaustive ? .unreachable : .unsearched
      } else if played.failed.contains(path) {
        views[index].route = nil
        views[index].status = .unverified
      } else if played.holds.contains(path) {
        views[index].status = .reached
      } else {
        views[index].route = nil
        views[index].status = .unsearched
      }
    }
    return Result(
      size: explorer.size ?? TerminalSize(columns: 0, rows: 0), views: views,
      states: explorer.nodes.count, launches: launches,
      depthBoundHit: explorer.depthBoundHit, statesBoundHit: explorer.statesBoundHit,
      launchesBoundHit: launchesBoundHit,
      verificationBoundHit: played.boundHit, unspelledKeys: explorer.unspelled)
  }

  /// Walks `entry`'s states until every key is tried or a bound stops it, adding the
  /// applications it starts to `launches`, which `bounds` limits across walks.
  private static func explore(
    _ entry: ApplicationRegistry.Entry, at viewport: Viewport, within bounds: Bounds,
    extraKeys: [String], breadthFirst: Bool, launches: inout Int
  ) async throws -> (explorer: Explorer, launchesBoundHit: Bool) {
    let explorer = Explorer(bounds: bounds, breadthFirst: breadthFirst)
    var started = 0
    var launchesBoundHit = false
    while !explorer.statesBoundHit {
      if started > 0 {
        guard explorer.nextKey(from: 0) != nil else {
          break
        }
      }
      guard launches < bounds.launches else {
        launchesBoundHit = true
        break
      }
      started += 1
      launches += 1
      try await entry.headless(viewport, TerminalProfile()) { host in
        guard var current = explorer.admit(observe(host, extraKeys: extraKeys)) else {
          return
        }
        var followed = 0
        while let key = explorer.nextKey(from: current) {
          if explorer.nodes[current].edges[key] == nil {
            followed = 0
          } else {
            followed += 1
            guard followed <= explorer.nodes.count else {
              return
            }
          }
          try await host.send(.key(try KeyName.parse(key)))
          guard let next = explorer.admit(observe(host, extraKeys: extraKeys)) else {
            return
          }
          explorer.nodes[current].edges[key] = next
          current = next
        }
      }
    }
    return (explorer, launchesBoundHit)
  }

  /// The focusable views the search saw, in the order it saw them, each with the shortest
  /// route it found, not yet played, and those routes as key names by view path.
  private static func seenViews(of explorer: Explorer) -> (
    views: [View], routes: [String: [String]]
  ) {
    var routes: [String: [String]] = [:]
    var views: [String: View] = [:]
    var order: [String] = []
    for node in explorer.nodes {
      for focusable in node.projection.nodes where focusable.focusable {
        if views[focusable.path] == nil {
          order.append(focusable.path)
          views[focusable.path] = View(
            path: focusable.path, role: focusable.role, label: focusable.label,
            locator: locator(for: focusable, in: node.projection), route: nil,
            status: .unsearched)
        }
      }
    }
    for (index, route) in explorer.paths() {
      let projection = explorer.nodes[index].projection
      guard let path = projection.focus.focused, routes[path] == nil,
        let focused = projection.nodes.first(where: { $0.path == path })
      else {
        continue
      }
      routes[path] = route
      views[path]?.route = route.map { "key \(quoted($0))" }
      views[path]?.locator = locator(for: focused, in: projection)
    }
    return (order.compactMap { views[$0] }, routes)
  }

  /// Plays each of `planned` from a fresh launch through the key path the scenario player
  /// takes, and checks that the view is focused where `expect focused` would find it. A
  /// route that is a prefix of another is checked on the way, in the same launch.
  static func verify(
    _ planned: [View], along routes: [String: [String]],
    of entry: ApplicationRegistry.Entry,
    at viewport: Viewport, launchesLeft: Int
  ) async throws -> Verification {
    var keyed: [[String]: View] = [:]
    for view in planned {
      keyed[routes[view.path] ?? []] = view
    }
    let byRoute = keyed
    var plans: [[String]] = []
    for route in byRoute.keys.sorted(by: { $0.count > $1.count })
    where !plans.contains(where: { $0.starts(with: route) }) {
      plans.append(route)
    }
    var played = Verification()
    for plan in plans {
      guard played.launches < launchesLeft else {
        played.boundHit = true
        break
      }
      played.launches += 1
      let tally = Tally()
      try await entry.headless(viewport, TerminalProfile()) { host in
        @MainActor func check(_ prefix: [String]) {
          guard let view = byRoute[prefix] else {
            return
          }
          tally.holds[view.path] = holds(view, in: host.projection)
        }
        check([])
        for (index, key) in plan.enumerated() {
          try await host.send(.key(try KeyName.parse(key)))
          check(Array(plan[...index]))
        }
      }
      for (path, holds) in tally.holds {
        if holds {
          played.holds.insert(path)
        } else {
          played.failed.insert(path)
        }
      }
    }
    return played
  }

  /// Whether `view` holds focus in `projection` and its locator selects it there, as
  /// `expect focused` checks.
  private static func holds(_ view: View, in projection: Projection) -> Bool {
    guard projection.focus.focused == view.path, let locator = parse(view.locator),
      case .node(let match) = locator.resolve(in: projection, where: \.focusable)
    else {
      return false
    }
    return match.path == view.path
  }

  /// What `host` shows now and the keys to try there.
  private static func observe(
    _ host: any ScenarioHost, extraKeys: [String]
  ) -> Observation {
    let projection = host.projection
    var keys: [String] = []
    var unspelled: [String] = []
    if !host.isFinished {
      keys = [tab, shiftTab]
      for declared in host.keyDeclarations {
        let pattern = declared.declaration.key
        let key = Key(code: pattern.code, modifiers: pattern.modifiers)
        guard let name = KeyName.name(of: key) else {
          let description = KeyName.describe(key)
          if !unspelled.contains(description) {
            unspelled.append(description)
          }
          continue
        }
        if !keys.contains(name) {
          keys.append(name)
        }
      }
      for name in extraKeys where !keys.contains(name) {
        keys.append(name)
      }
    }
    return Observation(
      size: host.size, projection: projection,
      state: State(
        focused: projection.focus.focused, fingerprint: fingerprint(projection)),
      keys: keys, unspelled: unspelled)
  }

  // MARK: State identity

  /// A hash of what the projection shows: each node's place, text, and focus flags, the
  /// focus order, and the screen. Counters that grow with every step, such as the pass and
  /// the statistics, are left out, so the same screen reached twice hashes the same. So is
  /// the state a kind owns (a node's `state`): a counter or a history there that the screen
  /// does not show would make every press a new state and the search would run to its
  /// bounds, and what the state changes that matters here, the screen and the focus, is
  /// hashed already.
  private static func fingerprint(_ projection: Projection) -> UInt64 {
    var text = ""
    for node in projection.nodes {
      text += "\(node.path)|\(node.type)|\(node.frame)|\(node.clip)|\(node.focusable)"
      text +=
        "|\(node.focused)|\(node.text ?? "")|\(node.role ?? "")|\(node.label ?? "")\n"
      for (key, value) in (node.props ?? [:]).sorted(by: { $0.key < $1.key }) {
        text += "\(key)=\(value)\n"
      }
    }
    text += "order \(projection.focus.order.joined(separator: ","))\n"
    text += projection.screen.rows.joined(separator: "\n")
    var hash: UInt64 = 0xcbf2_9ce4_8422_2325
    for byte in text.utf8 {
      hash = (hash ^ UInt64(byte)) &* 0x100_0000_01b3
    }
    return hash
  }

  // MARK: Locators

  /// The shortest locator that selects `node` among the focusable nodes of `projection`: its
  /// role and label, its role, or its label, then with `nth` when several nodes match, and
  /// at last its identity path. The text is parsed back and resolved before it is returned,
  /// so a scenario that writes it selects the node.
  static func locator(for node: Projection.Node, in projection: Projection) -> String {
    var terms: [[String]] = []
    if let role = node.role, let label = node.label {
      terms.append(["role=\(quoted(role))", "label=\(quoted(label))"])
    }
    if let role = node.role {
      terms.append(["role=\(quoted(role))"])
    }
    if let label = node.label {
      terms.append(["label=\(quoted(label))"])
    }
    var ambiguous: String?
    for words in terms {
      let text = words.joined(separator: " ")
      guard let locator = parse(text) else {
        continue
      }
      switch locator.resolve(in: projection, where: \.focusable) {
      case .node(let match) where match.path == node.path:
        return text
      case .ambiguous(let matches):
        if ambiguous == nil,
          let index = matches.firstIndex(where: { $0.path == node.path }),
          let indexed = parse("\(text) nth=\(index)"),
          case .node(let match) = indexed.resolve(in: projection, where: \.focusable),
          match.path == node.path
        {
          ambiguous = "\(text) nth=\(index)"
        }
      default:
        break
      }
    }
    return ambiguous ?? "id=\(quoted(node.path))"
  }

  private static func parse(_ text: String) -> Locator? {
    guard let words = try? Tokenizer.words(in: text) else {
      return nil
    }
    return try? Locator.parse(words.map(\.text))
  }

  /// `value` as a scenario word: bare when it holds only characters the tokenizer keeps in
  /// a word, otherwise double-quoted with the escapes it reads.
  private static func quoted(_ value: String) -> String {
    let isPlain =
      !value.isEmpty
      && value.allSatisfy { !$0.isWhitespace && !"\"'#\\".contains($0) }
    guard !isPlain else {
      return value
    }
    var result = "\""
    for character in value {
      switch character {
      case "\"": result += "\\\""
      case "\\": result += "\\\\"
      case "\n": result += "\\n"
      case "\t": result += "\\t"
      default: result.append(character)
      }
    }
    return result + "\""
  }
}
