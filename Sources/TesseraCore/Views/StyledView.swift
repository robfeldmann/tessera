/// A described view whose look comes from a style in the environment, such as
/// `buttonStyle(_:)`, and shows in more than its drawing, or that says words of its own, which
/// come from ``EnvironmentValues/wording`` and name its keys and parts too.
///
/// The view stores the style or the wording, and the graph writes the one its node's environment holds
/// there before the graph reads the view, so the body, ``DescribedView/declaredKeys``,
/// ``DescribedView/pointerInterest`` and ``DescribedView/viewDescription`` all read it as
/// a stored property. The value the app builds holds the default, which is all a reader
/// outside the graph sees. A container that reads a child's look before the graph holds
/// the child resolves it from that child's environment, not from the child's stored style.
///
/// The style costs no node of its own, where an ``EnvironmentReader`` around the view
/// costs two for each view that has one. It is for a view that is itself described; a view
/// that chooses between described views by its style reads the style in its body.
package protocol StyledView: DescribedView {
  /// Stores the view's style in `environment`, the environment of the view's node.
  ///
  /// The graph calls this for each value of the view it is given, ahead of comparing it
  /// with the last, so it only copies values.
  mutating func takeStyle(from environment: EnvironmentValues)
}
