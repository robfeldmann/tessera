import TesseraTerminalCore

/// How a layer shares focus, keys and presses with what is below it.
///
/// The views in a layer of every policy take presses and draw what the pointer rests on,
/// but for those below an `exclusive` layer. A layer an inert view holds takes no input,
/// whatever its policy. One that answers while disabled takes it all the same where what
/// holds it is only disabled.
///
/// A press on the cells of an inert layer reaches no view and goes on to the program.
package enum LayerPolicy: Hashable, Sendable {
  /// Stands beside a view that keeps focus: the up and down arrows, the page keys, Enter,
  /// Tab and Escape go to the layer before that view, a page key only while a view in the
  /// layer takes it, and every other key to that view alone. While the layer's owner has
  /// the focus, any key a view in the layer declares goes to the layer first too.
  case companion
  /// Takes focus and every key but Ctrl-C from what is below it until it closes.
  case exclusive
  /// Takes neither focus nor keys, and is drawn above the layers of every other policy.
  case passive
  /// Takes focus, which Tab can move out of it and back, and leaves what is below it its
  /// keys and presses. Escape closes it while it has focus, and, where no view in it takes
  /// focus, when no view below takes Escape.
  case shared
}

/// Why a layer asks its owner to close it.
package enum LayerCloseReason: Hashable, Sendable {
  /// The control the layer follows went out of sight.
  case anchorHidden
  /// The person pressed Escape.
  case escape
  /// The person pressed outside the layer.
  case outsidePress
  /// The person pressed on the layer, a passive one, where no view in it took the press.
  case press
}

/// An open layer, as a reader of the graph sees it: see ``ViewGraph/openLayers``.
package struct OpenLayer: Equatable, Sendable {
  /// The root of the layer's views, a tree apart from the page's. The identity of each of
  /// them starts with this one.
  package var root: NodeIdentity

  /// The described view that owns the layer.
  package var owner: NodeIdentity

  /// How it shares focus, keys and presses with what is below it.
  package var policy: LayerPolicy

  /// Where the last layout drew it; `nil` when it was not drawn.
  package var frame: Rect?

  /// Whether it has the keys: it is the shared layer that has focus, or, when none has, the
  /// topmost exclusive one.
  package var holdsKeys: Bool

  /// Whether an inert view holds its owner: it is then drawn and takes no part in input,
  /// whatever its policy.
  package var isInert: Bool

  /// Whether a covered screen holds its owner: it then takes no part in input, whatever
  /// its policy, until the screen is shown.
  package var isCovered: Bool

  /// The view focus goes back to when it closes; `nil` when it takes no keys, no view had
  /// focus when it opened, or that view's screen has since been popped.
  package var returnTo: NodeIdentity?

  /// The layer with these facts.
  package init(
    root: NodeIdentity, owner: NodeIdentity, policy: LayerPolicy, frame: Rect?,
    holdsKeys: Bool, isInert: Bool, isCovered: Bool, returnTo: NodeIdentity?
  ) {
    self.root = root
    self.owner = owner
    self.policy = policy
    self.frame = frame
    self.holdsKeys = holdsKeys
    self.isInert = isInert
    self.isCovered = isCovered
    self.returnTo = returnTo
  }
}

/// A view that can open a layer above the page.
///
/// The graph reads it as it builds the view and brings it up to date, and keeps the layer's
/// content in a tree of its own. Such a view is no described view: layout, drawing and the
/// described tree look through it.
package protocol _LayerView: View {
  /// Whether the layer stays clear of the focused view.
  var avoidsFocus: Bool { get }
  /// Whether a layer on the screen stays off the insets along the window's edges.
  var clearsSafeArea: Bool { get }
  /// Makes the event that asks the layer's owner to close it.
  var closeEvent: (LayerCloseReason) -> DescribedEvent { get }
  /// Whether the owner closes the layer when asked, so that Escape is listed as a way out.
  var closes: Bool { get }
  /// Whether the layer asks a question, so that a press outside it too soon after another
  /// press does not answer it.
  var asksQuestion: Bool { get }
  /// Whether the layer takes input though the views around its owner are disabled.
  var answersWhileDisabled: Bool { get }
  /// Whether a `shared` layer with nothing to focus leaves focus where it is.
  var leavesFocus: Bool { get }
  /// Whether the layer lies over its control when neither side of it has the rows.
  var coversAnchorWhenShort: Bool { get }
  /// What the layer holds, or `nil` while it is closed.
  var layerContent: (any View)? { get }
  /// Whether everything below the layer is drawn as disabled.
  var dimsPage: Bool { get }
  /// The cells a layer on the screen keeps free of the surface's edges.
  var margin: EdgeInsets { get }
  /// The columns the surface has at least for the margin to apply.
  var marginMinimumColumns: Int { get }
  /// The rows the surface has at least for the margin to apply.
  var marginMinimumRows: Int { get }
  /// The name the layer shares with those it stacks with, or `nil` when it is placed
  /// without regard to every other.
  var group: String? { get }
  /// Where the layer opens.
  var placement: LayerPlacement { get }
  /// How the layer shares focus, keys and presses.
  var policy: LayerPolicy { get }
}

/// The view that opens a layer above the page, beside the content it is written on.
struct LayerView<Content: View, Layered: View>: _LayerView, _StructuralView {
  typealias Body = Never

  var content: Content
  var layered: Layered?
  var policy: LayerPolicy
  var placement: LayerPlacement
  var coversAnchorWhenShort: Bool
  var avoidsFocus: Bool
  var dimsPage: Bool
  var margin: EdgeInsets
  var marginMinimumColumns: Int
  var marginMinimumRows: Int
  var clearsSafeArea: Bool
  var group: String?
  var closeEvent: (LayerCloseReason) -> DescribedEvent
  var closes: Bool
  var asksQuestion: Bool
  var answersWhileDisabled: Bool
  var leavesFocus: Bool

  var layerContent: (any View)? {
    layered
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    visit(
      _ViewChild(
        slot: .body, view: content, environment: environment,
        environmentOverrides: environmentOverrides))
  }
}

extension View {
  /// This view with a layer above the page while `isOpen` is true.
  ///
  /// The layer belongs to its **owner**, the nearest described view around this one that
  /// is no layout. Write the modifier in the `body` of a type that conforms to
  /// ``DescribedView``, and close the layer in that type's `receive(_:)` when
  /// `closeEvent` arrives; an open layer with no such view around it stops the program.
  /// The content takes no room in the page, reads the environment of this view, and goes
  /// when this view does. The layer covers only the cells its content draws, so content
  /// that is to hide the page draws a fill of its own.
  ///
  /// As an `exclusive` or a `shared` layer opens, focus moves to the view in it that prefers
  /// default focus, else to the first that takes focus, else to the owner, which then has
  /// the layer's keys though it may take no focus itself. When the layer closes, focus goes
  /// back to the view that had it, even one scrolled out of sight, or, when that view is
  /// gone, to the default focus of what is below. Focus and keys stay in an `exclusive`
  /// layer, and nothing below it is offered a key. Tab moves on from a `shared` one, whose
  /// views come after the control it follows. A `companion` and a `passive` layer move no
  /// focus.
  ///
  /// The owner is asked to close the layer for:
  ///
  /// - a press of Escape no view in it takes, while an `exclusive` or a `shared` layer has
  ///   the keys and while a `companion` one is open;
  /// - a press outside an `exclusive` layer, which reaches nothing else unless it is on the
  ///   owner's own cells and the owner takes it, and one beside a `companion` layer, which
  ///   goes on to what is there;
  /// - a press on a `passive` layer that no view in it takes, which goes no further.
  ///
  /// The owner of any layer is asked once when the layer has no place to be drawn: the
  /// control it follows is out of sight, shows no caret for a layer to open at, or has no
  /// free row beside it, no view has the name it opens beside, or the layout hides this
  /// view. A layer the owner leaves open keeps the keys all the same, unless the layout hides
  /// this view, as on a screen under another: it then takes no input until this view is
  /// shown, and starts at its default focus again.
  ///
  /// A `screen` placement covers the whole surface, edges and insets included, unless
  /// `margin` or `clearsSafeArea` says otherwise. A layer on the bottom edge that stays clear
  /// of the focused view goes to the top one and stays there.
  ///
  /// A layer's content is clipped to the layer's frame.
  ///
  /// - Parameters:
  ///   - isOpen: Whether the layer is open. The content of a closed layer is not built.
  ///   - policy: How the layer shares focus, keys and presses with what is below it.
  ///   - placement: Where the layer opens.
  ///   - coversAnchorWhenShort: Whether the layer keeps its height and lies over its
  ///     control when neither side of the control has the rows.
  ///   - avoidsFocus: Whether a layer on the bottom edge goes to the top edge when it would
  ///     cover the focused view.
  ///   - dimsPage: Whether everything below the layer is drawn in the `disabled` role,
  ///     without its fills, while the layer is open.
  ///   - margin: The cells a layer with a `screen` placement keeps free of each edge of
  ///     the surface. They are no part of the layer, so a press there is a press outside
  ///     it. They count from the window's insets where the layer clears them, else from
  ///     the edges. A surface too small for the margins and one row or column of
  ///     the layer takes it from the margins, the bottom and trailing ones first. A layer
  ///     that opens beside a control or at a caret has no margin.
  ///   - marginMinimumColumns: The columns the surface has at least for `margin` to apply;
  ///     on a narrower one the layer has no margin. It leaves `clearsSafeArea` as it is.
  ///   - marginMinimumRows: The rows the surface has at least for `margin` to apply, as
  ///     `marginMinimumColumns` says the columns.
  ///   - clearsSafeArea: Whether a layer with a `screen` placement stays off the insets
  ///     along the window's edges, each a ``_SafeAreaInsetView``. Without it the layer
  ///     covers them. An inset that would leave no row free is covered all the same, as is
  ///     one the layer itself holds.
  ///   - group: A name for `passive` layers on the top or the bottom edge of the screen
  ///     that stack: the last opened is nearest the edge, and each other one stands beside
  ///     the next, off its rows. One that closes leaves its rows to the others. One left
  ///     without a row has no place to be drawn until there is one. Only layers whose
  ///     owners are all on the page, or all in one layer, stack.
  ///   - closes: Whether the owner closes the layer when asked. One that never does is
  ///     asked all the same and answers `.ignored`, and Escape is not listed for it.
  ///   - asksQuestion: Whether the layer asks a question. A press outside it that comes
  ///     soon after another press, as the rest of a multiple click does, then reaches
  ///     nothing and asks no one to close it.
  ///   - answersWhileDisabled: Whether the layer takes input, and keeps it from what is
  ///     below, though the views around its owner are disabled: a window a person has to
  ///     be able to close. The views in it still see that they are disabled. One that an
  ///     ``inert(_:)`` view holds takes none all the same.
  ///   - leavesFocus: Whether a `shared` layer that holds no view to focus leaves focus
  ///     on the view below that has it, rather than giving it to the owner.
  ///   - closeEvent: Makes the event the owner receives when the layer asks to be closed.
  ///   - content: What the layer holds.
  package func layer<Content: View>(
    isOpen: Bool,
    policy: LayerPolicy,
    placement: LayerPlacement,
    coversAnchorWhenShort: Bool = false,
    avoidsFocus: Bool = false,
    dimsPage: Bool = false,
    margin: EdgeInsets = .zero,
    marginMinimumColumns: Int = 0,
    marginMinimumRows: Int = 0,
    clearsSafeArea: Bool = false,
    group: String? = nil,
    closes: Bool = true,
    asksQuestion: Bool = false,
    answersWhileDisabled: Bool = false,
    leavesFocus: Bool = false,
    closeEvent: @escaping (LayerCloseReason) -> DescribedEvent,
    @ViewBuilder content: () -> Content
  ) -> some View {
    precondition(
      group == nil
        || policy == .passive
          && (placement == .screen(.top) || placement == .screen(.bottom)),
      "A group is for passive layers on the top or the bottom edge.")
    return LayerView(
      content: self,
      layered: isOpen ? content() : nil,
      policy: policy,
      placement: placement,
      coversAnchorWhenShort: coversAnchorWhenShort,
      avoidsFocus: avoidsFocus,
      dimsPage: dimsPage,
      margin: margin,
      marginMinimumColumns: marginMinimumColumns,
      marginMinimumRows: marginMinimumRows,
      clearsSafeArea: clearsSafeArea,
      group: group,
      closeEvent: closeEvent,
      closes: closes,
      asksQuestion: asksQuestion,
      answersWhileDisabled: answersWhileDisabled, leavesFocus: leavesFocus
    )
  }
}
