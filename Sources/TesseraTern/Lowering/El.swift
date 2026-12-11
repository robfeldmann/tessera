extension KindLowering {
  /// The kinds of the reference's `el` page, by role.
  package static let elPage: [String: Self] = [
    "el": Self(
      kind: "el",
      props: [
        "attributes": .prop("attrs"),
        "checked": .prop("checked"),
        "class": .prop("class"),
        "disabled": .prop("disabled"),
        "name": .prop("name"),
        "tag": .prop("tag"),
        "text": .prop("text"),
        "type": .prop("type"),
        "value": .prop("value"),
      ]
    )
  ]
}
