import TesseraTerminalANSI
import TesseraTerminalBuffer

private struct DefaultStyleKey: EnvironmentKey {
  static let defaultValue = Style()
}

private struct StyleRolesKey: EnvironmentKey {
  static let defaultValue = StyleRoles()
}

extension EnvironmentValues {
  /// The style text-drawing views inherit: each attribute a view's own style leaves unset
  /// comes from here, set by the nearest ancestor that set it.
  public var defaultStyle: Style {
    get { self[DefaultStyleKey.self] }
    set { self[DefaultStyleKey.self] = newValue }
  }

  /// Whether the terminal's background is light or dark.
  public var colorScheme: ColorScheme {
    styleRoles.scheme
  }

  /// Every role resolved for the terminal's colours, with this subtree's overrides.
  package var styleRoles: StyleRoles {
    get { self[StyleRolesKey.self] }
    set { self[StyleRolesKey.self] = newValue }
  }
}

extension Style {
  /// This inherited style under `explicit`: each colour `explicit` sets, each attribute it
  /// turns on, its underline, and its link win; everything else stays as inherited.
  package func merging(_ explicit: Style) -> Style {
    var merged = self
    if explicit.foreground != .default {
      merged.foreground = explicit.foreground
    }
    if explicit.background != .default {
      merged.background = explicit.background
    }
    merged.attributes.formUnion(explicit.attributes)
    if explicit.underlineStyle != .none {
      merged.underlineStyle = explicit.underlineStyle
    }
    if explicit.underlineColor != .default {
      merged.underlineColor = explicit.underlineColor
    }
    if let hyperlink = explicit.hyperlink {
      merged.hyperlink = hyperlink
    }
    if let fillEnd = explicit.fillEnd {
      merged.fillEnd = fillEnd
    }
    return merged
  }
}

/// One change a style modifier makes to the environment of its content.
package enum StyleEdit: Equatable, Sendable {
  /// Turns `attribute` on or off in the inherited style.
  case attribute(TextAttributes, Bool)
  /// Sets the inherited foreground.
  case foreground(Color)
  /// Merges every attribute a whole style supplies.
  case merge(Style)
  /// Merges a style as the base of a ring's title, and records the result as
  /// ``EnvironmentValues/ringTitleBase``.
  case ringTitle(Style)
  /// Overrides the `accent` role, which moves the selection fill with it.
  case tint(Color)
  /// Turns a single underline on or off in the inherited style.
  case underline(Bool)

  func apply(to environment: inout EnvironmentValues) {
    switch self {
    case .attribute(let attribute, let isOn):
      if isOn {
        environment.defaultStyle.attributes.insert(attribute)
      } else {
        environment.defaultStyle.attributes.remove(attribute)
      }
    case .foreground(let color):
      environment.defaultStyle.foreground = color
    case .merge(let style):
      environment.defaultStyle = environment.defaultStyle.merging(style)
    case .ringTitle(let style):
      environment.defaultStyle = environment.defaultStyle.merging(style)
      environment.ringTitleBase = environment.defaultStyle
    case .tint(let color):
      environment.styleRoles.tint(color)
    case .underline(let isOn):
      environment.defaultStyle.underlineStyle = isOn ? .single : .none
    }
  }
}

/// A wrapper that changes the inherited style or a role for its content and adds nothing
/// else: no geometry, no state, no input handling.
package struct _StyleModifier<Content: View>: View, _StructuralView {
  package typealias Body = Never

  package let content: Content
  package let edit: StyleEdit

  package init(content: Content, edit: StyleEdit) {
    self.content = content
    self.edit = edit
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    _visitChildren(
      in: environment, environmentOverrides: environmentOverrides, reusing: nil, visit)
  }
}

extension _StyleModifier: _ContentReplacingModifier {
  package var _content: any View {
    content
  }

  package func _replacingContent(with content: some View) -> any View {
    _StyleModifier<_>(content: content, edit: edit)
  }
}

extension _StyleModifier: _EquatableEnvironmentModifier {
  package var environmentOverrideKeyPath: AnyKeyPath {
    switch edit {
    case .tint: \EnvironmentValues.styleRoles
    default: \EnvironmentValues.defaultStyle
    }
  }

  package func _hasSameEnvironmentOverride(
    as other: any _EquatableEnvironmentModifier
  ) -> Bool {
    environmentOverrideKeyPath == other.environmentOverrideKeyPath
      && other._isEnvironmentOverrideValueEqual(to: edit)
  }

  package func _isEnvironmentOverrideValueEqual(to other: Any) -> Bool {
    (other as? StyleEdit) == edit
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    reusing resolvedEnvironment: EnvironmentValues?,
    _ visit: (_ViewChild) -> Void
  ) {
    let childEnvironment: EnvironmentValues
    if let resolvedEnvironment {
      childEnvironment = resolvedEnvironment
    } else {
      var resolved = environment
      edit.apply(to: &resolved)
      childEnvironment = resolved
    }
    visit(
      _ViewChild(
        slot: .index(0),
        view: content,
        environment: childEnvironment,
        environmentOverrides: environmentOverrides
          + [.keyPath(environmentOverrideKeyPath)]
      )
    )
  }
}

extension View {
  /// Draws the content's text in `color` unless a descendant sets its own.
  public func foreground(_ color: Color) -> some View {
    _StyleModifier(content: self, edit: .foreground(color))
  }

  /// Turns bold on, or with `false` off, for the content's text.
  public func bold(_ isOn: Bool = true) -> some View {
    _StyleModifier(content: self, edit: .attribute(.bold, isOn))
  }

  /// Turns italic on, or with `false` off, for the content's text.
  public func italic(_ isOn: Bool = true) -> some View {
    _StyleModifier(content: self, edit: .attribute(.italic, isOn))
  }

  /// Turns a single underline on, or with `false` off, for the content's text.
  public func underline(_ isOn: Bool = true) -> some View {
    _StyleModifier(content: self, edit: .underline(isOn))
  }

  /// Merges every colour and attribute `style` sets into the style the content inherits.
  public func style(_ style: Style) -> some View {
    _StyleModifier(content: self, edit: .merge(style))
  }

  /// Draws the content's `accent` role, and the selection fill made from it, in `color`.
  public func tint(_ color: Color) -> some View {
    _StyleModifier(content: self, edit: .tint(color))
  }
}
