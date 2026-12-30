import Tessera
@_spi(Kinds) import TesseraWidgets

// The states of `md` that its design page draws: Noor's report on Harbour Lights, the
// exercise it answers, and the keeper's log.

extension TextPage {
  /// ``TidePools``, to read: a Markdown page that scrolls, with blocks that move sideways
  /// where the page is too narrow for them.
  @MainActor
  package final class DrivenMarkdown: @MainActor Application {
    package private(set) var isFinished = false

    package var body: some View {
      DemoFrame("Markdown", goal: "a page with all MarkdownView can draw", quit: finish) {
        FillingCard("Field guide") {
          ScrollView {
            // A table or a block of code is a Tab stop while it is too wide.
            MarkdownView(TidePools.source)
              .syntaxHighlighter(DrawHighlighter())
              .tabStopName("next")
          }
          // The thumb takes a column inside the card, so the page wraps one short of its edge.
          .scrollIndicatorPlacement(.reserved)
        }
      }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}

    private func finish() {
      isFinished = true
    }
  }

  /// The states the page of `md` draws, by name.
  static var markdownStates: [KindState] {
    [
      KindState("md", "blocks") { markdownSample(HarbourPages.exercise) },
      KindState("md", "fence") {
        markdownSample(HarbourPages.loop).syntaxHighlighter(DrawHighlighter())
      },
      KindState("md", "growing") {
        markdownSample(HarbourPages.unfinished).syntaxHighlighter(DrawHighlighter())
      },
      KindState("md", "minimum") { markdownSample(HarbourPages.brief) },
      KindState("md", "report") {
        markdownSample(HarbourPages.report)
          .marks([
            TextSpan(
              "My program works for every harbour in the file.",
              style: Style(underlineStyle: .single))
          ])
      },
      KindState("md", "unfinished-line") { markdownSample(HarbourPages.halfLine) },
      KindState("md", "wide-table") { markdownSample(HarbourPages.log) },
    ]
  }

  private static func markdownSample(_ source: String) -> MarkdownView {
    MarkdownView(source)
  }
}

/// The Markdown the states of `md` show.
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

  static let log = """
    | Harbour      |  Lamp | Tide | Weather | Keeper's note |
    | ------------ | :---: | ---: | ------- | ------------- |
    | Gull Quay    | green |  3.1 | clear   | The lamp stands past the ice house, at the far \
    end of the quay. |
    | Skerry Point |  none |  1.7 | fog     | No lamp here, so the boats wait for morning. |
    """
}
