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

/// Sets props of ``CommonProps`` for the view it holds.
private struct _CommonPropsModifier<Content: View, Value: Hashable>:
  View, _StructuralView
{
  typealias Body = Never

  let content: Content
  let values: [WritableKeyPath<CommonProps, Value?>: Value?]

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [String],
    _ visit: (_ViewChild) -> Void
  ) {
    var props = environment.commonProps
    for (keyPath, value) in values {
      props[keyPath: keyPath] = value
    }
    var resolved = environment
    resolved.nodeProps = props == CommonProps() ? nil : props
    visit(
      _ViewChild(
        slot: .index(0),
        view: content,
        environment: resolved,
        environmentOverrides: environmentOverrides + ["\\EnvironmentValues.commonProps"]
      )
    )
  }
}

extension View {
  private func setting<Value: Hashable>(
    _ values: [WritableKeyPath<CommonProps, Value?>: Value?]
  ) -> some View {
    _CommonPropsModifier(content: self, values: values)
  }

  /// This view with `role`, a name of the program's own for its style sheet. Use names
  /// under the program's id, such as `myplugin.row`.
  @_spi(Kinds)
  public func role(_ role: String) -> some View {
    setting([\.role: role])
  }

  /// This view with its chrome in `tone`'s color, or the default's when `tone` is `nil`.
  @_spi(Kinds)
  public func tone(_ tone: Tone?) -> some View {
    setting([\.tone: tone])
  }

  /// This view with `mark` drawn over it for a drag in progress, or none when `mark` is
  /// `nil`.
  @_spi(Kinds)
  public func mark(_ mark: Mark?) -> some View {
    setting([\.mark: mark])
  }

  /// This view with `text` as its tooltip.
  @_spi(Kinds)
  public func help(_ text: String) -> some View {
    setting([\.help: text])
  }

  /// This view with `label` as its accessible name, for a view that shows no text.
  @_spi(Kinds)
  public func accessibilityLabel(_ label: String) -> some View {
    setting([\.accessibilityLabel: label])
  }

  /// This view linked to `link`, which opening or copying the view uses.
  @_spi(Kinds)
  public func link(_ link: String) -> some View {
    setting([\.link: link])
  }

  /// This view taking `grow` shares of the free space along its row or column.
  @_spi(Kinds)
  public func grow(_ grow: Double = 1) -> some View {
    setting([\.grow: grow])
  }

  /// This view giving up `shrink` shares of the space its row or column lacks.
  @_spi(Kinds)
  public func shrink(_ shrink: Double = 1) -> some View {
    setting([\.shrink: shrink])
  }

  /// This view's size along its row or column before it grows or shrinks.
  @_spi(Kinds)
  public func basis(_ basis: Basis) -> some View {
    setting([\.basis: basis])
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
    let bounds: [WritableKeyPath<CommonProps, Extent?>: Extent?] = [
      \.minWidth: minWidth, \.minHeight: minHeight,
      \.maxWidth: maxWidth, \.maxHeight: maxHeight,
    ]
    return setting(bounds.filter { $0.value != nil })
  }
}
