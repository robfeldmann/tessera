import TesseraCore
import TesseraLayout

/// Several buttons that read as a single unit: butted together, as a main action with its
/// menu, or sharing a toolbar's tray.
///
/// The group is a row of its buttons between two caps that drops buttons like a priority
/// row, and draws a divider only between the buttons it keeps. It takes no focus and
/// does nothing of its own: each button keeps its key, its action, its role, its style
/// and its state, and draws without caps of its own, the group closing them in one pair.
/// ``TesseraCore/View/buttonsStyle(_:)`` sets the group's own look. When the
/// width offered is less than the group's natural width it drops whole buttons, the lowest
/// layout priority first and, among equals, the trailing one first, and never narrows or
/// wraps one. The group stays visible, so it declares the keys of its buttons: a button
/// that lost its place keeps its key, and the key legend lists it. A ``Menu`` that lost its
/// place keeps the keys of its rows.
public struct Buttons<Content: View>: InteractiveKind, StyledView {
  package static var role: String { "buttons" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("controlSize", \.controlSize),
      KindProp("label", \.label),
    ]
  }

  /// Whether the group is one control of a main action and the button that opens its menu.
  package var isSplit = false
  /// The size of every button, winning over their own.
  package var controlSize: ControlSize?
  /// The group's accessible name.
  package var label: String?

  private var style = ButtonsStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()
  private let content: Content

  /// The look the group is drawn and sent as, `nil` for the default one. A split group is
  /// split in every style.
  package var variant: ButtonsVariant? {
    guard !isSplit else {
      return .split
    }
    return switch style.look {
    case .automatic: nil
    case .joined: .joined
    case .toolbar: .toolbar
    }
  }

  public var body: some View {
    let buttons = buttons
    let context = ButtonGroupContext(
      shape: variant == .toolbar ? .toolbar : .joined, isFirst: true,
      isPrimary: !buttons.isEmpty && buttons.allSatisfy { $0.role == .primary })
    ButtonGroupLayout(joined: context.shape == .joined) {
      ButtonGroupCap(context: context, isLeading: true)
        .layoutPriority(ButtonGroupCap.priority)
      ButtonGroupChildren(content: content, context: context)
      ButtonGroupCap(context: context, isLeading: false)
        .layoutPriority(ButtonGroupCap.priority)
    }
  }

  /// The buttons `content` as one control named `label`.
  public init(label: String? = nil, @ViewBuilder content: () -> Content) {
    self.label = label
    self.content = content()
  }

  /// These buttons as one control when `split` is true: the main action, then the button
  /// that opens its menu. A split group stays split in every ``ButtonsStyle``.
  public func split(_ split: Bool = true) -> Self {
    setting(\.isSplit, split)
  }

  /// These buttons all at `size`, winning over their own. `.xs` is the small size and `.lg`
  /// the standard one.
  @_spi(Kinds) public func controlSize(_ size: ControlSize) -> Self {
    setting(\.controlSize, size.cappedAtStandard)
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.buttonsStyle
    wording = environment.wording
  }
}

// MARK: - Interaction

extension Buttons {
  /// The buttons of the group, in the order it draws them; a menu is none.
  private var buttons: [Button] {
    entries.filter { !$0.isMenuRow }.map(\.button)
  }

  private var entries: [ButtonEntry] {
    ButtonEntry.entries(in: content)
  }

  /// The key of each button that is enabled, whether or not the group still draws it; the
  /// key legend leaves out the ones a button draws itself.
  package var keyBindings: [KeyDeclaration] {
    ButtonEntry.keyBindings(of: entries)
  }

  package var ownedKeys: [KeyPattern] {
    ButtonEntry.ownedKeys(of: entries)
  }

  /// A group scrolled out of sight keeps the keys of its buttons, as each button does,
  /// declaring each once.
  package var keepsKeysWhileScrolledAway: Bool {
    true
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    ButtonEntry.press(event, in: entries)
  }
}

extension Buttons: ButtonHosting {
  func _visitHostedChildren(_ visit: (any View) -> Void) {
    visitHosted(content, visit)
  }
}

// MARK: - Children

/// The buttons of a group, each with the group's context in its environment so it draws
/// without caps of its own; the first and only the first is `isFirst`.
struct ButtonGroupChildren<Content: View>: View, _SlotMarker, _ViewList {
  typealias Body = Never

  /// The place of a button inside a list among the group's children.
  private struct NestedSlot: Hashable {
    var outer: _ViewSlot
    var inner: _ViewSlot
  }

  var content: Content
  var context: ButtonGroupContext

  var name: String? { nil }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    var isFirst = true
    func emit(_ child: _ViewChild, slot: _ViewSlot) {
      if let list = child.view as? any _ViewList {
        // A list among the children, such as a `ForEach`, is as many buttons as it holds,
        // and only the very first of them is the group's first.
        list._visitChildren(
          in: child.environment, environmentOverrides: child.environmentOverrides
        ) { inner in
          emit(inner, slot: .id(AnyHashable(NestedSlot(outer: slot, inner: inner.slot))))
        }
        return
      }
      var context = context
      context.isFirst = isFirst
      isFirst = false
      var button = _ViewChild(
        slot: slot, view: child.view, environment: child.environment,
        environmentOverrides: child.environmentOverrides)
      button.environment.buttonGroup = context
      button.environmentOverrides += [.keyPath(\EnvironmentValues.buttonGroup)]
      visit(button)
    }
    _visitLayoutChildren(
      content, in: environment, environmentOverrides: environmentOverrides
    ) { child in
      emit(child, slot: child.slot)
    }
  }
}

/// One end of a group: its cap, which the group never drops.
struct ButtonGroupCap: View {
  /// Above every button's priority, so the caps are the last to go.
  static let priority = 1_000_000

  var context: ButtonGroupContext
  var isLeading: Bool

  var body: some View {
    EnvironmentReader { environment in
      cells(in: environment)
    }
  }

  /// The cap in `environment`. On a fill that reverse video paints, a reversed group draws
  /// without it, as its buttons do, between brackets.
  private func cells(in environment: EnvironmentValues) -> ButtonCells {
    let look: ButtonLook =
      !environment.isEnabled ? .disabled : context.isPrimary ? .primary : .standard
    var palette = ButtonPalette.make(look, group: context, roles: environment.styleRoles)
    let unreverses = palette.unreverses(look, in: environment)
    if unreverses {
      palette = palette.unreversed()
    }
    let ends = palette.ends(in: environment.charset, bracketed: unreverses)
    return ButtonCells(
      runs: [
        isLeading
          ? ButtonRun(text: ends.caps.leading, style: ends.leading)
          : ButtonRun(text: ends.caps.trailing, style: ends.trailing)
      ],
      clearsReverse: unreverses)
  }
}
