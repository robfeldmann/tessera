import TesseraCore

/// Whether a control, a row or an action is dimmed and inert, and why: its `disabled`.
@_spi(Kinds) public enum Disabling: Hashable, PropValue, Sendable {
  /// Dimmed and inert, for this reason. Each kind says where its reason shows: under the
  /// control or its label, or as a tooltip. An empty reason counts as none.
  case reason(String)
  /// Dimmed and inert.
  case yes

  package static var propKinds: PropKinds { [.name, .record] }

  package static var names: Set<String> { ["yes"] }

  package static var fields: Set<String> { ["reason"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .reason(let reason): .record(["reason": .string(reason)])
    case .yes: .name("yes")
    }
  }
}

/// A kind with a `disabled` of its own, which the views around it can also disable.
protocol Disablable {
  var disabled: Disabling? { get set }
}

extension Disablable {
  /// This kind as it stands in `environment`: disabled where the views around it disable
  /// what stands there.
  func disabled(in environment: EnvironmentValues) -> Self {
    var drawn = self
    drawn.disabled = environment.disabling(disabled)
    return drawn
  }
}

private enum IsEnabledKey: EnvironmentKey {
  static let defaultValue = true
}

extension EnvironmentValues {
  /// Whether what stands here may be used: `false` inside
  /// ``TesseraCore/View/disabled(_:)``. A control draws itself disabled there,
  /// whatever its own `disabled` says.
  public var isEnabled: Bool {
    self[IsEnabledKey.self]
  }

  /// Disables what stands here. `false` leaves it as the views around left it, so the one
  /// further out wins.
  var disablesContent: Bool {
    get { !isEnabled }
    set { self[IsEnabledKey.self] = isEnabled && !newValue }
  }

  /// Undoes what the views around disabled, for what stands here: the way out of a window
  /// works though the view that declares the window is disabled.
  var restoresEnabled: Bool {
    get { isEnabled }
    set { self[IsEnabledKey.self] = isEnabled || newValue }
  }

  /// `disabled`, or ``Disabling/yes`` where the views around disable what stands here.
  func disabling(_ disabled: Disabling?) -> Disabling? {
    isEnabled ? disabled : disabled ?? .yes
  }
}

extension View {
  /// Every control in this view dimmed and inert while `disabled` is true: a field, a form
  /// or one control. `false` inside disabled content leaves it disabled. Text and other
  /// content keep their look; a view of your own reads
  /// ``TesseraCore/EnvironmentValues/isEnabled`` to draw itself disabled.
  ///
  /// A control with a `disabled(_:)` of its own, such as ``Button``, takes that one where it
  /// is written on the control itself, and keeps its type.
  ///
  /// A scroll view inside disabled content is inert too, so it does not scroll. To disable
  /// what a scroll view holds and leave it scrolling, disable the content instead:
  /// `ScrollView { form.disabled() }`.
  public func disabled(_ disabled: Bool = true) -> some View {
    environment(\.disablesContent, disabled).inertAsDisabled(disabled)
  }
}
