import TesseraCore

/// A horizontal hairline, one line tall, that may carry a label (`rule`): a divider, a note
/// row, or a pinned transcript marker.
///
/// The `end` slot is drawn at the end of the rule.
@_spi(Kinds) public struct Rule<End: View>: KindView {
  package static var role: String { "rule" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("label", \.label),
      KindProp("icon", \.icon),
      KindProp("time", \.time),
    ]
  }

  /// The rule's look.
  public var variant: RuleVariant?
  /// The label on the rule.
  public var label: Spans?
  /// The icon before the label.
  public var icon: IconName?
  /// The time after the label.
  public var time: String?

  private let end: End

  package var descriptionLabel: String? { label?.plainText }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {
      Slot("end", end)
    }
  }

  /// A rule labelled `label`, with `icon` before the label and `time` after it, and `end` at
  /// its end.
  public init(
    _ label: (any SpansConvertible)? = nil,
    icon: IconName? = nil,
    time: String? = nil,
    @ViewBuilder end: () -> End
  ) {
    self.label = label?.spans
    self.icon = icon
    self.time = time
    self.end = end()
  }

  /// This rule's look.
  public func variant(_ variant: RuleVariant) -> Self {
    setting(\.variant, variant)
  }
}

extension Rule where End == EmptyView {
  /// A rule labelled `label`, with `icon` before the label and `time` after it.
  public init(
    _ label: (any SpansConvertible)? = nil,
    icon: IconName? = nil,
    time: String? = nil
  ) {
    self.init(label, icon: icon, time: time) {}
  }
}
