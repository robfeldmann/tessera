extension KindLowering {
  /// The kinds of the reference's `data` page, by role.
  package static let dataPage: [String: Self] = [
    "attachment": Self(
      kind: "attachment",
      props: [
        "actions": .prop("actions", fields: ["help": "title"]),
        "blob": .prop("blob"),
        "error": .prop("error"),
        "fileExtension": .prop("ext"),
        "meta": .prop("meta"),
        "mime": .prop("mime"),
        "name": .prop("name"),
        "path": .prop("path"),
        "progress": .prop("progress"),
        "removable": .prop("removable"),
        "size": .prop("size"),
        "state": .prop("state"),
        "variant": .prop("variant"),
      ]
    ),
    "avatar": Self(
      kind: "avatar",
      props: [
        "blob": .prop("blob"),
        "icon": .prop(
          "icon", names: KindLowering.iconNames,
          fields: [
            "app": "app-<program>", "material": "mi-<id>", "provider": "provider:<id>",
          ]),
        "seed": .prop("seed"),
        "size": .prop("size"),
        "status": .prop("status"),
        "text": .prop("text"),
        "variant": .prop("variant"),
      ]
    ),
    "avatars": Self(
      kind: "avatars",
      props: [
        "items": .prop(
          "items", names: KindLowering.iconFieldNames,
          fields: .merged(KindLowering.iconFields, ["help": "title"])),
        "label": .prop("label"),
        "max": .prop("max"),
        "size": .prop("size"),
      ]
    ),
    "badge": Self(
      kind: "badge",
      props: [
        "text": .prop("text")
      ]
    ),
    "carousel": Self(
      kind: "carousel",
      props: [
        "index": .prop("index"),
        "loop": .prop("loop"),
        "slideHeight": .prop(
          "h", fields: ["characters": "<n>ch", "lines": "<n>lines", "pixels": "<n>"]),
        "variant": .prop("variant"),
      ]
    ),
    "icon": Self(
      kind: "icon",
      props: [
        "name": .prop(
          "name", names: KindLowering.iconNames,
          fields: [
            "app": "app-<program>", "material": "mi-<id>", "provider": "provider:<id>",
          ])
      ]
    ),
    "image": Self(
      kind: "image",
      props: [
        "alt": .prop("alt"),
        "blob": .prop("blob"),
        "builtin": .prop("builtin"),
        "height": .prop("h"),
        "path": .prop("path"),
        "width": .prop("w"),
      ]
    ),
    "json": Self(
      kind: "json",
      props: [
        "open": .prop("open"),
        "value": .prop("value"),
      ],
      dropped: ["partial": "the reference's json is always whole"]
    ),
    "kbd": Self(
      kind: "kbd",
      props: [
        "keys": .prop("keys")
      ]
    ),
    "kv": Self(
      kind: "kv",
      props: [
        "items": .prop(
          "items", names: KindLowering.iconFieldNames,
          fields: .merged(KindLowering.iconFields, ["key": "k", "value": "v"])),
        "layout": .prop("layout"),
      ]
    ),
    "stats": Self(
      kind: "stats",
      props: [
        "items": .prop("items", fields: ["help": "title"])
      ]
    ),
    "table": Self(
      kind: "table",
      props: [
        "bar": .prop("bar", fields: ["help": "title"]),
        "columns": .prop(
          "cols",
          names: .merged(KindLowering.stackAlignments, KindLowering.truncationNames),
          fields: ["alignment": "align", "monospaced": "mono", "truncation": "truncate"]),
        "empty": .prop("empty"),
        "hint": .prop("hint"),
        "multi": .prop("multi"),
        "picked": .prop("picked"),
        "rows": .prop(
          "rows",
          names: .merged(
            KindLowering.iconFieldNames, KindLowering.disabledNames,
            KindLowering.fieldNames(KindLowering.tokenNames, of: "token")),
          fields: .merged(
            KindLowering.iconFields, KindLowering.disabledFields,
            [
              "cells.*.plain": "<plain>", "cells.*.text": "<text>", "help": "title",
            ])),
        "selectable": .prop("selectable"),
        "selected": .prop("selected"),
        "sort": .prop(
          "sort", names: ["ascending": "asc", "descending": "desc"],
          fields: ["column": "col", "direction": "dir"]),
        "variant": .prop("variant"),
      ]
    ),
    "tree": Self(
      kind: "tree",
      props: [
        "nodes": .prop(
          "nodes", names: KindLowering.iconFieldNames, fields: KindLowering.iconFields)
      ]
    ),
  ]
}
