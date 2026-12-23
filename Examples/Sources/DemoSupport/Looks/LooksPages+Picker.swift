import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  /// The picker's open looks that a drawing shows: where the check of a row in use stands,
  /// and what a narrow sheet does with its preview.
  static let pickerPages: [LooksPage] = [
    LooksPage(
      id: "pickerCheck", \.pickerCheck, kind: "picker",
      title: "Where the check stands",
      sentence: "The check of the row in use takes the place of its icon, or has a "
        + "column of its own before it."
    ) {
      Picker(items: pickerItems, selection: "laptop")
        .title("Run on")
        .query("")
        .placeholder("Search")
        .current(["staging"])
        .inPlace()
        .frame(width: 38, height: 7)
    },
    LooksPage(
      id: "pickerPreview", \.pickerPreview, kind: "picker",
      title: "A narrow sheet's preview",
      sentence: "Under 60 columns the sheet leaves its preview out, or Tab shows it in "
        + "place of the rows."
    ) {
      Picker(items: pickerItems, selection: "laptop") {
        Text("8 cores, 32 GB. Used 2 hours ago for the nightly tests.")
      }
      .title("Run on")
      .query("")
      .placeholder("Search")
      .preview(.side)
      .focus(.preview)
      .inPlace()
      .frame(width: 38, height: 7)
    },
  ]

  private static let pickerItems = [
    PickerItem("This laptop", id: "laptop").icon(.laptop),
    PickerItem("Staging", id: "staging").icon(.server),
    PickerItem("Archive", id: "archive").icon(.database),
  ]
}
