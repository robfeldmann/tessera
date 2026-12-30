import TesseraCore
import TesseraLayout

extension Box where Title == Text {
  /// Creates a box around `content` with a text title: one line, cut at a word when the top
  /// edge is too short for it.
  public init(
    title: String,
    border: BorderStyle = .rounded,
    @ViewBuilder content: () -> Content
  ) {
    self.init(border: border, content: content(), titleView: Text(title))
  }
}
