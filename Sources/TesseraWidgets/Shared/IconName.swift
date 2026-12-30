import TesseraCore

/// The name of an icon in the library's set: one of the icons it lists, a program's icon, a
/// file or folder glyph from Material Icon Theme, or a model provider's logo.
///
/// An icon is drawn with a glyph of the terminal's charset. An icon with none there, as a
/// program's icon, a Material glyph, and a provider's logo have in no charset, draws nothing.
public enum IconName: Hashable, PropValue, Sendable {
  /// The repeat icon, in the playback and actions group.
  case `repeat`
  /// The activity icon, in the development and system group.
  case activity
  /// The align center icon, in the text and editing group.
  case alignCenter
  /// The align justify icon, in the text and editing group.
  case alignJustify
  /// The align left icon, in the text and editing group.
  case alignLeft
  /// The align right icon, in the text and editing group.
  case alignRight
  /// The icon of `program`.
  case app(AppIcon)
  /// The arrow down icon, in the arrows and navigation group.
  case arrowDown
  /// The arrow left icon, in the arrows and navigation group.
  case arrowLeft
  /// The arrow right icon, in the arrows and navigation group.
  case arrowRight
  /// The arrow up icon, in the arrows and navigation group.
  case arrowUp
  /// The back icon, in the arrows and navigation group.
  case back
  /// The bell icon, in the status and alerts group.
  case bell
  /// The binary icon, in the development and system group.
  case binary
  /// The blur icon, in the text and editing group.
  case blur
  /// The bold icon, in the text and editing group.
  case bold
  /// The bolt icon, in the people and misc group.
  case bolt
  /// The box icon, in the layout and windows group.
  case box
  /// The braces icon, in the development and system group.
  case braces
  /// The brain icon, in the people and misc group.
  case brain
  /// The branch icon, in the version control group.
  case branch
  /// The broadcast icon, in the development and system group.
  case broadcast
  /// The bug icon, in the development and system group.
  case bug
  /// The canvas icon, in the layout and windows group.
  case canvas
  /// The cart icon, in the people and misc group.
  case cart
  /// The chart icon, in the development and system group.
  case chart
  /// The check icon, in the status and alerts group.
  case check
  /// The cherry icon, in the version control group.
  case cherry
  /// The chevron down icon, in the arrows and navigation group.
  case chevronDown
  /// The chevron right icon, in the arrows and navigation group.
  case chevronRight
  /// The chevron up icon, in the arrows and navigation group.
  case chevronUp
  /// The clipboard icon, in the files and documents group.
  case clipboard
  /// The clock icon, in the status and alerts group.
  case clock
  /// The code icon, in the development and system group.
  case code
  /// The columns icon, in the layout and windows group.
  case columns
  /// The commit icon, in the version control group.
  case commit
  /// The compass icon, in the arrows and navigation group.
  case compass
  /// The copy icon, in the playback and actions group.
  case copy
  /// The corner down right icon, in the arrows and navigation group.
  case cornerDownRight
  /// The cpu icon, in the development and system group.
  case cpu
  /// The cursor icon, in the text and editing group.
  case cursor
  /// The database icon, in the development and system group.
  case database
  /// The diagram icon, in the layout and windows group.
  case diagram
  /// The diff icon, in the version control group.
  case diff
  /// The dock down icon, in the layout and windows group.
  case dockDown
  /// The dock left icon, in the layout and windows group.
  case dockLeft
  /// The dock right icon, in the layout and windows group.
  case dockRight
  /// The dock up icon, in the layout and windows group.
  case dockUp
  /// The document icon, in the files and documents group.
  case document
  /// The download icon, in the playback and actions group.
  case download
  /// The enabled icon, in the status and alerts group.
  case enabled
  /// The eraser icon, in the text and editing group.
  case eraser
  /// The expand icon, in the arrows and navigation group.
  case expand
  /// The eye icon, in the layout and windows group.
  case eye
  /// The eye off icon, in the layout and windows group.
  case eyeOff
  /// The fast forward icon, in the playback and actions group.
  case fastForward
  /// The fetch icon, in the version control group.
  case fetch
  /// The file icon, in the files and documents group.
  case file
  /// The file code icon, in the files and documents group.
  case fileCode
  /// The file diff icon, in the files and documents group.
  case fileDiff
  /// The file image icon, in the files and documents group.
  case fileImage
  /// The file PDF icon, in the files and documents group.
  case filePDF
  /// The file plus icon, in the files and documents group.
  case filePlus
  /// The files icon, in the files and documents group.
  case files
  /// The fit icon, in the arrows and navigation group.
  case fit
  /// The flame icon, in the people and misc group.
  case flame
  /// The flow icon, in the layout and windows group.
  case flow
  /// The folder icon, in the files and documents group.
  case folder
  /// The folder go icon, in the files and documents group.
  case folderGo
  /// The folder minus icon, in the files and documents group.
  case folderMinus
  /// The folder open icon, in the files and documents group.
  case folderOpen
  /// The folder plus icon, in the files and documents group.
  case folderPlus
  /// The footprints icon, in the people and misc group.
  case footprints
  /// The forward icon, in the arrows and navigation group.
  case forward
  /// The frame next icon, in the playback and actions group.
  case frameNext
  /// The frame previous icon, in the playback and actions group.
  case framePrevious
  /// The funnel icon, in the development and system group.
  case funnel
  /// The funnel xmark icon, in the development and system group.
  case funnelXmark
  /// The gauge icon, in the development and system group.
  case gauge
  /// The gear icon, in the development and system group.
  case gear
  /// The globe icon, in the development and system group.
  case globe
  /// The grid icon, in the layout and windows group.
  case grid
  /// The grip icon, in the arrows and navigation group.
  case grip
  /// The hash icon, in the development and system group.
  case hash
  /// The help icon, in the status and alerts group.
  case help
  /// The history icon, in the version control group.
  case history
  /// The home icon, in the people and misc group.
  case home
  /// The idle icon, in the status and alerts group.
  case idle
  /// The image icon, in the files and documents group.
  case image
  /// The inbox icon, in the files and documents group.
  case inbox
  /// The info icon, in the status and alerts group.
  case info
  /// The ink icon, in the text and editing group.
  case ink
  /// The italic icon, in the text and editing group.
  case italic
  /// The kanban icon, in the layout and windows group.
  case kanban
  /// The key icon, in the status and alerts group.
  case key
  /// The keyboard icon, in the development and system group.
  case keyboard
  /// The key round icon, in the status and alerts group.
  case keyRound
  /// The laptop icon, in the development and system group.
  case laptop
  /// The layers icon, in the layout and windows group.
  case layers
  /// The lightbulb icon, in the people and misc group.
  case lightbulb
  /// The link icon, in the development and system group.
  case link
  /// The list icon, in the development and system group.
  case list
  /// The list checks icon, in the development and system group.
  case listChecks
  /// The lock icon, in the status and alerts group.
  case lock
  /// The log in icon, in the people and misc group.
  case logIn
  /// The logo icon, in the apps and brands group.
  case logo
  /// The log out icon, in the people and misc group.
  case logOut
  /// The mail icon, in the people and misc group.
  case mail
  /// The markdown icon, in the files and documents group.
  case markdown
  /// The Material Icon Theme glyph `id`, such as a language's file icon or a folder's.
  case material(String)
  /// The merge icon, in the version control group.
  case merge
  /// The message icon, in the people and misc group.
  case message
  /// The microphone icon, in the playback and actions group.
  case microphone
  /// The minimize icon, in the arrows and navigation group.
  case minimize
  /// The minus icon, in the status and alerts group.
  case minus
  /// The monitor icon, in the development and system group.
  case monitor
  /// The moon icon, in the people and misc group.
  case moon
  /// The more icon, in the arrows and navigation group.
  case more
  /// The newspaper icon, in the files and documents group.
  case newspaper
  /// The note icon, in the files and documents group.
  case note
  /// The open icon, in the playback and actions group.
  case open
  /// The palette icon, in the text and editing group.
  case palette
  /// The parked icon, in the status and alerts group.
  case parked
  /// The path insert icon, in the text and editing group.
  case pathInsert
  /// The pause icon, in the playback and actions group.
  case pause
  /// The peek icon, in the layout and windows group.
  case peek
  /// The pen icon, in the text and editing group.
  case pen
  /// The picture in picture icon, in the layout and windows group.
  case pictureInPicture
  /// The picture in picture bottom left icon, in the layout and windows group.
  case pictureInPictureBottomLeft
  /// The picture in picture exit icon, in the layout and windows group.
  case pictureInPictureExit
  /// The picture in picture top left icon, in the layout and windows group.
  case pictureInPictureTopLeft
  /// The picture in picture top right icon, in the layout and windows group.
  case pictureInPictureTopRight
  /// The pi mark icon, in the apps and brands group.
  case piMark
  /// The pin icon, in the development and system group.
  case pin
  /// The play icon, in the playback and actions group.
  case play
  /// The plug icon, in the development and system group.
  case plug
  /// The plus icon, in the status and alerts group.
  case plus
  /// The power icon, in the playback and actions group.
  case power
  /// The prompt icon, in the text and editing group.
  case prompt
  /// The logo of the model provider `id`, as the provider names itself.
  case provider(String)
  /// The pull icon, in the version control group.
  case pull
  /// The push icon, in the version control group.
  case push
  /// The puzzle icon, in the development and system group.
  case puzzle
  /// The rebase icon, in the version control group.
  case rebase
  /// The redo icon, in the playback and actions group.
  case redo
  /// The reel icon, in the playback and actions group.
  case reel
  /// The revert icon, in the version control group.
  case revert
  /// The rewind icon, in the playback and actions group.
  case rewind
  /// The rocket icon, in the people and misc group.
  case rocket
  /// The run icon, in the playback and actions group.
  case run
  /// The save icon, in the files and documents group.
  case save
  /// The scale icon, in the people and misc group.
  case scale
  /// The scissors icon, in the playback and actions group.
  case scissors
  /// The search icon, in the development and system group.
  case search
  /// The secret icon, in the development and system group.
  case secret
  /// The selection icon, in the text and editing group.
  case selection
  /// The send icon, in the playback and actions group.
  case send
  /// The server icon, in the development and system group.
  case server
  /// The share icon, in the playback and actions group.
  case share
  /// The shield icon, in the status and alerts group.
  case shield
  /// The shield alert icon, in the status and alerts group.
  case shieldAlert
  /// The shrink icon, in the arrows and navigation group.
  case shrink
  /// The sidebar icon, in the layout and windows group.
  case sidebar
  /// The slash icon, in the status and alerts group.
  case slash
  /// The slash circle icon, in the status and alerts group.
  case slashCircle
  /// The sliders icon, in the development and system group.
  case sliders
  /// The sort xmark icon, in the development and system group.
  case sortXmark
  /// The sparkle icon, in the people and misc group.
  case sparkle
  /// The split icon, in the version control group.
  case split
  /// The split down icon, in the version control group.
  case splitDown
  /// The stack icon, in the layout and windows group.
  case stack
  /// The stash icon, in the version control group.
  case stash
  /// The stethoscope icon, in the development and system group.
  case stethoscope
  /// The stop icon, in the playback and actions group.
  case stop
  /// The stopped icon, in the status and alerts group.
  case stopped
  /// The sun icon, in the people and misc group.
  case sun
  /// The swap icon, in the development and system group.
  case swap
  /// The tabs horizontal icon, in the layout and windows group.
  case tabsHorizontal
  /// The tabs vertical icon, in the layout and windows group.
  case tabsVertical
  /// The tag icon, in the development and system group.
  case tag
  /// The terminal icon, in the development and system group.
  case terminal
  /// The tern icon, in the apps and brands group.
  case tern
  /// The timer icon, in the status and alerts group.
  case timer
  /// The trash icon, in the files and documents group.
  case trash
  /// The tree icon, in the layout and windows group.
  case tree
  /// The type icon, in the text and editing group.
  case type
  /// The underline icon, in the text and editing group.
  case underline
  /// The undo icon, in the playback and actions group.
  case undo
  /// The unified icon, in the version control group.
  case unified
  /// The user icon, in the people and misc group.
  case user
  /// The users icon, in the people and misc group.
  case users
  /// The vector icon, in the text and editing group.
  case vector
  /// The vibrate icon, in the playback and actions group.
  case vibrate
  /// The wand icon, in the text and editing group.
  case wand
  /// The warning icon, in the status and alerts group.
  case warning
  /// The wave icon, in the playback and actions group.
  case wave
  /// The wrench icon, in the development and system group.
  case wrench
  /// The xmark icon, in the status and alerts group.
  case xmark
  /// The xmark circle icon, in the status and alerts group.
  case xmarkCircle
  /// The zoom in icon, in the arrows and navigation group.
  case zoomIn
  /// The zoom out icon, in the arrows and navigation group.
  case zoomOut

  /// Every listed icon, in the order of their names.
  package static let listed: [Self] = [
    .activity, .alignCenter, .alignJustify, .alignLeft, .alignRight, .arrowDown,
    .arrowLeft, .arrowRight, .arrowUp, .back, .bell, .binary, .blur, .bold, .bolt, .box,
    .braces, .brain, .branch, .broadcast, .bug, .canvas, .cart, .chart, .check, .cherry,
    .chevronDown, .chevronRight, .chevronUp, .clipboard, .clock, .code, .columns,
    .commit, .compass, .copy, .cornerDownRight, .cpu, .cursor, .database, .diagram,
    .diff, .dockDown, .dockLeft, .dockRight, .dockUp, .document, .download, .eraser,
    .expand, .eye, .eyeOff, .fastForward, .fetch, .file, .fileCode, .fileImage, .filePDF,
    .filePlus, .files, .fit, .flame, .flow, .folder, .folderGo, .folderMinus,
    .folderOpen, .folderPlus, .footprints, .forward, .frameNext, .framePrevious, .funnel,
    .funnelXmark, .gauge, .gear, .globe, .grid, .grip, .hash, .help, .history, .image,
    .inbox, .info, .ink, .italic, .kanban, .key, .keyboard, .keyRound, .laptop, .layers,
    .lightbulb, .link, .list, .listChecks, .lock, .logIn, .logo, .logOut, .markdown,
    .merge, .message, .microphone, .minimize, .minus, .monitor, .moon, .more, .newspaper,
    .note, .open, .palette, .pathInsert, .pause, .peek, .pen, .pictureInPicture,
    .pictureInPictureBottomLeft, .pictureInPictureExit, .pictureInPictureTopLeft,
    .pictureInPictureTopRight, .piMark, .pin, .play, .plug, .plus, .power, .prompt,
    .pull, .push, .puzzle, .rebase, .redo, .reel, .`repeat`, .revert, .rewind, .rocket,
    .run, .save, .scale, .scissors, .search, .selection, .send, .server, .share, .shield,
    .shieldAlert, .shrink, .sidebar, .slash, .slashCircle, .sliders, .sortXmark,
    .sparkle, .split, .splitDown, .stack, .stash, .stethoscope, .stop, .sun, .swap,
    .tabsHorizontal, .tabsVertical, .tag, .terminal, .tern, .timer, .trash, .tree, .type,
    .underline, .undo, .unified, .user, .users, .vector, .vibrate, .wand, .warning,
    .wave, .wrench, .xmark, .xmarkCircle, .zoomIn, .zoomOut,
  ]

  package static var propKinds: PropKinds { [.name, .record] }

  /// The icons the surface does not have, which the design catalog's icon catalog lists
  /// after the surface's own; they describe as the name of their case.
  package static let unlisted: [Self] = [
    .enabled, .fileDiff, .home, .idle, .mail, .parked, .secret, .stopped,
  ]

  package static var names: Set<String> {
    Set((listed + unlisted).map { String(describing: $0) })
  }

  package static var fields: Set<String> { ["app", "material", "provider"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .app(let program): .record(["app": program.descriptionValue])
    case .material(let id): .record(["material": .string(id)])
    case .provider(let id): .record(["provider": .string(id)])
    default: .name(String(describing: self))
    }
  }
}

/// A program that has an icon. The library has no glyph for one, so it draws nothing.
public enum AppIcon: NamedOption {
  /// The btop program.
  case btop
  /// The bun program.
  case bun
  /// The claude program.
  case claude
  /// The codex program.
  case codex
  /// The deno program.
  case deno
  /// The docker program.
  case docker
  /// The go program.
  case go
  /// The hammer program.
  case hammer
  /// The helix program.
  case helix
  /// The hermes program.
  case hermes
  /// The htop program.
  case htop
  /// The java program.
  case java
  /// The node program.
  case node
  /// The omp program.
  case omp
  /// The python program.
  case python
  /// The ruby program.
  case ruby
  /// The rust program.
  case rust
  /// The vim program.
  case vim
}
