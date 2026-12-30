import TesseraCore

/// The button over what a view can copy, with its key `c`. While it has a
/// `confirmation` it reads `done` behind a check mark where `room` cells hold that, and else the mark alone, as wide as
/// it was. Where the edge of the view would cut the mark, it stays as it was.
struct CopyButton: View {
  var label: String
  var done: String
  var text: String
  /// What the legend says while the button reads `done`, or `nil` while it does not.
  var confirmation: KeyDeclaration.Confirmation?
  /// The cells the button may take without cutting, covering or moving anything.
  var room: Int
  /// Where the view that holds the button was laid out.
  var laidOut: LaidOutGeometry?
  /// The cells of that view after the button's last one.
  var after = 0
  /// The cells before the button where that view is too narrow for both, or `nil` where
  /// they are not known, which counts the button as cut.
  var before: Int?
  /// Whether the button shows the focus of the view that holds it.
  var isFocused = false

  var body: some View {
    EnvironmentReader { environment in
      button(in: environment)
    }
  }

  private func button(in environment: EnvironmentValues) -> Button {
    let resting = configured(Button(label))
    guard let confirmation else {
      return resting
    }
    var said = configured(Button(done, icon: .check))
    said.legendTitle = label
    said.confirmation = confirmation
    if said.width(in: environment) <= room {
      return said
    }
    // A label shorter than the mark stays: the mark would take more cells than it has.
    let mark = IconName.check.glyph(in: environment.charset).text
    let blank = cellWidth(of: label) - cellWidth(of: mark)
    // The first cap of the button stands before the mark.
    let cells = cellWidth(of: mark) + 1
    guard blank >= 0, shows(cells, of: resting.width(in: environment)) else {
      return resting
    }
    var marked = configured(Button(mark + String(repeating: " ", count: blank)))
    marked.legendTitle = said.legendTitle
    marked.confirmation = said.confirmation
    return marked
  }

  /// Whether the first `cells` of a button `width` cells wide are in sight; also while
  /// none of the view is.
  private func shows(_ cells: Int, of width: Int) -> Bool {
    guard let laidOut, laidOut.visible.size.columns > 0 else {
      return true
    }
    let end = laidOut.size.columns - after
    let first = max(end - width, before ?? end - width)
    let seen = laidOut.visible.origin.column
    return seen <= first && first + cells <= seen + laidOut.visible.size.columns
  }

  private func configured(_ button: Button) -> Button {
    button.keyboardShortcut("c").ownStyle(.automatic).copying(text)
      .focusedByHolder(isFocused)
  }
}
