import TernWire
import Tessera
@_spi(Kinds) import TesseraWidgets

/// How one kind turns its node into its kind view.
struct KindDecoder {
  /// The kind's name on the wire.
  let wire: String
  /// The names of the kind's slots, each a child the kind draws apart from its content.
  let slots: [String]
  /// Builds the kind view from what the reader holds of the node.
  let build: @MainActor (NodeReader) -> AnyView

  init(
    _ wire: String, slots: [String] = [],
    build: @escaping @MainActor (NodeReader) -> AnyView
  ) {
    self.wire = wire
    self.slots = slots
    self.build = build
  }
}

/// Turns the nodes of a recording into kind views.
///
/// Every kind has one ``KindDecoder``, in the file of its page. A node of a kind with no
/// decoder draws as a box labelled with its wire name, its children inside, and is a
/// finding; a prop a kind does not take, or a value it cannot hold, is a finding too, so a
/// recording decodes in full and says everything it could not place.
@MainActor
public struct WireDecoder {
  /// The wire names of the kinds the decoder holds.
  public static var kindNames: Set<String> {
    Set(KindDecoders.all.map(\.wire))
  }

  /// The wire names of the kinds a program sends that Tessera has no kind for, so the
  /// registry does not hold them and a recording that sends one is reported rather than
  /// failed. `doc` is a kind of the SDK that Tessera has not taken up; `shell` has no
  /// builder in the SDK. Sorted.
  public static let kindsWithoutTesseraKind: [String] = ["doc", "shell"]

  /// What the decoder could not place, as it decodes.
  public let findings: Findings

  private let kinds: [String: KindDecoder]

  /// A decoder that reports into `findings`.
  public init(findings: Findings = Findings()) {
    self.findings = findings
    kinds = Dictionary(uniqueKeysWithValues: KindDecoders.all.map { ($0.wire, $0) })
  }

  /// The kind view `node` and everything under it become.
  public func view(for node: TernWire.Node) -> AnyView {
    let name = node.kind.rawValue
    guard let kind = kinds[name] else {
      findings.add(Finding(kind: name, prop: nil, node: node.id, problem: .unknownKind))
      return AnyView(OutsideKindBox(name) { content(of: node.children) })
    }
    let reader = NodeReader(node: node, slots: kind.slots, decoder: self)
    return reader.finished(kind.build(reader))
  }

  /// `nodes` as the children of a kind view's body.
  func content(of nodes: [TernWire.Node]) -> WireContent {
    ForEach(nodes.map { WireChild(id: $0.id, view: view(for: $0)) }, id: \.id) { $0.view }
  }
}
