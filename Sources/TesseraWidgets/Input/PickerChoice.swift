@_spi(Kinds) import TesseraCore
import TesseraTerminalInput

/// The options of a picker that keeps them all in sight, radio buttons or segments: which
/// is chosen, which has the focus, and what a key or a press on them asks for.
///
/// The focus stands on the current option, which is the chosen one, so a key that moves the
/// focus chooses as well.
struct PickerChoice {
  /// What a press lands on.
  enum Target: Equatable {
    /// The picker's own label.
    case label
    /// The option at this place.
    case option(Int)
  }

  private static let press = "press"

  let options: [PickerMenuOption]
  private let wording: Wording

  /// The place of the chosen option; `nil` when no option has the text of the selection.
  let chosen: Int?

  /// The place of the option that shows the focus: the chosen one, or the first that can be
  /// chosen; `nil` when none can.
  var current: Int? {
    if let chosen, !options[chosen].isDisabled {
      return chosen
    }
    return first
  }

  /// The places of the first and the last option that can be chosen.
  var first: Int? { options.firstIndex { !$0.isDisabled } }
  var last: Int? { options.lastIndex { !$0.isDisabled } }

  init(selection: String?, options: [PickerMenuOption], wording: Wording) {
    self.options = options
    self.wording = wording
    chosen = selection.flatMap { text in options.firstIndex { $0.value == text } }
  }

  /// The event that asks for the option of `text`, which a terminal that draws its own
  /// controls sends too.
  private static func change(to text: String) -> DescribedEvent {
    DescribedEvent(name: "change", value: .string(text))
  }

  /// Whether `event` is a press on the picker, which asks for nothing before its release.
  static func isPress(_ event: DescribedEvent) -> Bool {
    event.name == press
  }

  /// The place of the option that can be chosen after `place`, or before it when
  /// `isForward` is false; `nil` when there is none.
  func option(after place: Int, isForward: Bool) -> Int? {
    isForward
      ? options.indices.first { $0 > place && !options[$0].isDisabled }
      : options.indices.last { $0 < place && !options[$0].isDisabled }
  }

  /// The keys that choose the option at `place`: `code` and, when it has one, its letter.
  func keys(
    _ code: KeyCode, _ place: Int, _ label: String? = nil, isListed: Bool = false,
    actsOnce: Bool = false
  ) -> [KeyDeclaration] {
    RowKeys.declarations(
      code, label: label ?? wording.legend.choose,
      event: Self.change(to: options[place].value), priority: .standard,
      isListed: isListed
    ).map { declaration in
      var declaration = declaration
      declaration.actsOnce = actsOnce
      return declaration
    }
  }

  /// The keys that choose without a move from `current`, and those that go to the ends.
  func fixedKeys(current: Int) -> [KeyDeclaration] {
    var fixed =
      keys(.home, first ?? current, "first") + keys(.end, last ?? current, "last")
      + keys(.character(" "), current, isListed: current != chosen, actsOnce: true)
    // Once there is a choice, Enter goes on to the program, which can send the form.
    if current != chosen {
      fixed += keys(.enter, current, actsOnce: true)
    }
    return fixed
  }

  /// What `pointer` asks for with `target` under it: a press on the label or on an option
  /// takes the focus, and its release on the same option chooses that.
  func event(for pointer: PointerEvent, on target: Target?) -> DescribedEvent? {
    switch pointer.kind {
    case .press(.left):
      switch target {
      case .label:
        return DescribedEvent(name: Self.press)
      case .option(let place) where !options[place].isDisabled:
        return DescribedEvent(name: Self.press, value: .string(options[place].value))
      case .option, nil:
        return nil
      }
    case .release(.left), .release(nil):
      guard pointer.isOnPressedView, case .option(let place)? = target,
        pointer.pressEvent?.name == Self.press,
        pointer.pressEvent?.value == .string(options[place].value)
      else {
        return nil
      }
      return Self.change(to: options[place].value)
    default:
      return nil
    }
  }
}
