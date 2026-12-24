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
  /// it is offered or draws in a layer, which takes no rows; nil for a state drawn at its
  /// natural height.
  public let rows: Int?

  /// Whether the state opens a layer over the whole screen. `elements`, which stacks the
  /// states of a page on one screen, does not build such a state and names its program
  /// instead; its own program, ``appName``, draws it.
  public let coversScreen: Bool

  /// Builds the state's view: its root views stacked from the top, flush left, with no gap,
  /// as the nodes of a surface's main region are.
  public let view: @Sendable () -> AnyView

  /// The non-ASCII characters the state's own content carries, which an ASCII cell may
  /// show as written; empty when the content is ASCII. A character a kind draws of its own
  /// is never listed here, so the ASCII cell still holds a kind to its ASCII form.
  public let contentCharacters: String

  /// The name the state is registered under.
  public var appName: String {
    "kinds/\(kind)/\(name)"
  }

  /// The state `name` of `kind`, showing `content`.
  ///
  /// - Parameters:
  ///   - rows: The rows to draw the state in, for a view that fills any height or opens a
  ///     layer past its own rows.
  ///   - coversScreen: Whether the state opens a layer over the whole screen.
  ///   - contentCharacters: The non-ASCII characters of the state's own content.
  public init<Content: View & SendableMetatype>(
    _ kind: String,
    _ name: String,
    rows: Int? = nil,
    coversScreen: Bool = false,
    contentCharacters: String = "",
    @ViewBuilder content: @escaping @Sendable () -> Content
  ) {
    self.kind = kind
    self.name = name
    self.rows = rows
    self.coversScreen = coversScreen
    self.contentCharacters = contentCharacters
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
