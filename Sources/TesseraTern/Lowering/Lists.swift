extension KindLowering {
  /// The kinds of the reference's `lists` page, by role.
  package static let listsPage: [String: Self] = [
    "breadcrumb": Self(
      kind: "breadcrumb",
      props: [
        "active": .prop("active"),
        "items": .prop(
          "items", names: KindLowering.iconFieldNames,
          fields: .merged(
            KindLowering.iconFields, ["id.number": "<number>", "id.string": "<string>"])),
        "max": .prop("max"),
        "open": .prop("open"),
        "variant": .prop("variant"),
      ]
    ),
    "item": Self(
      kind: "item",
      props: [
        "detail": .prop("detail"),
        "disabled": .prop("disabled"),
        "hint": .prop("hint"),
        "icon": .prop(
          "icon", names: KindLowering.iconNames,
          fields: [
            "app": "app-<program>", "material": "mi-<id>", "provider": "provider:<id>",
          ]),
        "label": .prop("label"),
        "value": .prop("value"),
      ]
    ),
    "list": Self(
      kind: "list",
      props: [
        "empty": .prop("empty"),
        "filter": .prop("filter"),
        "max": .prop("max", fields: ["fraction": "<0…1>"]),
        "selection": .prop("selected"),
        "virtual": .prop("virtual"),
      ]
    ),
    "menu": Self(
      kind: "menu",
      props: [
        "active": .prop("active"),
        "align": .prop("align"),
        "caret": .prop("caret"),
        "controlSize": .prop("size"),
        "disabled": .prop(
          "disabled", names: ["yes": "true"], fields: ["reason": "<reason>"]),
        "icon": .prop(
          "icon", names: KindLowering.iconNames,
          fields: [
            "app": "app-<program>", "material": "mi-<id>", "provider": "provider:<id>",
          ]),
        "items": .prop(
          "items",
          names: .merged(
            KindLowering.menuNames, KindLowering.iconFieldNames,
            KindLowering.disabledNames),
          fields: .merged(
            KindLowering.iconFields, KindLowering.disabledFields, KindLowering.menuFields)
        ),
        "open": .prop("open"),
        "title": .prop("text"),
        "trigger": .prop("trigger"),
        "variant": .prop("variant"),
      ]
    ),
    "menubar": Self(
      kind: "menubar",
      props: [
        "active": .prop("active"),
        "icon": .prop(
          "icon", names: KindLowering.iconNames,
          fields: [
            "app": "app-<program>", "material": "mi-<id>", "provider": "provider:<id>",
          ]),
        "menus": .prop(
          "menus",
          names: .merged(
            KindLowering.menuNames, KindLowering.iconFieldNames,
            KindLowering.disabledNames),
          fields: .merged(
            KindLowering.iconFields, KindLowering.disabledFields, KindLowering.menuFields)
        ),
        "open": .prop("open"),
        "variant": .prop("variant"),
      ]
    ),
    "nav": Self(
      kind: "nav",
      props: [
        "active": .prop("active"),
        "items": .prop(
          "items", names: KindLowering.iconFieldNames,
          fields: .merged(
            KindLowering.iconFields,
            [
              "count.number": "<number>", "count.text": "<text>",
              "detail.number": "<number>", "detail.text": "<text>",
            ])),
        "open": .prop("open"),
        "variant": .prop("variant"),
      ]
    ),
    "pager": Self(
      kind: "pager",
      props: [
        "label": .prop("label"),
        "loading": .prop("loading"),
        "page": .prop("page"),
        "pages": .prop("pages"),
        "size": .prop("size"),
        "total": .prop("total"),
        "variant": .prop("variant"),
      ]
    ),
    "picker": Self(
      kind: "picker",
      props: [
        "actions": .prop(
          "actions", names: KindLowering.disabledNames,
          fields: KindLowering.disabledFields),
        "columns": .prop("columns"),
        "confirm": .prop("confirm"),
        "current": .prop("current"),
        "cursor": .prop("cursor"),
        "empty": .prop("empty"),
        "focus": .prop("focus"),
        "hits": .prop(
          "hits", fields: ["from": "[<from>, <to>]", "id": "{<id>: <hits>}"]),
        "icon": .prop(
          "icon", names: KindLowering.iconNames,
          fields: [
            "app": "app-<program>", "material": "mi-<id>", "provider": "provider:<id>",
          ]),
        "items": .prop(
          "items",
          names: .merged(
            KindLowering.iconFieldNames, KindLowering.disabledNames,
            KindLowering.fieldNames(KindLowering.tokenNames, of: "dot")),
          fields: .merged(
            KindLowering.iconFields, KindLowering.disabledFields,
            KindLowering.pickerItemFields
          )),
        "itemsAdd": .prop(
          "itemsAdd",
          names: .merged(
            KindLowering.iconFieldNames, KindLowering.disabledNames,
            KindLowering.fieldNames(KindLowering.tokenNames, of: "dot")),
          fields: .merged(
            KindLowering.iconFields, KindLowering.disabledFields,
            KindLowering.pickerItemFields
          )),
        "itemsDel": .prop("itemsDel"),
        "layout": .prop("layout"),
        "message": .prop("message"),
        "noun": .prop("noun"),
        "order": .prop(
          "order", fields: ["group": "<group>", "group.id": "group", "item": "<item id>"]),
        "placeholder": .prop("placeholder"),
        "preview": .prop("preview"),
        "query": .prop("query"),
        "scope": .prop("scope"),
        "scopes": .prop(
          "scopes",
          names: .merged(KindLowering.iconFieldNames, KindLowering.disabledNames),
          fields: .merged(KindLowering.iconFields, KindLowering.disabledFields)),
        "selection": .prop("selected"),
        "size": .prop("size"),
        "state": .prop("state", names: ["failed": "error"]),
        "strip": .prop("strip", fields: ["selection": "selected"]),
        "subtitle": .prop("subtitle"),
        "tab": .prop("tab"),
        "tabs": .prop("tabs"),
        "title": .prop("title"),
        "total": .prop("total"),
      ],
      slots: ["preview": "children"]
    ),
    "tabs": Self(
      kind: "tabs",
      props: [
        "items": .prop("items"),
        "selection": .prop("active"),
        "variant": .prop("variant"),
      ]
    ),
  ]
}
