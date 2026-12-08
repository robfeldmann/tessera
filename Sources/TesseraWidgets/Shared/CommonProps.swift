import TesseraCore

/// The props every kind takes, as the modifiers above a view set them: a style role, a
/// tone, a mark, a tooltip, an accessible name, a link, and how the view shares the space
/// of its row or column.
///
/// A kind's body reads them from ``TesseraCore/EnvironmentValues/commonProps``. They
/// describe on the node the walk makes of the view, beside its description's props, each
/// under its modifier's name or, for `frame`, its parameter's. Of two modifiers that set
/// one prop, the one nearer the view wins, as an environment value does; `nil` sets the
/// prop back to none. They reach the view's own node alone, never its slots' content.
package struct CommonProps: Hashable, NodeProps {
  /// Each prop: its name and how to read it.
  package static var props: [KindProp<Self>] {
    [
      KindProp("role", \.role),
      KindProp("tone", \.tone),
      KindProp("mark", \.mark),
      KindProp("help", \.help),
      KindProp("accessibilityLabel", \.accessibilityLabel),
      KindProp("link", \.link),
      KindProp("grow", \.grow),
      KindProp("shrink", \.shrink),
      KindProp("basis", \.basis),
      KindProp("minWidth", \.minWidth),
      KindProp("minHeight", \.minHeight),
      KindProp("maxWidth", \.maxWidth),
      KindProp("maxHeight", \.maxHeight),
    ]
  }

  /// A name of the program's own for the view, for its style sheet.
  package var role: String?
  /// The color of the view's chrome.
  package var tone: Tone?
  /// A mark drawn over the view for a drag in progress.
  package var mark: Mark?
  /// The view's tooltip.
  package var help: String?
  /// The view's accessible name, for a view that shows no text.
  package var accessibilityLabel: String?
  /// What the view links to.
  package var link: String?
  /// The shares of free space the view takes along its row or column.
  package var grow: Double?
  /// The shares of missing space the view gives up along its row or column.
  package var shrink: Double?
  /// The view's size along its row or column before it grows or shrinks.
  package var basis: Basis?
  /// The view's least width.
  package var minWidth: Extent?
  /// The view's least height.
  package var minHeight: Extent?
  /// The view's greatest width.
  package var maxWidth: Extent?
  /// The view's greatest height.
  package var maxHeight: Extent?

  package var describedProps: [String: DescriptionValue] {
    var described: [String: DescriptionValue] = [:]
    for prop in Self.props {
      if let value = prop.value(self) {
        described[prop.name] = value
      }
    }
    return described
  }
}

extension EnvironmentValues {
  /// The props every kind takes, as the modifiers above the view set them for its node.
  package var commonProps: CommonProps {
    nodeProps as? CommonProps ?? CommonProps()
  }
}

/// Sets one prop of ``CommonProps`` for the view it holds: to `value`, or, when `value` is
/// `nil`, back to none unless the modifier leaves an unset prop as it was.
private struct _CommonPropsModifier<Content: View, Value: Hashable>:
  View, _EquatableEnvironmentModifier
{
  typealias Body = Never

  let content: Content
  let keyPath: WritableKeyPath<CommonProps, Value?>
  let value: Value?
  let keepsUnset: Bool

  var environmentOverrideKeyPath: AnyKeyPath {
    keyPath
  }

  func _hasSameEnvironmentOverride(as other: any _EquatableEnvironmentModifier) -> Bool {
    keyPath == other.environmentOverrideKeyPath
      && other._isEnvironmentOverrideValueEqual(to: value)
  }

  func _isEnvironmentOverrideValueEqual(to other: Any) -> Bool {
    guard let other = other as? Value? else {
      return false
    }
    return value == other
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [String],
    _ visit: (_ViewChild) -> Void
  ) {
    _visitChildren(
      in: environment,
      environmentOverrides: environmentOverrides,
      reusing: nil,
      visit
    )
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [String],
    reusing resolvedEnvironment: EnvironmentValues?,
    _ visit: (_ViewChild) -> Void
  ) {
    guard value != nil || !keepsUnset else {
      visit(
        _ViewChild(
          slot: .index(0),
          view: content,
          environment: environment,
          environmentOverrides: environmentOverrides
        )
      )
      return
    }
    let childEnvironment: EnvironmentValues
    if let resolvedEnvironment {
      childEnvironment = resolvedEnvironment
    } else {
      var props = environment.commonProps
      props[keyPath: keyPath] = value
      var resolved = environment
      resolved.nodeProps = props == CommonProps() ? nil : props
      childEnvironment = resolved
    }
    visit(
      _ViewChild(
        slot: .index(0),
        view: content,
        environment: childEnvironment,
        environmentOverrides: environmentOverrides
          + [EnvironmentValues.nodePropsOverrideName]
      )
    )
  }
}

extension View {
  private func setting<Value: Hashable>(
    _ keyPath: WritableKeyPath<CommonProps, Value?>,
    _ value: Value?,
    keepsUnset: Bool = false
  ) -> _CommonPropsModifier<Self, Value> {
    _CommonPropsModifier(
      content: self,
      keyPath: keyPath,
      value: value,
      keepsUnset: keepsUnset
    )
  }

  /// This view with `role`, a name of the program's own for its style sheet. Use names
  /// under the program's id, such as `myplugin.row`.
  @_spi(Kinds)
  public func role(_ role: String) -> some View {
    setting(\.role, role)
  }

  /// This view with its chrome in `tone`'s color, or the default's when `tone` is `nil`.
  @_spi(Kinds)
  public func tone(_ tone: Tone?) -> some View {
    setting(\.tone, tone)
  }

  /// This view with `mark` drawn over it for a drag in progress, or none when `mark` is
  /// `nil`.
  @_spi(Kinds)
  public func mark(_ mark: Mark?) -> some View {
    setting(\.mark, mark)
  }

  /// This view with `text` as its tooltip.
  @_spi(Kinds)
  public func help(_ text: String) -> some View {
    setting(\.help, text)
  }

  /// This view with `label` as its accessible name, for a view that shows no text.
  @_spi(Kinds)
  public func accessibilityLabel(_ label: String) -> some View {
    setting(\.accessibilityLabel, label)
  }

  /// This view linked to `link`, which opening or copying the view uses.
  @_spi(Kinds)
  public func link(_ link: String) -> some View {
    setting(\.link, link)
  }

  /// This view taking `grow` shares of the free space along its row or column.
  @_spi(Kinds)
  public func grow(_ grow: Double = 1) -> some View {
    setting(\.grow, grow)
  }

  /// This view giving up `shrink` shares of the space its row or column lacks.
  @_spi(Kinds)
  public func shrink(_ shrink: Double = 1) -> some View {
    setting(\.shrink, shrink)
  }

  /// This view's size along its row or column before it grows or shrinks.
  @_spi(Kinds)
  public func basis(_ basis: Basis) -> some View {
    setting(\.basis, basis)
  }

  /// This view's least and greatest sizes; a greatest height also clips it. A bound not
  /// given is left as it was.
  @_spi(Kinds)
  public func frame(
    minWidth: Extent? = nil,
    minHeight: Extent? = nil,
    maxWidth: Extent? = nil,
    maxHeight: Extent? = nil
  ) -> some View {
    setting(\.minWidth, minWidth, keepsUnset: true)
      .setting(\.minHeight, minHeight, keepsUnset: true)
      .setting(\.maxWidth, maxWidth, keepsUnset: true)
      .setting(\.maxHeight, maxHeight, keepsUnset: true)
  }
}
