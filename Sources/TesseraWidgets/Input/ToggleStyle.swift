import TesseraCore

/// How a ``Toggle`` draws: its label, its hint and its state, from the values
/// ``ToggleStyleConfiguration`` gives it.
///
/// Tessera's own styles are ``automatic``, ``switch``, ``compactSwitch``, ``checkbox`` and
/// ``segmented``. A program writes one of its own to draw a toggle its own way, and sets it
/// with ``TesseraCore/View/toggleStyle(_:)`` as it sets those:
///
/// ```swift
/// struct LampToggleStyle: ToggleStyle, Equatable {
///   func makeBody(configuration: Configuration) -> some View {
///     let marksLamp = configuration.isFocused && configuration.label == nil
///     VStack(alignment: .leading, spacing: 0) {
///       HStack(alignment: .top, spacing: 1) {
///         Text(configuration.isMixed ? "-" : configuration.isOn ? "●" : "○")
///           .bold(marksLamp)
///           .underline(marksLamp)
///         if let label = configuration.label {
///           Text(label)
///             .bold(configuration.isFocused)
///             .underline(configuration.isFocused)
///         }
///         if !configuration.isEnabled {
///           Text("(off limits)")
///         }
///       }
///       if let hint = configuration.hint {
///         Text(hint).italic()
///       }
///     }
///   }
/// }
///
/// extension ToggleStyle where Self == LampToggleStyle {
///   static var lamp: Self { Self() }
/// }
///
/// Toggle("Recording", isOn: $isRecording)
///   .toggleStyle(.lamp)
/// ```
///
/// Declare the style `Equatable`. One that is not counts as a new style at every update, so
/// everything below the view it is set on is drawn again.
///
/// A style draws and nothing more. The toggle keeps the focus, Space and Enter, a click
/// anywhere on the drawing and what it describes, the same for every style, and it is as
/// large as the drawing. A button, an input or another toggle in the drawing takes no focus,
/// key or click, and draws as disabled while the toggle is.
///
/// To add to one of Tessera's looks, draw it with its own `makeBody(configuration:)`:
///
/// ```swift
/// struct FramedToggleStyle: ToggleStyle, Equatable {
///   func makeBody(configuration: Configuration) -> some View {
///     BuiltInToggleStyle.switch.makeBody(configuration: configuration)
///       .border()
///   }
/// }
/// ```
///
/// The look then draws all it knows of the toggle: a mixed state, the names
/// ``Toggle/labels(off:on:)`` gave the sides, and a reason in its own style. It is a drawing
/// like any other, so a ``segmented`` look has no sides to press there and no arrow keys: a
/// click on either side asks for the other state.
///
/// A ``Toggle`` written in the drawing gets only what the style gives it. It draws in the
/// ``automatic`` style unless the style sets another there, and shows the focus of the
/// toggle it stands in. Never set the style that draws it, which would draw without end.
@_spi(Kinds) public protocol ToggleStyle {
  /// The view that draws the toggle.
  associatedtype Body: View

  /// What the style draws.
  typealias Configuration = ToggleStyleConfiguration

  /// The drawing of a toggle with the values of `configuration`, in the size the toggle is
  /// offered.
  @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

extension ToggleStyle {
  /// ``makeBody(configuration:)`` as a toggle holds it.
  ///
  /// What a program's style draws takes no input, so that the toggle around it gets it all.
  /// The views in it draw in the automatic style, or a style that holds a toggle would draw
  /// itself without end, as disabled while the toggle is, and a toggle among them with the
  /// focus of the one around it, which it cannot take. A described surface is sent none of
  /// them.
  func drawing(of configuration: Configuration) -> AnyView {
    let drawing = makeBody(configuration: configuration)
    if self is BuiltInToggleStyle {
      return AnyView(drawing)
    }
    return AnyView(
      drawing
        .environment(\.toggleStyle, BuiltInToggleStyle.automatic)
        .environment(\.disablesContent, !configuration.isEnabled)
        .environment(\.drawsToggleFocus, configuration.isFocused)
        .environment(\.isStyleDrawing, true)
        .inert())
  }
}

/// What a ``ToggleStyle`` draws: the state of one toggle, to read and not to change.
@_spi(Kinds) public struct ToggleStyleConfiguration {
  /// The toggle's own label; `nil` when it has none, as in a ``Field`` that draws one.
  public let label: String?
  /// Whether the toggle is on; `false` while it is mixed.
  public let isOn: Bool
  /// Whether the values the toggle stands for differ, which the drawing must show, and not
  /// as off.
  public let isMixed: Bool
  /// Whether the toggle has the focus, which the drawing must show.
  public let isFocused: Bool
  /// Whether the toggle can be used; the drawing must show when it cannot.
  public let isEnabled: Bool
  /// The names of the two sides, off first, for the style that draws them.
  let sideWords: ToggleLabels
  /// The hint, or the reason while disabled, in its style.
  let note: ControlNote?

  /// The line to draw with the toggle: its hint, or the reason while it is disabled.
  public var hint: String? {
    note?.text
  }
}

/// The looks Tessera draws a ``Toggle`` in: ``ToggleStyle/automatic``, ``ToggleStyle/switch``,
/// ``ToggleStyle/compactSwitch``, ``ToggleStyle/checkbox`` and ``ToggleStyle/segmented``.
@_spi(Kinds) public struct BuiltInToggleStyle: Equatable, Sendable, ToggleStyle {
  enum Look {
    case automatic
    case checkbox
    case compactSwitch
    case segmented
    case `switch`

    /// Whether the box stands before the label, and the toggle hugs the two.
    var leadsWithBox: Bool {
      self == .checkbox || self == .compactSwitch
    }
  }

  let look: Look

  public func makeBody(configuration: Configuration) -> some View {
    ToggleLeaf(look: look, configuration: configuration)
  }
}

@_spi(Kinds)
extension ToggleStyle where Self == BuiltInToggleStyle {
  // swiftformat:sort:begin
  /// The label at the start of the row and the switch at its end, as in a list of settings.
  public static var `switch`: Self { Self(look: .switch) }
  /// A switch, or the word `true` or `false` where a ``Field`` draws the label and the
  /// toggle has none of its own.
  public static var automatic: Self { Self(look: .automatic) }

  /// A box in square brackets and then its label, no wider than they and the line under
  /// them need, for the answers of a form and for a group of choices that do not exclude
  /// each other.
  public static var checkbox: Self { Self(look: .checkbox) }

  /// The switch and then its label, no wider than they and the line under them need, for
  /// dense lists and toolbars.
  public static var compactSwitch: Self { Self(look: .compactSwitch) }

  /// Two named sides, off first, for a setting whose sides need names.
  /// ``Toggle/labels(off:on:)`` names them.
  public static var segmented: Self { Self(look: .segmented) }
  // swiftformat:sort:end
}

private enum ToggleStyleKey: EnvironmentKey {
  static var defaultValue: any ToggleStyle { BuiltInToggleStyle.automatic }
}

private enum DrawsToggleFocusKey: EnvironmentKey {
  static var defaultValue: Bool { false }
}

extension EnvironmentValues {
  /// Whether the toggles here are the drawing of one that has the focus, and show it.
  var drawsToggleFocus: Bool {
    get { self[DrawsToggleFocusKey.self] }
    set { self[DrawsToggleFocusKey.self] = newValue }
  }

  /// How the toggles here draw.
  package var toggleStyle: any ToggleStyle {
    get { self[ToggleStyleKey.self] }
    set { self[ToggleStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the toggles in this view draw: one toggle, a form, or a whole screen.
  ///
  /// Each toggle takes the style of the nearest `toggleStyle(_:)` above it;
  /// ``ToggleStyle/automatic`` is the default. `style` is one of Tessera's own or one the
  /// program wrote, as ``ToggleStyle`` shows. A style is not part of a toggle, so the
  /// modifiers that belong to ``Toggle`` come before it.
  ///
  /// ```swift
  /// VStack {
  ///   Toggle("Wrap text", isOn: $settings.wrapsText)
  ///   Toggle("Theme", isOn: $settings.isDark)
  ///     .labels(off: "Light", on: "Dark")
  ///     .toggleStyle(.segmented)
  /// }
  /// .toggleStyle(.compactSwitch)
  /// ```
  @_spi(Kinds)
  public func toggleStyle(_ style: some ToggleStyle) -> some View {
    environment(\.toggleStyle, style)
  }
}
