import TesseraTerminalCore

/// Immutable geometry and reconciliation information for one runtime node.
public struct NodeDiagnostics: Equatable, Sendable {
  public let identity: NodeIdentity
  public let viewType: String
  public let parentIdentity: NodeIdentity?
  public let childIdentities: [NodeIdentity]
  public let proposal: ProposedSize?
  public let measuredSize: TerminalSize?
  public let frame: Rect
  public let clip: Rect
  public let environmentOverrides: [String]
  public let handlerKinds: [String]
  public let requestedTerminalRequirements: TerminalRequirements
  public let needsLayout: Bool
  public let needsRender: Bool
  /// The node's description when its view is described, for tools that address nodes by role.
  package var viewDescription: ViewDescription?
  /// Whether the node is one of the library's structural nodes (a view list, a slot, a
  /// modifier, or an identity wrapper), which has no role a tool can address it by.
  package var isStructural = false
  /// Whether the node's view says it takes focus. A focusable view that is hidden or has no
  /// room is still focusable, though it is not in the graph's focus order unless only a
  /// scroll view holds it out of sight.
  package var isFocusable = false
  /// Whether the node holds the graph's focus.
  package var isFocused = false
  /// Whether the node's view is inert or inside an inert view, so it takes no part in
  /// input: such a node is not focusable and asks for no pointer input or key.
  package var isInert = false
  /// The pointer input the node's view asks for, whether or not it is visible.
  package var pointerInterest: PointerInterest = []
  /// The named values of the state the node's view holds for itself, such as a list's
  /// cursor; empty when the view holds no state of its own or names none of it.
  package var viewState: [String: DescriptionValue] = [:]

  public init(
    identity: NodeIdentity,
    viewType: String,
    parentIdentity: NodeIdentity?,
    childIdentities: [NodeIdentity],
    proposal: ProposedSize?,
    measuredSize: TerminalSize?,
    frame: Rect,
    clip: Rect,
    environmentOverrides: [String],
    handlerKinds: [String],
    requestedTerminalRequirements: TerminalRequirements,
    needsLayout: Bool,
    needsRender: Bool
  ) {
    self.identity = identity
    self.viewType = viewType
    self.parentIdentity = parentIdentity
    self.childIdentities = childIdentities
    self.proposal = proposal
    self.measuredSize = measuredSize
    self.frame = frame
    self.clip = clip
    self.environmentOverrides = environmentOverrides
    self.handlerKinds = handlerKinds
    self.requestedTerminalRequirements = requestedTerminalRequirements
    self.needsLayout = needsLayout
    self.needsRender = needsRender
  }
}
