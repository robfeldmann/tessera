extension KindLowering {
  /// Why a wrapping stack's space between its lines is not sent: a `row` and a `col` have
  /// one `gap`, and the terminal spaces the lines it wraps by its own rule.
  package static let lineSpacingDropped =
    "a row or column has one gap; the terminal spaces wrapped lines itself"

  /// The kinds of the reference's `layout` page, by role.
  package static let layoutPage: [String: Self] = [
    "card": Self(
      kind: "card",
      props: [
        "collapsed": .prop("collapsed"),
        "collapsible": .prop("collapsible"),
        "icon": .prop(
          "icon", names: KindLowering.iconNames,
          fields: [
            "app": "app-<program>", "material": "mi-<id>", "provider": "provider:<id>",
          ]),
        "inset": .prop("inset"),
        "meta": .prop("meta"),
        "preview": .prop("preview"),
        "selected": .prop("selected"),
        "status": .prop("status"),
        "title": .prop("head"),
        "variant": .prop("variant"),
      ],
      slots: ["end": "end", "header": "head"]
    ),
    "col": Self(
      kind: "col",
      props: [
        "alignment": .prop("align", names: KindLowering.stackAlignments),
        "justify": .prop("justify"),
        "spacing": .spacing("gap"),
        "wrap": .prop("wrap"),
      ],
      dropped: ["lineSpacing": KindLowering.lineSpacingDropped]
    ),
    "empty": Self(
      kind: "empty",
      props: [
        "framed": .prop("frame"),
        "icon": .prop(
          "icon", names: KindLowering.iconNames,
          fields: [
            "app": "app-<program>", "material": "mi-<id>", "provider": "provider:<id>",
          ]),
        "over": .prop("over"),
        "text": .prop("text"),
        "title": .prop("title"),
        "variant": .prop("variant"),
      ]
    ),
    "row": Self(
      kind: "row",
      props: [
        "alignment": .prop("align", names: KindLowering.stackAlignments),
        "justify": .prop("justify"),
        "spacing": .spacing("gap"),
        "wrap": .prop("wrap"),
      ],
      dropped: ["lineSpacing": KindLowering.lineSpacingDropped]
    ),
    "rule": Self(
      kind: "rule",
      props: [
        "icon": .prop(
          "icon", names: KindLowering.iconNames,
          fields: [
            "app": "app-<program>", "material": "mi-<id>", "provider": "provider:<id>",
          ]),
        "label": .prop("label"),
        "time": .prop("time"),
        "variant": .prop("variant"),
      ],
      slots: ["end": "end"]
    ),
    "scroll": Self(
      kind: "scroll",
      props: [
        "bar": .prop("bar"),
        "noun": .prop(
          "noun",
          fields: [
            "irregular": "<irregular>", "regular": "<regular>",
            "singular": "[<singular>, <plural>]",
          ]),
        "pinned": .prop("pinned"),
        "spacing": .prop("gap"),
        "stick": .prop("stick"),
        "variant": .prop("variant"),
      ],
      dropped: ["axes": "A host scrolls rows only."]
    ),
    "section": Self(
      kind: "section",
      props: [
        "collapsed": .prop("collapsed"),
        "collapsible": .prop("collapsible"),
        "head": .prop("head"),
      ],
      slots: ["header": "head"]
    ),
    "spacerView": Self(
      kind: "spacer",
      props: [
        "size": .prop("size")
      ]
    ),
    "split": Self(
      kind: "split",
      props: [
        "active": .prop("active"),
        "axis": .prop("dir", names: ["horizontal": "row", "vertical": "col"]),
        "height": .prop(
          "h", fields: ["characters": "<n>ch", "fraction": "<0…1>", "lines": "<n>lines"]),
        "minimum": .prop(
          "min", names: ["none": "null"],
          fields: .merged(
            KindLowering.extentFields, ["each": "<each>", "every": "<every>"])),
        "sizes": .prop("sizes"),
        "variant": .prop("variant"),
      ]
    ),
  ]
}
