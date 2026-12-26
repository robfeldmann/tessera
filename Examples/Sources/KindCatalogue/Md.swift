import Tessera
@_spi(Kinds) import TesseraWidgets

// The states of `md` that its design page draws: Noor's report on Harbour Lights, the
// exercise it answers, and the keeper's log.

extension TextPage {
  /// A table that fits, one too wide for a phone, a block of code with a long line, a field,
  /// and under them the keys that no view took, in order.
  @MainActor
  package final class DrivenMd: Application {
    private var leftOver: [String] = []

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Md(HarbourPages.lamps)
        Md(HarbourPages.log)
        Md(HarbourPages.beam)
        Input()
        Text("left over: \(leftOver.joined(separator: " "))")
      }
      .syntaxHighlighter(DrawHighlighter())
    }

    package init() {}

    package func apply(_ event: InputEvent) {
      guard case .key(let key) = event else {
        return
      }
      switch key.code {
      case .character(let character): leftOver.append(String(character))
      case .left: leftOver.append("Left")
      case .right: leftOver.append("Right")
      default: break
      }
    }
  }

  /// The states the page of `md` draws, by name.
  static var mdStates: [KindState] {
    [
      KindState("md", "blocks") { mdSample(HarbourPages.exercise) },
      KindState("md", "fence") {
        mdSample(HarbourPages.loop).syntaxHighlighter(DrawHighlighter())
      },
      KindState("md", "growing") {
        mdSample(HarbourPages.unfinished).syntaxHighlighter(DrawHighlighter())
      },
      KindState("md", "minimum") { mdSample(HarbourPages.brief) },
      KindState("md", "report") {
        mdSample(HarbourPages.report)
          .marks([
            TextSpan(
              "My program works for every harbour in the file.",
              style: Style(underlineStyle: .single))
          ])
      },
      KindState("md", "unfinished-line") { mdSample(HarbourPages.halfLine) },
      KindState("md", "wide-table") { mdSample(HarbourPages.log) },
    ]
  }

  private static func mdSample(_ source: String) -> Md {
    Md(source)
  }
}

/// The Markdown the page of `md` shows.
private enum HarbourPages {
  static let report = """
    # Harbour Lights

    Gull Quay at high tide, drawn by my program.

    ## What it does

    It reads the list of harbours and paints each one at night: sky, lamp, then water. My \
    program works for every harbour in the file. The tide sets how high the water is.

    ## What was hard

    Making the light fade. I draw it in **five steps**, and each step is *a bit darker*. \
    The code is in `draw.py`.
    """

  static let exercise = """
    1. Read the harbours from the file.
    2. Paint the sky, the lamp and the water.
       - The water follows the tide.

    - [x] Five pictures
    - [ ] A harbour with no lamp is drawn too, with a dark sky.

    > One harbour has no lamp. Your program should still draw it.

    > [!TIP]
    > Run it on one harbour first.

    | Harbour      |  Lamp | Tide |
    | ------------ | :---: | ---: |
    | Gull Quay    | green |  3.1 |
    | Skerry Point |  none |  1.7 |
    """

  // The Python shown prints.
  // swiftlint:disable no_print
  static let loop = """
    Each step is one pass of this loop:

    ```python
    def lamp(colour):
        for step in range(5):
            glow(colour, 5 - step)
            print(f"{colour} lamp, step {step} of 5")
    ```
    """
  // swiftlint:enable no_print

  static let unfinished = """
    Each step is one pass of this loop:

    ```python
    def lamp(colour):
        for step in range
    """

  static let halfLine = """
    ## What was hard

    Each step is one pass of this lo
    """

  static let brief = """
    The brief is at the [school page](https://school.example/labs/harbour-lights/brief).
    """

  static let lamps = """
    | Harbour      |  Lamp |
    | ------------ | :---: |
    | Gull Quay    | green |
    | Skerry Point |  none |
    """

  static let log = """
    | Harbour      |  Lamp | Tide | Weather | Keeper's note |
    | ------------ | :---: | ---: | ------- | ------------- |
    | Gull Quay    | green |  3.1 | clear   | The lamp stands past the ice house, at the far \
    end of the quay. |
    | Skerry Point |  none |  1.7 | fog     | No lamp here, so the boats wait for morning. |
    """

  static let beam = """
    ```python
    beam = "-" * (5 - step)  # each step is one cell shorter than the one before it
    ```
    """
}
