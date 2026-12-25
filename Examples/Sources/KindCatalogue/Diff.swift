import Tessera
@_spi(Kinds) import TesseraWidgets

// The states of `diff` that its design page draws: Noor's first `draw.py` against her
// second, which fades each lamp over more steps and allows for a harbour with no lamp.

extension TextPage {
  /// A diff too wide for a phone whose lines do not wrap, one that can be copied, a field,
  /// and under them the keys that no view took, in order.
  @MainActor
  package final class DrivenDiff: Application {
    private var leftOver: [String] = []

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Diff(DraftDiffs.sky).path(DraftDiffs.path).wrap(false)
        Diff(DraftDiffs.tide).path(DraftDiffs.path).copyable()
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

  /// The states the page of `diff` draws, by name.
  static var diffStates: [KindState] {
    [
      KindState("diff", "copyable") {
        diffSample(Diff(DraftDiffs.tide).path(DraftDiffs.path).copyable())
      },
      KindState("diff", "empty") { diffSample(Diff("")) },
      KindState("diff", "new") {
        diffSample(Diff(DraftDiffs.sky2).path("labs/noor/sky.py"))
      },
      KindState("diff", "renamed") {
        diffSample(Diff(DraftDiffs.renamed).path("labs/noor/water.py"))
      },
      KindState("diff", "split") {
        diffSample(Diff(DraftDiffs.draw).path(DraftDiffs.path).mode(.split))
      },
      KindState("diff", "split-unwrapped") {
        Diff(DraftDiffs.sky)
          .path(DraftDiffs.path)
          .mode(.split)
          .wrap(false)
          .syntaxHighlighter(DrawHighlighter())
      },
      KindState("diff", "tries") {
        diffSample(Diff(DraftDiffs.draw).path(DraftDiffs.path))
      },
      KindState("diff", "unwrapped") {
        Diff(DraftDiffs.sky)
          .path(DraftDiffs.path)
          .wrap(false)
          .syntaxHighlighter(DrawHighlighter())
      },
    ]
  }

  /// `diff` as it stands without the focus.
  private static func diffSample(_ diff: some View) -> some View {
    diff.syntaxHighlighter(DrawHighlighter()).inert()
  }
}

/// The changes between two of Noor's drafts, as patches.
private enum DraftDiffs {
  // swiftlint:disable no_print
  static let path = "labs/noor/draw.py"

  /// The changes to the lamp and to the loop over the harbours.
  static let draw = """
    @@ -8,3 +8,3 @@
     def lamp(colour):
    -    for step in range(5):
    -        glow(colour, 5 - step)
    +    for step in range(8):
    +        glow(colour, 8 - step)
    @@ -21,4 +21,5 @@ main()
         for harbour in harbours:
             sky(harbour["weather"])
    -        lamp(harbour["lamp"]["colour"])
    +        if harbour["lamp"]:
    +            lamp(harbour["lamp"]["colour"])
             water(harbour["tide"])
    """

  /// A short line, an empty one that came, and a changed line too long for a phone.
  static let sky = """
    @@ -1,4 +1,5 @@
     import json
    -SKY = "grey"
    +SKY = "clear"
    +
     def sky(weather):
    -    print("The sky over the harbour is", weather, "and the water is", SKY)
    +    print("The sky over the harbour is", weather, "and the water is calm")
    """

  /// A file that was not there before.
  static let sky2 = """
    --- /dev/null
    +++ b/labs/noor/sky.py
    @@ -0,0 +1,4 @@
    +import json
    +
    +def sky(weather):
    +    clear() if weather == "clear" else clouds()
    """

  /// A file given another name, with one line changed.
  static let renamed = """
    diff --git a/tide.py b/water.py
    similarity index 60%
    rename from tide.py
    rename to water.py
    --- a/tide.py
    +++ b/water.py
    @@ -10,2 +10,2 @@
     def water(tide):
    -    print("~" * tide)
    +    print("-" * tide)
    """

  /// One changed line.
  static let tide = """
    @@ -10,2 +10,2 @@
     def water(tide):
    -    print("~" * tide)
    +    print("-" * tide)
    """
  // swiftlint:enable no_print
}
