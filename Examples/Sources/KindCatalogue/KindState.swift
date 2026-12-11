import Tessera

/// One named state of one kind: the view that shows the kind in that state, built from the
/// sample data of the reference's elements module for the kind's page.
///
/// A state is registered as the app `kinds/<kind>/<name>`, so `tessera shot`, a scenario, the
/// goldens, and the `elements` app all draw the same view.
public struct KindState: Sendable {
  /// The kind's wire name, as its kind page's `wire` field gives it: `card`, `col`.
  public let kind: String

  /// The state's name, lowercase words joined by hyphens, unique among the kind's states.
  public let name: String

  /// The rows the state is drawn in at every width, for a state whose view fills any height
  /// it is offered; nil for a state drawn at its natural height.
  public let rows: Int?

  /// Builds the state's view: its root views stacked from the top, flush left, with no gap,
  /// as the nodes of a surface's main region are.
  public let view: @Sendable () -> AnyView

  /// The name the state is registered under.
  public var appName: String {
    "kinds/\(kind)/\(name)"
  }

  /// The state `name` of `kind`, showing `content`.
  ///
  /// - Parameter rows: The rows to draw the state in, for a view that fills any height.
  public init<Content: View & SendableMetatype>(
    _ kind: String,
    _ name: String,
    rows: Int? = nil,
    @ViewBuilder content: @escaping @Sendable () -> Content
  ) {
    self.kind = kind
    self.name = name
    self.rows = rows
    self.view = { AnyView(VStack(alignment: .leading, spacing: 0) { content() }) }
  }
}

/// A state of the reference that the catalogue leaves out, because the kind lacks what the
/// state's sample data needs.
public struct KindGap: Equatable, Sendable {
  /// The kind's wire name.
  public let kind: String

  /// The name the state would have.
  public let name: String

  /// What the kind lacks: the prop or slot the sample data sets.
  public let lacks: String

  /// The state `name` of `kind`, left out because the kind lacks `lacks`.
  public init(_ kind: String, _ name: String, lacks: String) {
    self.kind = kind
    self.name = name
    self.lacks = lacks
  }
}
