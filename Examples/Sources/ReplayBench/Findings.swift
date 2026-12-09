/// A thing the decoder could not turn into a kind view as it was sent.
///
/// The decoder never drops a prop quietly: each prop it cannot place, each value a kind
/// cannot hold and each kind it does not know ends up here, with the node that carried it.
public struct Finding: Hashable, Sendable, CustomStringConvertible {
  /// What went wrong.
  public enum Problem: Hashable, Sendable {
    /// The registry of kinds holds no kind of this name.
    case unknownKind
    /// The kind takes no prop of this name.
    case propNotTaken
    /// The prop's value is not one the kind's type holds; the text says why.
    case badValue(String)
    /// The prop's value holds a part the kind's type has no place for; the text names it.
    case partNotTaken(String)
    /// The node is not shaped as the kind needs; the text says how.
    case badNode(String)
    /// The kind draws no child of this node's: the child's wire id is the finding's node.
    case childNotRead
  }

  /// The kind's wire name.
  public var kind: String
  /// The prop's wire name, for a problem with a prop.
  public var prop: String?
  /// The wire id of the node.
  public var node: String
  /// What went wrong.
  public var problem: Problem

  public var description: String {
    let place = prop.map { "kind `\(kind)`, prop `\($0)`" } ?? "kind `\(kind)`"
    let at = node.isEmpty ? "" : " (node `\(node)`)"
    switch problem {
    case .unknownKind: return "unknown \(place)\(at)"
    case .propNotTaken: return "\(place) is not taken\(at)"
    case .badValue(let detail): return "\(place): \(detail)\(at)"
    case .partNotTaken(let part):
      return "\(place) has \(part), which is not taken\(at)"
    case .badNode(let detail): return "\(place): \(detail)\(at)"
    case .childNotRead: return "\(place) does not draw its child\(at)"
    }
  }

  /// The finding without its node, so one problem found on many nodes is one problem.
  public var key: Self {
    Self(kind: kind, prop: prop, node: "", problem: problem)
  }
}

/// The findings of one decode, in the order the decoder met them.
@MainActor
public final class Findings {
  /// Every finding, one for each node it was found on.
  public private(set) var all: [Finding] = []

  /// The findings with each problem once, sorted by kind and prop.
  public var distinct: [Finding] {
    Set(all.map(\.key)).sorted {
      ($0.kind, $0.prop ?? "", "\($0.problem)") < (
        $1.kind, $1.prop ?? "", "\($1.problem)"
      )
    }
  }

  /// The kinds the decoder met that the registry lacks and that Tessera has no kind for
  /// (``WireDecoder/kindsWithoutTesseraKind``), sorted.
  public var unknownKindsWithoutTesseraKind: [String] {
    unknownKinds.filter { WireDecoder.kindsWithoutTesseraKind.contains($0) }
  }

  /// The kinds the decoder met that the registry lacks and that the list of kinds Tessera
  /// has no kind for does not name, sorted: a kind the registry should hold, or a list that
  /// is out of date.
  public var kindsMissing: [String] {
    unknownKinds.filter { !WireDecoder.kindsWithoutTesseraKind.contains($0) }
  }

  private var unknownKinds: [String] {
    Set(all.filter { $0.problem == .unknownKind }.map(\.kind)).sorted()
  }

  /// An empty collection.
  public init() {}

  /// Adds `finding`.
  func add(_ finding: Finding) {
    all.append(finding)
  }
}
