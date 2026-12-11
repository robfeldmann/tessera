extension KindLowering {
  /// The kinds of the reference's `chrome` page, by role.
  package static let chromePage: [String: Self] = [
    "overlay": Self(
      kind: "overlay",
      props: [
        "anchor": .prop("anchor", fields: ["node": "<node>", "node.id": "node"]),
        "head": .prop("head"),
        "icon": .prop(
          "icon", names: KindLowering.iconNames,
          fields: [
            "app": "app-<program>", "material": "mi-<id>", "provider": "provider:<id>",
          ]),
        "meta": .prop("meta"),
        "modal": .prop("modal"),
        "side": .prop("side"),
        "size": .prop("size", fields: ["fraction": "<number>"]),
        "variant": .prop("variant"),
      ],
      slots: ["end": "end", "foot": "foot"]
    ),
    "seg": Self(
      kind: "seg",
      props: [
        "icon": .prop(
          "icon", names: KindLowering.iconNames,
          fields: [
            "app": "app-<program>", "material": "mi-<id>", "provider": "provider:<id>",
          ]),
        "priority": .prop("priority"),
        "side": .prop("side"),
        "text": .textOrSpans,
      ]
    ),
    "status": Self(
      kind: "status",
      props: [
        "transparent": .prop("transparent")
      ]
    ),
    "toast": Self(
      kind: "toast",
      props: [
        "sub": .prop("sub"),
        "text": .prop("text"),
        "ttl": .prop("ttl"),
      ]
    ),
  ]
}
