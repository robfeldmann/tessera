import TesseraCore
import TesseraLayout

/// Buttons drawn as one control (`buttons`): joined, split, or a toolbar well.
///
/// The group is a row of its buttons between two caps that drops buttons like a priority
/// row, and draws a divider only between the buttons it keeps. It takes no focus and
/// sends no event of its own: each button keeps its key, its `click`, its variant and its
/// state, and draws without caps of its own, the group closing them in one pair. When the
/// width offered is less than the group's natural width it drops whole buttons, the lowest
/// layout priority first and, among equals, the trailing one first, and never narrows or
/// wraps one. The group stays visible, so it declares the keys of its buttons: a button
/// that lost its place keeps its key, and the key legend lists it.
@_spi(Kinds) public struct Buttons<Content: View>: InteractiveKind {
  package static var role: String { "buttons" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("controlSize", \.controlSize),
      KindProp("label", \.label),
    ]
  }

  /// How the buttons are drawn together.
  public var variant: ButtonsVariant?
  /// The size of every button, winning over their own.
  public var controlSize: ControlSize?
  /// The group's accessible name.
  public var label: String?

  private let content: Content

  public var body: some View {
    let buttons = buttons
    let context = ButtonGroupContext(
      shape: variant == .toolbar ? .toolbar : .joined, isFirst: true,
      isPrimary: !buttons.isEmpty && buttons.allSatisfy { $0.variant == .primary })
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

  /// These buttons drawn as `variant`.
  public func variant(_ variant: ButtonsVariant) -> Self {
    setting(\.variant, variant)
  }

  /// These buttons all at `size`, winning over their own.
  public func controlSize(_ size: ControlSize) -> Self {
    setting(\.controlSize, size)
  }
}

// MARK: - Interaction

extension Buttons {
  /// The buttons of the group, in the order it draws them.
  private var buttons: [Button] {
    entries.map(\.button)
  }

  private var entries: [(button: Button, help: String?)] {
    ButtonGroupChildren.entries(in: content)
  }

  /// The key of each button that is enabled, whether or not the group still draws it; the
  /// key legend leaves out the ones a button draws itself.
  package var keyBindings: [KeyDeclaration] {
    entries.enumerated().compactMap { index, entry in
      entry.button.keyBindings(help: entry.help).first.map {
        KeyDeclaration($0.key, label: $0.label, event: Self.press(index))
      }
    }
  }

  /// The event a button's key sends the group: its `click`, with the button's place.
  private static func press(_ index: Int) -> DescribedEvent {
    DescribedEvent(name: Button.click.name, value: .integer(index))
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    guard event.name == Button.click.name, case .integer(let index)? = event.value else {
      return .ignored
    }
    let buttons = buttons
    guard buttons.indices.contains(index) else {
      return .ignored
    }
    return buttons[index].press()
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

  /// The buttons `content` holds with the tooltip each is given, looking through the
  /// modifiers around each.
  static func entries(in content: Content) -> [(button: Button, help: String?)] {
    var found: [(button: Button, help: String?)] = []
    _visitLayoutChildren(content, in: EnvironmentValues(), environmentOverrides: []) {
      collect($0.view, help: nil, into: &found)
    }
    return found
  }

  private static func collect(
    _ view: any View, help: String?, into found: inout [(button: Button, help: String?)]
  ) {
    let help = view.modifierProps.help ?? help
    if let button = view as? Button {
      found.append((button, help))
    } else if let structural = view as? any _StructuralView {
      structural._visitChildren(in: EnvironmentValues(), environmentOverrides: []) {
        collect($0.view, help: help, into: &found)
      }
    }
  }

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
      let look: ButtonLook = context.isPrimary ? .primary : .standard
      let palette = ButtonPalette.make(
        look, group: context, roles: environment.styleRoles)
      let caps = CapShape.squared.caps(in: environment.charset)
      ButtonCells(
        runs: [
          ButtonRun(
            text: isLeading ? caps.leading : caps.trailing,
            style: caps.inFill ? palette.caps : palette.bracket)
        ])
    }
  }
}
