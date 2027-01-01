/// The lowering of each role, and the tables the pages share.
extension KindLowering {
  /// Every role's lowering: the stacks and spacer the layout describes, then each page's
  /// kinds.
  package static let all: [String: Self] = [
    chromePage, dataPage, inputPage, layoutPage, listsPage, motionPage, textPage,
    workPage,
  ]
  .reduce(into: core) { all, page in
    all.merge(page) { _, kind in kind }
  }

  /// The views of the layout itself that describe themselves: its `Spacer`, which `row`
  /// and `col` share with the kinds.
  package static let core: [String: Self] = [
    "spacer": Self(
      kind: "spacer", props: ["minLength": .spacing("size"), "size": .prop("size")])
  ]

  /// The props every node takes, by their Swift names.
  package static let nodeProps: [String: PropLowering] = [
    "accessibilityLabel": .prop("aria"),
    "basis": .prop("basis", fields: ["fraction": "<0…1>"]),
    "grow": .prop("grow"),
    "help": .prop("title"),
    "hidden": .prop("hidden"),
    "link": .prop("href"),
    "mark": .prop("mark"),
    "maxHeight": .prop("max.h", fields: extentFields),
    "maxWidth": .prop("max.w", fields: extentFields),
    "minHeight": .prop("min.h", fields: extentFields),
    "minWidth": .prop("min.w", fields: extentFields),
    "role": .prop("role"),
    "shrink": .prop("shrink"),
    "tone": .prop("tone"),
  ]

  /// A stack's alignment by its wire name: the leading or top edge is the start.
  package static let stackAlignments = [
    "bottom": "end",
    "leading": "start",
    "top": "start",
    "trailing": "end",
  ]

  /// An extent's wire spelling, by its case.
  package static let extentFields = [
    "characters": "<n>ch",
    "fraction": "<0…1>",
    "lines": "<n>lines",
  ]

  /// How an icon is written where it is a record: a provider's, an app's or a Material
  /// symbol's, spelled as the wire's icon name.
  package static let iconFields = [
    "app": "app-<program>", "material": "mi-<id>", "provider": "provider:<id>",
  ]

  /// How a disabled flag with a reason is written: the reason itself.
  package static let disabledFields = ["reason": "<reason>"]

  /// How a disabled flag without a reason is written.
  package static let disabledNames = ["yes": "true"]

  /// How a text's cut is spelled: `head` is `start`, and `tail` is `end`, as is `clip`,
  /// which a host lacks.
  package static let truncationNames = ["clip": "end", "head": "start", "tail": "end"]

  /// How the day a calendar's week starts on is spelled. A host starts one on Monday or on
  /// Sunday only, so another day is sent as Monday, where a host starts one not told.
  package static let weekStartNames = [
    "friday": "mon", "monday": "mon", "saturday": "mon", "sunday": "sun",
    "thursday": "mon", "tuesday": "mon", "wednesday": "mon",
  ]

  /// How a menu's entries are spelled: a separator is `-`.
  package static let menuNames = ["separator": "-"]

  /// How a menu's entries are written: a row is its fields, with its action as its `id`,
  /// and an entry of only an action is that action.
  package static let menuFields = ["act": "<act>", "row": "<row>", "row.act": "id"]

  /// How a picker's items are written: facts are their text or their number, a hit is a
  /// pair of offsets, and the help is the title.
  package static let pickerItemFields = [
    "facts.*.number": "<number|whole>", "facts.*.text": "<text>",
    "from": "[<from>, <to>]",
    "help": "title",
  ]

  /// Each icon's wire name, by its Swift name, where the two differ.
  ///
  /// An icon the surface does not have is sent as its Unicode glyph, which the surface
  /// draws as the text of an unknown name, or as its ASCII form where it has no Unicode
  /// glyph: `home` as `home` and `secret` as `[**]`.
  package static let iconNames = [
    "alignCenter": "align-center",
    "alignJustify": "align-justify",
    "alignLeft": "align-left",
    "alignRight": "align-right",
    "arrowDown": "arrow-down",
    "arrowLeft": "arrow-left",
    "arrowRight": "arrow-right",
    "arrowUp": "arrow-up",
    "chevronDown": "chev",
    "chevronRight": "chev-r",
    "chevronUp": "chev-up",
    "cornerDownRight": "corner-down-right",
    "dockDown": "dock-down",
    "dockLeft": "dock-left",
    "dockRight": "dock-right",
    "dockUp": "dock-up",
    "document": "doc",
    "enabled": "●",
    "eyeOff": "eye-off",
    "fastForward": "fast-forward",
    "fileCode": "file-code",
    "fileDiff": "▤",
    "fileImage": "file-image",
    "filePDF": "file-pdf",
    "filePlus": "file-plus",
    "folderGo": "folder-go",
    "folderMinus": "folder-minus",
    "folderOpen": "folder-open",
    "folderPlus": "folder-plus",
    "frameNext": "frame-next",
    "framePrevious": "frame-prev",
    "funnelXmark": "funnel-x",
    "idle": "○",
    "keyRound": "key-round",
    "listChecks": "list-checks",
    "logIn": "log-in",
    "logOut": "log-out",
    "mail": "✉",
    "microphone": "mic",
    "parked": "⏸",
    "pathInsert": "path-insert",
    "pi": "pi-mark",
    "pictureInPicture": "pip",
    "pictureInPictureBottomLeft": "pip-bl",
    "pictureInPictureExit": "pip-exit",
    "pictureInPictureTopLeft": "pip-tl",
    "pictureInPictureTopRight": "pip-tr",
    "secret": "[**]",
    "shieldAlert": "shield-alert",
    "slashCircle": "slash-circle",
    "sortXmark": "sort-x",
    "splitDown": "split-down",
    "stopped": "⏹",
    "tabsHorizontal": "tabs-h",
    "tabsVertical": "tabs-v",
    "warning": "warn",
    "xmark": "x",
    "xmarkCircle": "x-circle",
    "zoomIn": "zoom-in",
    "zoomOut": "zoom-out",
  ]

  /// ``iconNames`` for the `icon` field of a value's records, whose other names, such as a
  /// tone's, may be spelled as an icon's is.
  package static let iconFieldNames = fieldNames(iconNames, of: "icon")

  /// Each style token's wire name, by its Swift name, where the two differ.
  package static let tokenNames = [
    "deleted": "del", "emphasis": "em", "inserted": "ins", "monospaced": "mono",
    "number": "num",
  ]

  /// `names` for the names that the fields `fields` hold, and no others.
  package static func fieldNames(
    _ names: [String: String], of fields: String...
  ) -> [String: String] {
    var result: [String: String] = [:]
    for field in fields {
      for (name, spelled) in names {
        result["\(field).\(name)"] = spelled
      }
    }
    return result
  }
}

extension Dictionary where Key == String, Value == String {
  /// The entries of `tables` together, a later table's entry replacing an earlier one's.
  package static func merged(_ tables: Self...) -> Self {
    tables.reduce(into: [:]) { merged, table in
      merged.merge(table) { _, new in new }
    }
  }
}
