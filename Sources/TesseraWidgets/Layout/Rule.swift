import TesseraCore

/// A horizontal hairline, one line tall, that may carry a label (`rule`): a divider, a note
/// row, or a pinned transcript marker.
///
/// The `end` slot is drawn at the end of the rule.
package struct Rule<End: View>: KindView {
  package static var role: String { "rule" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("label", \.text),
      KindProp("icon", \.icon),
      KindProp("time", \.time),
    ]
  }

  /// The rule's look.
  package var variant: RuleVariant?
  /// The label on the rule.
  package var text: Spans?
  /// The icon before the label.
  package var icon: IconName?
  /// The time after the label.
  package var time: String?

  private let end: End

  package var label: String? { text?.plainText }

  package var body: some View {
    FallbackBox(Self.role, title: label) {
      Slot("end", end)
    }
  }

  /// A rule labelled `label`, with `icon` before the label and `time` after it, and `end` at
  /// its end.
  package init(
    _ label: (any SpansConvertible)? = nil,
    icon: IconName? = nil,
    time: String? = nil,
    @ViewBuilder end: () -> End
  ) {
    text = label?.spans
    self.icon = icon
    self.time = time
    self.end = end()
  }

  /// This rule's look.
  package func variant(_ variant: RuleVariant) -> Self {
    setting(\.variant, variant)
  }
}

extension Rule where End == EmptyView {
  /// A rule labelled `label`, with `icon` before the label and `time` after it.
  package init(
    _ label: (any SpansConvertible)? = nil,
    icon: IconName? = nil,
    time: String? = nil
  ) {
    self.init(label, icon: icon, time: time) {}
  }
}
