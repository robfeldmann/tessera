import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  /// The open looks of the field kind.
  static let fieldPages: [LooksPage] = [
    LooksPage(
      id: "fieldMessage", \.fieldMessage, kind: "field",
      title: "Where a message stands",
      sentence: "A field's error stands under its control, or after the control on "
        + "the same row."
    ) {
      Field("Port") {
        Input("70000")
      }
      .error("Not a port")
    },
    LooksPage(
      id: "fieldHint", \.fieldHint, kind: "field",
      title: "The hint of a failing field",
      sentence: "A field with an error drops its hint, or keeps the hint under the "
        + "error."
    ) {
      Field("Slug") {
        Input("My App")
      }
      .hint("a-z, 0-9 and dashes")
      .error("Not a slug")
    },
    LooksPage(
      id: "fieldLabelSide", \.fieldLabelSide, kind: "field",
      title: "The side of a grid label",
      sentence: "The labels of a settings form stand next to their controls, or line "
        + "up at the left edge."
    ) {
      VStack(alignment: .leading) {
        Field("Name", variant: .grid) {
          Input("acme-api")
        }
        Field("Region", variant: .grid) {
          Select(["eu-west-1", "us-east-1"], selection: "eu-west-1")
        }
        Field("Alerts", variant: .grid) {
          Switch(isOn: true)
        }
      }
    },
    LooksPage(
      id: "fieldWell", \.fieldWell, kind: "field", title: "How wide a grid well is",
      sentence: "A control in a settings form takes the rest of the row, or stops at "
        + "24 cells."
    ) {
      VStack(alignment: .leading) {
        Field("Region", variant: .grid) {
          SampleWell(value: "eu-west-1")
        }
        Field("Endpoint", variant: .grid) {
          SampleWell(value: "https://ci.example.com/hooks")
        }
      }
    },
  ]
}

/// A well that fills the width its field offers it, with its two edges drawn.
private struct SampleWell: View {
  let value: String

  var body: some View {
    HStack(spacing: 0) {
      Text("[\(value)").lineLimit(1)
      Spacer(minLength: 0)
      Text("]")
    }
  }
}
