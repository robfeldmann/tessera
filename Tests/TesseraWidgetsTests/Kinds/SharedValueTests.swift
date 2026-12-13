import TesseraCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The reference's spellings of the values the kinds of every page share, beside the
/// Swift cases and fields they describe as. A page's table takes them from here.
enum SharedSpellings {
  static let act = spelled("copy", "open")
  static let alignment = spelled("baseline", "center", "end", "start", "stretch")
  static let basisNames = spelled("content")
  static let basisFields = ["<0…1>": "fraction"]
  static let buttonVariant = spelled("danger", "default", "primary", "quiet")
  static let chipFields = ["text": "text", "title": "help", "tone": "tone"]
  static let controlSize = spelled("md", "sm")
  /// A `disabled` that is a flag or a reason, as ``Disabling`` describes it.
  static let disabled = TableProp(
    "disabled", "disabled", [.name, .record], names: ["true": "yes"],
    fields: ["<reason>": "reason"]
  )
  static let extentFields = [
    "<n>ch": "characters", "<0…1>": "fraction", "<n>lines": "lines",
  ]
  static let iconActFields = ["act": "act", "icon": "icon", "title": "help"]
  static let iconFields = [
    "app-<program>": "app", "mi-<id>": "material", "provider:<id>": "provider",
  ]
  static let mark = spelled("drop", "pick")
  static let meterPartFields = spelled("hatch", "label", "token", "value")
  static let spanToken = spelled(
    "accent", "code", "del", "dim", "em", "error", "hide", "icon", "info", "ins", "key",
    "link", "mark", "mono", "muted", "num", "path", "pending", "strong", "success",
    "title", "typo", "warning"
  )
  static let thresholdsFields = spelled("bad", "warn")
  static let tone = spelled(
    "accent", "error", "info", "muted", "neutral", "pending", "success", "user", "warning"
  )
  static let truncation = spelled("end", "middle", "start")
  static let workStatus = spelled(
    "ask", "cancelled", "done", "error", "pending", "running"
  )

  /// The programs of `app-<program>` icons.
  static let appIcon: [String: String] = [
    "btop": "btop",
    "bun": "bun",
    "claude": "claude",
    "codex": "codex",
    "deno": "deno",
    "docker": "docker",
    "go": "go",
    "hammer": "hammer",
    "helix": "helix",
    "hermes": "hermes",
    "htop": "htop",
    "java": "java",
    "node": "node",
    "omp": "omp",
    "python": "python",
    "ruby": "ruby",
    "rust": "rust",
    "vim": "vim",
  ]

  /// The listed icons, and the icons the reference does not have, each as the text that
  /// stands in for it.
  static let icon = listedIcon.merging(unlistedIcon) { listed, _ in listed }

  /// The icons the reference does not have, each spelled as the text sent in its place.
  static let unlistedIcon = [
    "home": "home", "[**]": "secret", "○": "idle", "▤": "fileDiff", "⏸": "parked",
    "⏹": "stopped", "✉": "mail", "●": "enabled",
  ]

  /// The listed icons.
  static let listedIcon: [String: String] = [
    "activity": "activity",
    "align-center": "alignCenter",
    "align-justify": "alignJustify",
    "align-left": "alignLeft",
    "align-right": "alignRight",
    "arrow-down": "arrowDown",
    "arrow-left": "arrowLeft",
    "arrow-right": "arrowRight",
    "arrow-up": "arrowUp",
    "back": "back",
    "bell": "bell",
    "binary": "binary",
    "blur": "blur",
    "bold": "bold",
    "bolt": "bolt",
    "box": "box",
    "braces": "braces",
    "brain": "brain",
    "branch": "branch",
    "broadcast": "broadcast",
    "bug": "bug",
    "canvas": "canvas",
    "cart": "cart",
    "chart": "chart",
    "check": "check",
    "cherry": "cherry",
    "chev": "chev",
    "chev-r": "chevR",
    "chev-up": "chevUp",
    "clipboard": "clipboard",
    "clock": "clock",
    "code": "code",
    "columns": "columns",
    "commit": "commit",
    "compass": "compass",
    "copy": "copy",
    "corner-down-right": "cornerDownRight",
    "cpu": "cpu",
    "cursor": "cursor",
    "database": "database",
    "diagram": "diagram",
    "diff": "diff",
    "doc": "doc",
    "dock-down": "dockDown",
    "dock-left": "dockLeft",
    "dock-right": "dockRight",
    "dock-up": "dockUp",
    "download": "download",
    "eraser": "eraser",
    "expand": "expand",
    "eye": "eye",
    "eye-off": "eyeOff",
    "fast-forward": "fastForward",
    "fetch": "fetch",
    "file": "file",
    "file-code": "fileCode",
    "file-image": "fileImage",
    "file-pdf": "filePdf",
    "file-plus": "filePlus",
    "files": "files",
    "fit": "fit",
    "flame": "flame",
    "flow": "flow",
    "folder": "folder",
    "folder-go": "folderGo",
    "folder-minus": "folderMinus",
    "folder-open": "folderOpen",
    "folder-plus": "folderPlus",
    "footprints": "footprints",
    "forward": "forward",
    "frame-next": "frameNext",
    "frame-prev": "framePrev",
    "funnel": "funnel",
    "funnel-x": "funnelX",
    "gauge": "gauge",
    "gear": "gear",
    "globe": "globe",
    "grid": "grid",
    "grip": "grip",
    "hash": "hash",
    "help": "help",
    "history": "history",
    "image": "image",
    "inbox": "inbox",
    "info": "info",
    "ink": "ink",
    "italic": "italic",
    "kanban": "kanban",
    "key": "key",
    "key-round": "keyRound",
    "keyboard": "keyboard",
    "laptop": "laptop",
    "layers": "layers",
    "lightbulb": "lightbulb",
    "link": "link",
    "list": "list",
    "list-checks": "listChecks",
    "lock": "lock",
    "log-in": "logIn",
    "log-out": "logOut",
    "logo": "logo",
    "markdown": "markdown",
    "merge": "merge",
    "message": "message",
    "mic": "mic",
    "minimize": "minimize",
    "minus": "minus",
    "monitor": "monitor",
    "moon": "moon",
    "more": "more",
    "newspaper": "newspaper",
    "note": "note",
    "open": "open",
    "palette": "palette",
    "path-insert": "pathInsert",
    "pause": "pause",
    "peek": "peek",
    "pen": "pen",
    "pi-mark": "piMark",
    "pin": "pin",
    "pip": "pip",
    "pip-bl": "pipBl",
    "pip-exit": "pipExit",
    "pip-tl": "pipTl",
    "pip-tr": "pipTr",
    "play": "play",
    "plug": "plug",
    "plus": "plus",
    "power": "power",
    "prompt": "prompt",
    "pull": "pull",
    "push": "push",
    "puzzle": "puzzle",
    "rebase": "rebase",
    "redo": "redo",
    "reel": "reel",
    "repeat": "repeat",
    "revert": "revert",
    "rewind": "rewind",
    "rocket": "rocket",
    "run": "run",
    "save": "save",
    "scale": "scale",
    "scissors": "scissors",
    "search": "search",
    "selection": "selection",
    "send": "send",
    "server": "server",
    "share": "share",
    "shield": "shield",
    "shield-alert": "shieldAlert",
    "shrink": "shrink",
    "sidebar": "sidebar",
    "slash": "slash",
    "slash-circle": "slashCircle",
    "sliders": "sliders",
    "sort-x": "sortX",
    "sparkle": "sparkle",
    "split": "split",
    "split-down": "splitDown",
    "stack": "stack",
    "stash": "stash",
    "stethoscope": "stethoscope",
    "stop": "stop",
    "sun": "sun",
    "swap": "swap",
    "tabs-h": "tabsH",
    "tabs-v": "tabsV",
    "tag": "tag",
    "terminal": "terminal",
    "tern": "tern",
    "timer": "timer",
    "trash": "trash",
    "tree": "tree",
    "type": "type",
    "underline": "underline",
    "undo": "undo",
    "unified": "unified",
    "user": "user",
    "users": "users",
    "vector": "vector",
    "vibrate": "vibrate",
    "wand": "wand",
    "warn": "warn",
    "wave": "wave",
    "wrench": "wrench",
    "x": "x",
    "x-circle": "xCircle",
    "zoom-in": "zoomIn",
    "zoom-out": "zoomOut",
  ]
}

@Suite
struct `Shared values` {
  @Test
  func `each shared value's reference spellings cover its Swift cases and fields`() {
    #expect(Set(SharedSpellings.act.values) == Act.names)
    #expect(Set(SharedSpellings.alignment.values) == Alignment.names)
    #expect(Set(SharedSpellings.appIcon.values) == AppIcon.names)
    #expect(Set(SharedSpellings.basisNames.values) == Basis.names)
    #expect(Set(SharedSpellings.basisFields.values) == Basis.fields)
    #expect(Set(SharedSpellings.buttonVariant.values) == ButtonVariant.names)
    #expect(Set(SharedSpellings.chipFields.values) == Chip.fields)
    #expect(Set(SharedSpellings.controlSize.values) == ControlSize.names)
    #expect(Set(SharedSpellings.extentFields.values) == Extent.fields)
    #expect(Set(SharedSpellings.iconActFields.values) == IconAct.fields)
    #expect(Set(SharedSpellings.icon.values) == IconName.names)
    #expect(Set(SharedSpellings.iconFields.values) == IconName.fields)
    #expect(Set(SharedSpellings.mark.values) == Mark.names)
    #expect(Set(SharedSpellings.meterPartFields.values) == MeterPart.fields)
    #expect(Set(SharedSpellings.spanToken.values) == SpanToken.names)
    #expect(Set(SharedSpellings.thresholdsFields.values) == Thresholds.fields)
    #expect(Set(SharedSpellings.tone.values) == Tone.names)
    #expect(Set(SharedSpellings.truncation.values) == Truncation.names)
    #expect(Set(SharedSpellings.workStatus.values) == WorkStatus.names)
  }

  @Test
  func `the reference lists 190 icons by name and 18 programs`() {
    #expect(IconName.listed.count == 190)
    #expect(AppIcon.allCases.count == 18)
  }

  @Test
  func `a named value describes as its Swift case`() {
    #expect(IconName.alignCenter.descriptionValue == .name("alignCenter"))
    #expect(ButtonVariant.default.descriptionValue == .name("default"))
    #expect(IconName.app(.vim).descriptionValue == .record(["app": .name("vim")]))
    #expect(
      IconName.material("rust").descriptionValue == .record(["material": .string("rust")])
    )
  }

  @Test
  func `a bound in characters and one in lines describe differently`() {
    #expect(Extent.characters(12).descriptionValue == .record(["characters": .cells(12)]))
    #expect(Extent.lines(12).descriptionValue == .record(["lines": .cells(12)]))
    #expect(Extent.fraction(0.5).descriptionValue == .record(["fraction": .number(0.5)]))
  }

  @Test
  func `a record describes under its Swift field names`() {
    let chip = Chip("beta", tone: .info, help: "Not yet stable")
    let fields: [String: DescriptionValue] = [
      "text": .string("beta"), "tone": .name("info"), "help": .string("Not yet stable"),
    ]
    #expect(chip.descriptionValue == .record(fields))
  }
}
