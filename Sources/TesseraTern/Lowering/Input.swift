extension KindLowering {
  /// The kinds of the reference's `input` page, by role.
  package static let inputPage: [String: Self] = [
    "button": Self(
      kind: "button",
      props: [
        "busy": .prop("busy"),
        "controlSize": .prop("size"),
        "disabled": .prop(
          "disabled", names: ["yes": "true"], fields: ["reason": "<reason>"]),
        "icon": .prop(
          "icon", names: KindLowering.iconNames,
          fields: [
            "app": "app-<program>", "material": "mi-<id>", "provider": "provider:<id>",
          ]),
        "keyboardShortcut": .prop("keys"),
        "pressed": .prop("on"),
        "title": .prop("text"),
        "variant": .prop("variant"),
      ]
    ),
    "buttons": Self(
      kind: "buttons",
      props: [
        "controlSize": .prop("size"),
        "label": .prop("label"),
        "variant": .prop("variant"),
      ]
    ),
    "calendarView": Self(
      kind: "calendar",
      props: [
        "cursor": .prop("cursor"),
        "earliest": .prop("min"),
        "latest": .prop("max"),
        "marks": .prop("marks"),
        "month": .prop("month"),
        "note": .prop("note"),
        "preset": .prop("preset"),
        "presets": .prop("presets"),
        "range": .prop("range"),
        "selection": .prop(
          "value", fields: ["day": "<day>", "from": "[<from>, <to>]", "range": "<range>"]),
        "today": .prop("today"),
        "variant": .prop("variant"),
        "weekStart": .prop("weekStart", names: KindLowering.weekStartNames),
      ]
    ),
    "dateView": Self(
      kind: "date",
      props: [
        "cursor": .prop("cursor"),
        "earliest": .prop("min"),
        "latest": .prop("max"),
        "marks": .prop("marks"),
        "month": .prop("month"),
        "note": .prop("note"),
        "open": .prop("open"),
        "placeholder": .prop("placeholder"),
        "range": .prop("range"),
        "selection": .prop(
          "value", fields: ["day": "<day>", "from": "[<from>, <to>]", "range": "<range>"]),
        "today": .prop("today"),
        "weekStart": .prop("weekStart", names: KindLowering.weekStartNames),
      ]
    ),
    "editor": Self(
      kind: "editor",
      props: [
        "anchor": .prop("anchor"),
        "buttons": .prop(
          "buttons",
          names: .merged(KindLowering.iconFieldNames, KindLowering.disabledNames),
          fields: .merged(
            KindLowering.iconFields, KindLowering.disabledFields, ["help": "title"])),
        "cursor": .prop("cursor"),
        "decor": .prop(
          "decor",
          names: KindLowering.fieldNames(KindLowering.tokenNames, of: "style"),
          fields: ["style": "{from: <from>, to: <to>, s: <style|join>, fx: <effect>}"]),
        "followCursor": .prop("followCursor"),
        "ghost": .prop("ghost"),
        "gutter": .prop("gutter"),
        "highlight": .prop("highlight"),
        "language": .prop("lang"),
        "maxLines": .prop("maxLines"),
        "mode": .prop("mode"),
        "nowrap": .prop("nowrap"),
        "placeholder": .prop("placeholder"),
        "prompt": .prop("prompt"),
        "readonly": .prop("readonly"),
        "sendable": .prop("sendable"),
        "text": .prop("text"),
        "topline": .prop("topline"),
        "typeahead": .prop("typeahead"),
        "variant": .prop("variant"),
        "virtualText": .prop("virt"),
      ]
    ),
    "field": Self(
      kind: "field",
      props: [
        "error": .prop("error", names: ["flag": "true"], fields: ["message": "<text>"]),
        "hint": .prop("hint"),
        "label": .prop("label"),
        "labelWidth": .prop(
          "labelWidth",
          fields: ["characters": "<n>ch", "fraction": "<0…1>", "lines": "<n>lines"]),
        "required": .prop("required"),
        "variant": .prop("variant"),
        "warning": .prop(
          "warning", names: ["flag": "true"], fields: ["message": "<text>"]),
      ]
    ),
    "input": Self(
      kind: "input",
      props: [
        "anchor": .prop("anchor"),
        "buttons": .prop(
          "buttons",
          names: .merged(KindLowering.iconFieldNames, KindLowering.disabledNames),
          fields: .merged(
            KindLowering.iconFields, KindLowering.disabledFields, ["help": "title"])),
        "clear": .prop("clear"),
        "cursor": .prop("cursor"),
        "decor": .prop(
          "decor",
          names: KindLowering.fieldNames(KindLowering.tokenNames, of: "style"),
          fields: ["style": "{from: <from>, to: <to>, s: <style|join>, fx: <effect>}"]),
        "ghost": .prop("ghost"),
        "icon": .prop(
          "icon", names: KindLowering.iconNames,
          fields: [
            "app": "app-<program>", "material": "mi-<id>", "provider": "provider:<id>",
          ]),
        "keyboardShortcut": .prop("keys"),
        "language": .prop("lang"),
        "mode": .prop("mode"),
        "mono": .prop("mono"),
        "placeholder": .prop("placeholder"),
        "prefix": .prop("prefix"),
        "prompt": .prop("prompt"),
        "readonly": .prop("readonly"),
        "reveal": .prop("reveal"),
        "secret": .prop("secret"),
        "sendable": .prop("sendable"),
        "stepper": .prop("stepper"),
        "suffix": .prop("suffix"),
        "text": .prop("text"),
        "unit": .prop("unit"),
        "variant": .prop("variant"),
      ]
    ),
    "otp": Self(
      kind: "otp",
      props: [
        "cursor": .prop("cursor", names: ["absent": "false"], fields: ["cell": "<n>"]),
        "disabled": .prop(
          "disabled", names: ["yes": "true"], fields: ["reason": "<reason>"]),
        "group": .prop("group"),
        "hint": .prop("hint"),
        "length": .prop("length"),
        "mask": .prop(
          "mask", names: ["dot": "true", "none": "false"],
          fields: ["character": "<character>"]),
        "state": .prop("state"),
        "text": .prop("text"),
        "variant": .prop("variant"),
      ]
    ),
    "select": Self(
      kind: "select",
      props: [
        "active": .prop("active"),
        "controlSize": .prop("size"),
        "cursor": .prop("cursor"),
        "disabled": .prop(
          "disabled", names: ["yes": "true"], fields: ["reason": "<reason>"]),
        "emptyText": .prop("empty"),
        "label": .prop("label"),
        "open": .prop("open"),
        "options": .prop(
          "options",
          names: .merged(KindLowering.iconFieldNames, KindLowering.disabledNames),
          fields: .merged(KindLowering.iconFields, ["value": "<value>"])),
        "placeholder": .prop("placeholder"),
        "query": .prop("query"),
        "search": .prop("search"),
        "selection": .prop("value"),
        "total": .prop("total"),
        "variant": .prop("variant"),
      ]
    ),
    "slider": Self(
      kind: "slider",
      props: [
        "bounds": .spread(["lowerBound": "min", "upperBound": "max"]),
        "disabled": .prop(
          "disabled", names: ["yes": "true"], fields: ["reason": "<reason>"]),
        "format": .prop("format"),
        "label": .prop("label"),
        "step": .prop("step"),
        "ticks": .prop(
          "ticks", names: ["everyStep": "true", "hidden": "false"],
          fields: ["at": "<at>", "divisions": "<n>"]),
        "unit": .prop("unit"),
        "value": .prop(
          "value",
          fields: [
            "lowerBound": "[<lowerBound>, <upperBound>]", "range": "<range>",
            "single": "<n>",
          ]),
        "variant": .prop("variant"),
      ]
    ),
    "switch": Self(
      kind: "switch",
      props: [
        "disabled": .prop(
          "disabled", names: ["yes": "true"], fields: ["reason": "<reason>"]),
        "hint": .prop("hint"),
        "isOn": .prop("on"),
        "label": .prop("label"),
        "labels": .prop("labels", fields: ["off": "[<off>, <on>]"]),
        "variant": .prop("variant"),
      ],
      dropped: [
        "mixed": "a switch is on or off; a mixed one is sent as off, and turns on"
      ]
    ),
  ]
}
