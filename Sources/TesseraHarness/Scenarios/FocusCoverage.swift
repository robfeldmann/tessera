import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// The search behind `tessera coverage`: which focusable views a person can reach with the
/// keyboard, and the shortest key route to each.
///
/// The search is breadth-first over key presses from a fresh launch. At each state it tries
/// Tab, Shift-Tab, and every key the graph declares there (``ViewGraph/keyDeclarations()``),
/// so a view that appears only after a declared key, such as a tab switch, is found by
/// pressing that key. A state is its focused identity and a hash of what the projection
/// shows, so a key that changes nothing, or a cycle, ends the branch. Every branch starts
/// from a new instance of the application and replays its route, so no state leaks between
/// branches, and the route a view reports is exactly the `key` statements that reach it.
@MainActor
enum FocusCoverage {
  /// How far the search goes before it stops and says so.
  struct Bounds: Equatable {
    /// The most keys in a route.
    var depth: Int

    /// The most distinct states the search visits.
    var states: Int
  }

  /// A focusable view the search saw.
  struct View: Equatable {
    /// The identity path of the node.
    var path: String
    var role: String?
    var label: String?

    /// A locator, as a scenario writes one after `focus` or `expect focused`, that selects
    /// the view among the focusable nodes of the state it was found in.
    var locator: String

    /// The scenario `key` statements that focus the view from a launch, or `nil` when no
    /// route the search tried does.
    var route: [String]?  // swiftlint:disable:this discouraged_optional_collection
  }

  /// What the search found.
  struct Result: Equatable {
    var size: TerminalSize
    var views: [View]

    /// The states visited, the launch state included.
    var states: Int

    /// Whether a state at the depth bound was left unexpanded, so a longer route may exist.
    var depthBoundHit: Bool

    /// Whether the search stopped before it had tried every key of every state it visited.
    var statesBoundHit: Bool

    /// Declared keys the scenario grammar cannot spell, so no route can press them.
    var unspelledKeys: [String]
  }

  /// One state of the application: who holds focus and what is on screen.
  private struct State: Hashable {
    var focused: String?
    var fingerprint: UInt64
  }

  /// What a branch saw after replaying its route.
  private struct Observation {
    var size: TerminalSize
    var projection: Projection
    var state: State

    /// The `key` names to try next, in order: Tab, Shift+Tab, then the declared keys.
    var keys: [String]
    var unspelled: [String]
    var isFinished: Bool
  }

  private final class Box {
    var observation: Observation?
  }

  static let tab = "Tab"
  static let shiftTab = "Shift+Tab"

  static func search(
    _ entry: ApplicationRegistry.Entry, at viewport: Viewport, within bounds: Bounds
  ) async throws -> Result {
    var views: [String: View] = [:]
    var order: [String] = []
    var unspelled: [String] = []
    var visited: Set<State> = []

    func note(_ observation: Observation, route: [String]) {
      for name in observation.unspelled where !unspelled.contains(name) {
        unspelled.append(name)
      }
      let projection = observation.projection
      for node in projection.nodes where node.focusable {
        if views[node.path] == nil {
          order.append(node.path)
          views[node.path] = View(
            path: node.path, role: node.role, label: node.label,
            locator: locator(for: node, in: projection), route: nil)
        }
        if node.path == projection.focus.focused, views[node.path]?.route == nil {
          views[node.path]?.route = route.map { "key \($0)" }
          views[node.path]?.locator = locator(for: node, in: projection)
        }
      }
    }

    let first = try await observe(entry, at: viewport, route: [])
    visited.insert(first.state)
    note(first, route: [])
    var queue = [(route: [String], keys: [String])]()
    if !first.isFinished {
      queue.append(([], first.keys))
    }
    var head = 0
    var depthBoundHit = false
    var statesBoundHit = false
    search: while head < queue.count {
      let (route, keys) = queue[head]
      head += 1
      guard route.count < bounds.depth else {
        depthBoundHit = true
        continue
      }
      for name in keys {
        guard visited.count < bounds.states else {
          statesBoundHit = true
          break search
        }
        let next = route + [name]
        let observation = try await observe(entry, at: viewport, route: next)
        guard visited.insert(observation.state).inserted else {
          continue
        }
        note(observation, route: next)
        if !observation.isFinished {
          queue.append((next, observation.keys))
        }
      }
    }
    return Result(
      size: first.size, views: order.compactMap { views[$0] }, states: visited.count,
      depthBoundHit: depthBoundHit, statesBoundHit: statesBoundHit,
      unspelledKeys: unspelled)
  }

  /// Runs a fresh application, presses `route`, and reports where it stands.
  private static func observe(
    _ entry: ApplicationRegistry.Entry, at viewport: Viewport, route: [String]
  ) async throws -> Observation {
    let box = Box()
    try await entry.headless(viewport, TerminalProfile()) { host in
      for name in route where !host.isFinished {
        try await host.send(.key(try KeyName.parse(name)))
      }
      let projection = host.projection
      var keys = [tab, shiftTab]
      var unspelled: [String] = []
      for declared in host.keyDeclarations {
        let pattern = declared.declaration.key
        let key = Key(code: pattern.code, modifiers: pattern.modifiers)
        guard let name = KeyName.name(of: key) else {
          let description = "\(pattern.code) with \(pattern.modifiers)"
          if !unspelled.contains(description) {
            unspelled.append(description)
          }
          continue
        }
        if !keys.contains(name) {
          keys.append(name)
        }
      }
      box.observation = Observation(
        size: host.size, projection: projection,
        state: State(
          focused: projection.focus.focused, fingerprint: fingerprint(projection)),
        keys: keys, unspelled: unspelled, isFinished: host.isFinished)
    }
    guard let observation = box.observation else {
      throw HostError(verb: "harness", message: "the application never started")
    }
    return observation
  }

  // MARK: State identity

  /// A hash of what the projection shows: each node's place, text, and focus flags, the
  /// focus order, and the screen. Counters that grow with every step, such as the pass and
  /// the statistics, are left out, so the same screen reached twice hashes the same.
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
