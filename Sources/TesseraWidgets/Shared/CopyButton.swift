import TesseraCore

/// The button over what a view can copy, with its key `c`. While `isDone` it reads `done`
/// behind a check mark where `room` cells hold that, and else the mark alone, as wide as
/// it was. Where the edge of the view would cut the mark, it stays as it was.
struct CopyButton: View {
  var label: String
  var done: String
  var text: String
  var isDone: Bool
  /// The cells the button may take without cutting, covering or moving anything.
  var room: Int
  /// Where the view that holds the button was laid out.
  var laidOut: LaidOutGeometry?
  /// The cells of that view after the button's last one.
  var after = 0
  /// Whether the button shows the focus of the view that holds it.
  var isFocused = false

  var body: some View {
    EnvironmentReader { environment in
      button(in: environment)
    }
  }

  private func button(in environment: EnvironmentValues) -> Button {
    let resting = configured(Button(label))
    guard isDone else {
      return resting
    }
    let said = configured(Button(done, icon: .check))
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
    return configured(Button(mark + String(repeating: " ", count: blank)))
  }

  /// Whether the first `cells` of a button `width` cells wide are in sight; also while
  /// none of the view is.
  private func shows(_ cells: Int, of width: Int) -> Bool {
    guard let laidOut, laidOut.visible.size.columns > 0 else {
      return true
    }
    let first = laidOut.size.columns - after - width
    let seen = laidOut.visible.origin.column
    return seen <= first && first + cells <= seen + laidOut.visible.size.columns
  }

  private func configured(_ button: Button) -> Button {
    button.keyboardShortcut("c").ownStyle(.automatic).copying(text)
      .focusedByHolder(isFocused)
  }
}
