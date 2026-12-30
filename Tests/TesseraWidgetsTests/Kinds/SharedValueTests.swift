import TesseraCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The case name of each reference spelling in `names`: `zoom-in` describes as `zoomIn`.
private func spelledInKebabCase(_ names: String...) -> [String: String] {
  Dictionary(
    uniqueKeysWithValues: names.map { name in
      let words = name.split(separator: "-")
      let camel = words.dropFirst().reduce(String(words[0])) { camel, word in
        camel + word.prefix(1).uppercased() + word.dropFirst()
      }
      return (name, camel)
    })
}

/// The reference's spellings of the values the kinds of every page share, beside the
/// Swift cases and fields they describe as. A page's table takes them from here.
enum SharedSpellings {
  static let action = spelled("copy", "open")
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
    "accent", "code", "dim", "error", "hide", "icon", "info", "key", "link", "mark",
    "muted",
    "path", "pending", "strong", "success", "title", "typo", "warning"
  ).merging([
    "del": "deleted", "em": "emphasis", "ins": "inserted", "mono": "monospaced",
    "num": "number",
  ]) { same, _ in same }
  static let thresholdsFields = spelled("bad", "warn")
  static let tone = spelled(
    "accent", "error", "info", "muted", "neutral", "pending", "success", "user", "warning"
  )
  /// `clip` has no spelling in the reference, where it is sent as `end`.
  static let truncation = [
    "clip": "clip", "end": "tail", "middle": "middle", "start": "head",
  ]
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
  static let listedIcon = spelledInKebabCase(
    "activity", "align-center", "align-justify", "align-left", "align-right",
    "arrow-down", "arrow-left", "arrow-right", "arrow-up", "back", "bell", "binary",
    "blur", "bold", "bolt", "box", "braces", "brain", "branch", "broadcast", "bug",
    "canvas", "cart", "chart", "check", "cherry", "clipboard", "clock", "code", "columns",
    "commit", "compass", "copy", "corner-down-right", "cpu", "cursor", "database",
    "diagram", "diff", "dock-down", "dock-left", "dock-right", "dock-up", "download",
    "eraser", "expand", "eye", "eye-off", "fast-forward", "fetch", "file", "file-code",
    "file-image", "file-plus", "files", "fit", "flame", "flow", "folder", "folder-go",
    "folder-minus", "folder-open", "folder-plus", "footprints", "forward", "frame-next",
    "funnel", "gauge", "gear", "globe", "grid", "grip", "hash", "help", "history",
    "image", "inbox", "info", "ink", "italic", "kanban", "key", "key-round", "keyboard",
    "laptop", "layers", "lightbulb", "link", "list", "list-checks", "lock", "log-in",
    "log-out", "logo", "markdown", "merge", "message", "minimize", "minus", "monitor",
    "moon", "more", "newspaper", "note", "open", "palette", "path-insert", "pause",
    "peek", "pen", "pi-mark", "pin", "play", "plug", "plus", "power", "prompt", "pull",
    "push", "puzzle", "rebase", "redo", "reel", "repeat", "revert", "rewind", "rocket",
    "run", "save", "scale", "scissors", "search", "selection", "send", "server", "share",
    "shield", "shield-alert", "shrink", "sidebar", "slash", "slash-circle", "sliders",
    "sparkle", "split", "split-down", "stack", "stash", "stethoscope", "stop", "sun",
    "swap", "tag", "terminal", "tern", "timer", "trash", "tree", "type", "underline",
    "undo", "unified", "user", "users", "vector", "vibrate", "wand", "wave", "wrench",
    "zoom-in", "zoom-out"
  ).merging(renamedIcon) { same, _ in same }

  /// The listed icons whose Swift name is not the reference's in camel case.
  static let renamedIcon = [
    "chev": "chevronDown",
    "chev-r": "chevronRight",
    "chev-up": "chevronUp",
    "doc": "document",
    "file-pdf": "filePDF",
    "frame-prev": "framePrevious",
    "funnel-x": "funnelXmark",
    "mic": "microphone",
    "pip": "pictureInPicture",
    "pip-bl": "pictureInPictureBottomLeft",
    "pip-exit": "pictureInPictureExit",
    "pip-tl": "pictureInPictureTopLeft",
    "pip-tr": "pictureInPictureTopRight",
    "sort-x": "sortXmark",
    "tabs-h": "tabsHorizontal",
    "tabs-v": "tabsVertical",
    "warn": "warning",
    "x": "xmark",
    "x-circle": "xmarkCircle",
  ]
}

@Suite
struct `Shared values` {
  @Test
  func `each shared value's reference spellings cover its Swift cases and fields`() {
    #expect(Set(SharedSpellings.action.values) == ActionName.names)
    #expect(Set(SharedSpellings.alignment.values) == ItemAlignment.names)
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
    // The reference has no spelling for `clip`, which a host is sent as `end`.
    #expect(Set(SharedSpellings.truncation.values) == TruncationMode.names)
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
