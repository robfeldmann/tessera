/// The lowering of each role, and the tables the pages share.
extension KindLowering {
  /// Every role's lowering: the stacks and spacer the layout describes, then each page's
  /// kinds.
  package static let all: [String: Self] = [
    chromePage, dataPage, elPage, inputPage, layoutPage, listsPage, motionPage, textPage,
    workPage,
  ]
  .reduce(into: core) { all, page in
    all.merge(page) { _, kind in kind }
  }

  /// The views of the layout itself that describe themselves: its `Spacer`, which `row`
  /// and `col` share with the kinds.
  package static let core: [String: Self] = [
    "spacer": Self(kind: "spacer", props: ["minLength": .spacing("size")])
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

  /// Each icon's wire name, by its Swift name, where the two differ.
  package static let iconNames = [
    "alignCenter": "align-center",
    "alignJustify": "align-justify",
    "alignLeft": "align-left",
    "alignRight": "align-right",
    "arrowDown": "arrow-down",
    "arrowLeft": "arrow-left",
    "arrowRight": "arrow-right",
    "arrowUp": "arrow-up",
    "chevR": "chev-r",
    "chevUp": "chev-up",
    "cornerDownRight": "corner-down-right",
    "dockDown": "dock-down",
    "dockLeft": "dock-left",
    "dockRight": "dock-right",
    "dockUp": "dock-up",
    "eyeOff": "eye-off",
    "fastForward": "fast-forward",
    "fileCode": "file-code",
    "fileImage": "file-image",
    "filePdf": "file-pdf",
    "filePlus": "file-plus",
    "folderGo": "folder-go",
    "folderMinus": "folder-minus",
    "folderOpen": "folder-open",
    "folderPlus": "folder-plus",
    "frameNext": "frame-next",
    "framePrev": "frame-prev",
    "funnelX": "funnel-x",
    "keyRound": "key-round",
    "listChecks": "list-checks",
    "logIn": "log-in",
    "logOut": "log-out",
    "pathInsert": "path-insert",
    "piMark": "pi-mark",
    "pipBl": "pip-bl",
    "pipExit": "pip-exit",
    "pipTl": "pip-tl",
    "pipTr": "pip-tr",
    "shieldAlert": "shield-alert",
    "slashCircle": "slash-circle",
    "sortX": "sort-x",
    "splitDown": "split-down",
    "tabsH": "tabs-h",
    "tabsV": "tabs-v",
    "xCircle": "x-circle",
    "zoomIn": "zoom-in",
    "zoomOut": "zoom-out",
  ]
}
