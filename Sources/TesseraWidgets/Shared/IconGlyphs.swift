import TesseraCore

extension IconName {
  /// The surface's icons by their Nerd Font codepoints. Only ``listed`` icons are read: an
  /// ``unlisted`` icon is never a span's name, so a codepoint it shares with a listed icon
  /// names the listed one.
  private static let byCodepoint: [Unicode.Scalar: Self] = {
    var names: [Unicode.Scalar: Self] = [:]
    for name in listed {
      if let codepoint = rows[name]?.nerdFont { names[codepoint] = name }
    }
    return names
  }()

  /// The icon catalog: each listed icon's Nerd Font codepoint, Unicode glyph, and ASCII
  /// mark, nil where the catalog reads `—` or "none".
  private static let rows: [Self: GlyphRow] = [
    .logo: GlyphRow(nil, ascii: nil),
    .tern: GlyphRow(nil, ascii: nil),
    .piMark: GlyphRow("π", ascii: nil),
    .arrowUp: GlyphRow("↑", ascii: "^"),
    .arrowDown: GlyphRow("↓", ascii: "v"),
    .arrowLeft: GlyphRow("←", ascii: "<"),
    .arrowRight: GlyphRow("→", ascii: ">"),
    .back: GlyphRow("‹", ascii: "<"),
    .forward: GlyphRow("›", ascii: ">"),
    .chevronDown: GlyphRow("˅", ascii: "v"),
    .chevronRight: GlyphRow("˃", ascii: ">"),
    .chevronUp: GlyphRow("˄", ascii: "^"),
    .cornerDownRight: GlyphRow("↳", ascii: ">"),
    .expand: GlyphRow("⤢", ascii: "+"),
    .shrink: GlyphRow("⤡", ascii: "-"),
    .minimize: GlyphRow("▁", ascii: "_"),
    .fit: GlyphRow("⛶", ascii: "#"),
    .zoomIn: GlyphRow("⊕", ascii: "+"),
    .zoomOut: GlyphRow("⊖", ascii: "-"),
    .more: GlyphRow("⋯", ascii: "..."),
    .grip: GlyphRow("⠿", ascii: ":"),
    .compass: GlyphRow("⌖", ascii: "+"),
    .check: GlyphRow(nerdFont: "\u{F00C}", "✔", ascii: "[ok]"),
    .xmark: GlyphRow(nerdFont: "\u{F00D}", "✘", ascii: "[!!]"),
    .xmarkCircle: GlyphRow("⊗", ascii: "x"),
    .warning: GlyphRow(nerdFont: "\u{F071}", "⚠", ascii: "[!]"),
    .info: GlyphRow(nerdFont: "\u{F05A}", "ℹ", ascii: "(i)"),
    .help: GlyphRow("?", ascii: "?"),
    .bell: GlyphRow("⍾", ascii: "!"),
    .shield: GlyphRow("⛉", ascii: nil),
    .shieldAlert: GlyphRow("⛊", ascii: "!"),
    .slash: GlyphRow("⁄", ascii: "/"),
    .slashCircle: GlyphRow("⊘", ascii: "/"),
    .lock: GlyphRow(nerdFont: "\u{F023}", "⚿", ascii: nil),
    .key: GlyphRow("⚷", ascii: nil),
    .keyRound: GlyphRow("⚷", ascii: nil),
    .plus: GlyphRow("+", ascii: "+"),
    .minus: GlyphRow("−", ascii: "-"),
    .clock: GlyphRow(nerdFont: "\u{F017}", "◷", ascii: "[*]"),
    .timer: GlyphRow("◴", ascii: nil),
    .document: GlyphRow("▤", ascii: nil),
    .file: GlyphRow(nerdFont: "\u{F15B}", nil, ascii: "[F]"),
    .fileCode: GlyphRow("▯", ascii: nil),
    .fileImage: GlyphRow("▯", ascii: nil),
    .filePDF: GlyphRow("▯", ascii: nil),
    .filePlus: GlyphRow("▯", ascii: "+"),
    .files: GlyphRow("❐", ascii: nil),
    .folder: GlyphRow(nerdFont: "\u{F07B}", nil, ascii: "[D]"),
    .folderGo: GlyphRow("▭", ascii: ">"),
    .folderMinus: GlyphRow("▭", ascii: "-"),
    .folderOpen: GlyphRow(nerdFont: "\u{F07C}", nil, ascii: "[O]"),
    .folderPlus: GlyphRow("▭", ascii: "+"),
    .markdown: GlyphRow("↓", ascii: nil),
    .note: GlyphRow("▤", ascii: nil),
    .clipboard: GlyphRow("▤", ascii: nil),
    .save: GlyphRow("⎙", ascii: nil),
    .inbox: GlyphRow("⌸", ascii: nil),
    .image: GlyphRow(nerdFont: "\u{F03E}", "[img]", ascii: "[img]"),
    .newspaper: GlyphRow("▤", ascii: nil),
    .trash: GlyphRow("⌫", ascii: nil),
    .branch: GlyphRow(nerdFont: "\u{F1D3}", "⎇", ascii: "git:"),
    .commit: GlyphRow("⊸", ascii: "o"),
    .merge: GlyphRow("⑂", ascii: nil),
    .rebase: GlyphRow("⑂", ascii: nil),
    .pull: GlyphRow("⇣", ascii: "v"),
    .push: GlyphRow("⇡", ascii: "^"),
    .fetch: GlyphRow("⇣", ascii: "v"),
    .stash: GlyphRow("⌸", ascii: nil),
    .cherry: GlyphRow("⊚", ascii: nil),
    .diff: GlyphRow(nerdFont: "\u{EAE9}", "±", ascii: "+-"),
    .unified: GlyphRow("≡", ascii: "="),
    .split: GlyphRow("◫", ascii: "|"),
    .splitDown: GlyphRow("⊟", ascii: "="),
    .revert: GlyphRow("↩", ascii: "<"),
    .history: GlyphRow("↺", ascii: nil),
    .play: GlyphRow("▶", ascii: ">"),
    .pause: GlyphRow("⏸", ascii: "="),
    .stop: GlyphRow(nerdFont: "\u{F28D}", "■", ascii: "[#]"),
    .rewind: GlyphRow("«", ascii: "<<"),
    .fastForward: GlyphRow("»", ascii: ">>"),
    .frameNext: GlyphRow("⏭", ascii: ">"),
    .framePrevious: GlyphRow("⏮", ascii: "<"),
    .repeat: GlyphRow("↻", ascii: nil),
    .redo: GlyphRow("↪", ascii: ">"),
    .undo: GlyphRow("↩", ascii: "<"),
    .run: GlyphRow("▶", ascii: ">"),
    .reel: GlyphRow("⊚", ascii: nil),
    .microphone: GlyphRow("⍝", ascii: nil),
    .wave: GlyphRow("∿", ascii: "~"),
    .vibrate: GlyphRow("≋", ascii: "~"),
    .power: GlyphRow("⏻", ascii: nil),
    .send: GlyphRow("➤", ascii: ">"),
    .share: GlyphRow("⇪", ascii: "^"),
    .open: GlyphRow("↗", ascii: "^"),
    .download: GlyphRow("⇩", ascii: "v"),
    .copy: GlyphRow("❐", ascii: nil),
    .scissors: GlyphRow("✂", ascii: nil),
    .bold: GlyphRow("B", ascii: "B"),
    .italic: GlyphRow("I", ascii: "I"),
    .underline: GlyphRow("U", ascii: "U"),
    .type: GlyphRow("T", ascii: "T"),
    .alignLeft: GlyphRow("⫷", ascii: nil),
    .alignCenter: GlyphRow("≡", ascii: "="),
    .alignRight: GlyphRow("⫸", ascii: nil),
    .alignJustify: GlyphRow("≣", ascii: "="),
    .pen: GlyphRow("✎", ascii: nil),
    .eraser: GlyphRow("⌫", ascii: nil),
    .wand: GlyphRow("⁂", ascii: "*"),
    .cursor: GlyphRow(nerdFont: "\u{F054}", "❯", ascii: ">"),
    .selection: GlyphRow("⬚", ascii: nil),
    .pathInsert: GlyphRow("⤷", ascii: ">"),
    .prompt: GlyphRow("❯", ascii: ">"),
    .vector: GlyphRow("⤡", ascii: nil),
    .blur: GlyphRow("░", ascii: "."),
    .ink: GlyphRow("◆", ascii: nil),
    .palette: GlyphRow("◑", ascii: nil),
    .columns: GlyphRow("◫", ascii: "|"),
    .grid: GlyphRow(nerdFont: "\u{F00A}", "▦", ascii: "grid"),
    .sidebar: GlyphRow("◧", ascii: "|"),
    .tabsHorizontal: GlyphRow("⊓", ascii: nil),
    .tabsVertical: GlyphRow("⊏", ascii: nil),
    .dockUp: GlyphRow("⬒", ascii: nil),
    .dockDown: GlyphRow("⬓", ascii: nil),
    .dockLeft: GlyphRow("◧", ascii: nil),
    .dockRight: GlyphRow("◨", ascii: nil),
    .pictureInPicture: GlyphRow("◳", ascii: nil),
    .pictureInPictureTopLeft: GlyphRow("◰", ascii: nil),
    .pictureInPictureTopRight: GlyphRow("◳", ascii: nil),
    .pictureInPictureBottomLeft: GlyphRow("◱", ascii: nil),
    .pictureInPictureExit: GlyphRow("◲", ascii: nil),
    .layers: GlyphRow("≋", ascii: "="),
    .stack: GlyphRow("⧈", ascii: "="),
    .kanban: GlyphRow("▥", ascii: nil),
    .canvas: GlyphRow("▢", ascii: nil),
    .diagram: GlyphRow("⧉", ascii: nil),
    .flow: GlyphRow("⇢", ascii: ">"),
    .peek: GlyphRow("◔", ascii: nil),
    .tree: GlyphRow("⊢", ascii: nil),
    .box: GlyphRow("☐", ascii: nil),
    .eye: GlyphRow("◉", ascii: "o"),
    .eyeOff: GlyphRow("⦸", ascii: nil),
    .terminal: GlyphRow(nerdFont: "\u{F120}", nil, ascii: "term"),
    .code: GlyphRow("⟨", ascii: "<>"),
    .braces: GlyphRow("❴", ascii: "{}"),
    .binary: GlyphRow("⑊", ascii: "01"),
    .bug: GlyphRow("✱", ascii: "*"),
    .cpu: GlyphRow("▣", ascii: nil),
    .database: GlyphRow("⛁", ascii: nil),
    .server: GlyphRow("▤", ascii: nil),
    .laptop: GlyphRow("⌨", ascii: nil),
    .monitor: GlyphRow("▭", ascii: nil),
    .gauge: GlyphRow("◔", ascii: nil),
    .activity: GlyphRow(nerdFont: "\u{F110}", "∿", ascii: "[~]"),
    .chart: GlyphRow("▅", ascii: nil),
    .plug: GlyphRow("⏚", ascii: nil),
    .puzzle: GlyphRow("✣", ascii: nil),
    .wrench: GlyphRow("⚒", ascii: nil),
    .gear: GlyphRow(nerdFont: "\u{F013}", "⚙", ascii: "gear"),
    .sliders: GlyphRow("⫶", ascii: nil),
    .stethoscope: GlyphRow("⚕", ascii: nil),
    .hash: GlyphRow("#", ascii: "#"),
    .tag: GlyphRow("⌗", ascii: "#"),
    .link: GlyphRow("⛓", ascii: "&"),
    .globe: GlyphRow("◍", ascii: "@"),
    .broadcast: GlyphRow("⦿", ascii: nil),
    .search: GlyphRow(nerdFont: "\u{F002}", nil, ascii: "[/]"),
    .funnel: GlyphRow("⏷", ascii: "v"),
    .funnelXmark: GlyphRow("⏷", ascii: "v"),
    .sortXmark: GlyphRow("⇅", ascii: nil),
    .swap: GlyphRow("⇄", ascii: nil),
    .list: GlyphRow(nerdFont: "\u{F03A}", "≡", ascii: "list"),
    .listChecks: GlyphRow("☑", ascii: nil),
    .pin: GlyphRow("⚲", ascii: nil),
    .keyboard: GlyphRow("⌨", ascii: nil),
    .user: GlyphRow("◯", ascii: "@"),
    .users: GlyphRow("⚇", ascii: "@"),
    .message: GlyphRow("✉", ascii: "@"),
    .brain: GlyphRow("⚛", ascii: nil),
    .sparkle: GlyphRow("✦", ascii: "*"),
    .lightbulb: GlyphRow("☀", ascii: nil),
    .bolt: GlyphRow("ϟ", ascii: "!"),
    .flame: GlyphRow("♨", ascii: nil),
    .rocket: GlyphRow("⇑", ascii: "^"),
    .moon: GlyphRow("☾", ascii: nil),
    .sun: GlyphRow("☼", ascii: "*"),
    .cart: GlyphRow("⊻", ascii: nil),
    .footprints: GlyphRow("⁘", ascii: nil),
    .scale: GlyphRow("⚖", ascii: nil),
    .logIn: GlyphRow("⇲", ascii: ">"),
    .logOut: GlyphRow("⇱", ascii: "<"),
    .idle: GlyphRow(nerdFont: "\u{F10C}", "○", ascii: "[-]"),
    .parked: GlyphRow(nerdFont: "\u{F04C}", "⏸", ascii: "[|]"),
    .stopped: GlyphRow(nerdFont: "\u{F28D}", "⏹", ascii: "[#]"),
    .enabled: GlyphRow(nerdFont: "\u{F111}", "●", ascii: "[x]"),
    .home: GlyphRow(nerdFont: "\u{F015}", nil, ascii: "home"),
    .mail: GlyphRow(nerdFont: "\u{F0E0}", "✉", ascii: "[@]"),
    .fileDiff: GlyphRow(nerdFont: "\u{EAE9}", "▤", ascii: "[F]"),
    .secret: GlyphRow(nerdFont: "\u{F023}", nil, ascii: "[**]"),
  ]

  /// The role an icon takes where its container gives it none: the tone of `check`, `xmark`,
  /// `warning`, and `info`, `secondary` for `clock`, `image`, `lock`, and `secret`, and
  /// `accent` for every other icon.
  package var defaultRole: StyleRole {
    switch self {
    case .check: .success
    case .clock, .image, .lock, .secret: .secondary
    case .info: .info
    case .warning: .warning
    case .xmark: .error
    default: .accent
    }
  }

  /// The listed icon whose Nerd Font glyph is `codepoint`, as an `icon` text span names
  /// its icon; nil for a codepoint no listed icon has.
  package init?(nerdFont codepoint: Unicode.Scalar) {
    guard let name = Self.byCodepoint[codepoint] else {
      return nil
    }
    self = name
  }

  /// The icon's glyph in `charset`, from the design catalog's icon catalog.
  ///
  /// Under a Nerd Font an icon with a codepoint is that glyph and its blank cell, and any
  /// other icon its Unicode glyph. A program's icon, a Material glyph, a provider's logo,
  /// `logo`, and `tern` have no glyph in any charset and draw nothing.
  package func glyph(in charset: Charset) -> Glyph {
    Self.rows[self]?.glyph(in: charset) ?? .none
  }
}
