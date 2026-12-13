@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  static let kvPages: [LooksPage] = [
    LooksPage(
      id: "kvColumn", \.kvColumn, kind: "kv", title: "Where values start",
      sentence:
        "Values line up in one column after the longest key, or each follows its own key."
    ) {
      KV([
        KVItem("context", "prod"),
        KVItem("namespace", "default"),
        KVItem("pods", "9 running"),
        KVItem("region", "eu-west-1"),
      ])
    }
  ]
}
