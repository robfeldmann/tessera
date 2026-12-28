/// The words the library draws itself, or gives as a name to whoever reads the screen another
/// way: the name of a key on its cap, the action beside it in a legend, the name of the divider
/// between two panes.
///
/// They are English until a program sets its own with ``View/wording(_:)``. A program starts
/// from the English words and replaces those it wants, so a word it leaves alone, or one a
/// later release adds, reads English:
///
/// ```swift
/// extension Wording {
///   static let german: Self = {
///     var words = Self()
///     words.keys.space = "Leertaste"
///     words.legend.back = "zurück"
///     words.splitView.resizePanes = "Bereiche anpassen"
///     return words
///   }()
/// }
///
/// ContentView().wording(.german)
/// ```
///
/// A sentence with a value or a count in it is a function of them, never parts to be joined,
/// so a language puts them in its own order and picks the plural by its own rule. A count
/// arrives as a number, and the function writes its digits as its language does.
///
/// Two places that read the same in English have a word each where another language may tell
/// them apart. The words a program passes to a view are the program's already, and neither the
/// names of events and props nor the calendar's names of months and days are here.
///
/// Build a wording once, in a `static let`. Two wordings are equal when their words are, but
/// a function equals only itself, so one built in a `body` counts as a change each time and
/// everything that draws a word is drawn again.
public struct Wording: Equatable, Sendable {
  /// All the words. A property for each group on ``Wording`` reaches in here.
  private struct Groups: Equatable {
    var attachment = Attachment()
    var breadcrumb = Breadcrumb()
    var card = Card()
    var carousel = Carousel()
    var chart = Chart()
    var checklist = Checklist()
    var code = Code()
    var confirm = Confirm()
    var date = Date()
    var diff = Diff()
    var doc = Doc()
    var empty = Empty()
    var image = Image()
    var input = Input()
    var json = JSON()
    var keys = Keys()
    var legend = Legend()
    var lines = Lines()
    var message = Message()
    var nav = Nav()
    var otp = Otp()
    var overlay = Overlay()
    var pager = Pager()
    var picker = Picker()
    var pickerSheet = PickerSheet()
    var questions = Questions()
    var scroll = Scroll()
    var splitView = SplitView()
    var stacktrace = Stacktrace()
    var table = Table()
    var tabs = Tabs()
    var toggle = Toggle()
    var units = Units()
  }

  /// Every view that draws a word holds a wording, so a wording is one reference, shared
  /// until it changes.
  private final class Storage: @unchecked Sendable {
    var groups: Groups

    init(_ groups: Groups) {
      self.groups = groups
    }
  }

  private static let english = Storage(Groups())

  private var storage = Self.english

  /// The words of an attachment.
  @_spi(Kinds) public var attachment: Attachment {
    _read { yield storage.groups.attachment }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.attachment
    }
  }

  /// The words of a breadcrumb.
  @_spi(Kinds) public var breadcrumb: Breadcrumb {
    _read { yield storage.groups.breadcrumb }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.breadcrumb
    }
  }

  /// The words of a card.
  @_spi(Kinds) public var card: Card {
    _read { yield storage.groups.card }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.card
    }
  }

  /// The words of a carousel.
  @_spi(Kinds) public var carousel: Carousel {
    _read { yield storage.groups.carousel }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.carousel
    }
  }

  /// The words of a chart.
  @_spi(Kinds) public var chart: Chart {
    _read { yield storage.groups.chart }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.chart
    }
  }

  /// The words of a checklist.
  @_spi(Kinds) public var checklist: Checklist {
    _read { yield storage.groups.checklist }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.checklist
    }
  }

  /// The words of a block of code.
  @_spi(Kinds) public var code: Code {
    _read { yield storage.groups.code }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.code
    }
  }

  /// The words of a confirm.
  @_spi(Kinds) public var confirm: Confirm {
    _read { yield storage.groups.confirm }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.confirm
    }
  }

  /// The words of a calendar and the field that opens one.
  @_spi(Kinds) public var date: Date {
    _read { yield storage.groups.date }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.date
    }
  }

  /// The words of a diff.
  @_spi(Kinds) public var diff: Diff {
    _read { yield storage.groups.diff }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.diff
    }
  }

  /// The words of a document.
  @_spi(Kinds) public var doc: Doc {
    _read { yield storage.groups.doc }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.doc
    }
  }

  /// The words of an empty state.
  @_spi(Kinds) public var empty: Empty {
    _read { yield storage.groups.empty }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.empty
    }
  }

  /// The words of an image.
  @_spi(Kinds) public var image: Image {
    _read { yield storage.groups.image }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.image
    }
  }

  /// The words of an input.
  @_spi(Kinds) public var input: Input {
    _read { yield storage.groups.input }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.input
    }
  }

  /// The words of a text that is not JSON.
  @_spi(Kinds) public var json: JSON {
    _read { yield storage.groups.json }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.json
    }
  }

  /// The names of the keys, on a keycap and in a key legend.
  public var keys: Keys {
    _read { yield storage.groups.keys }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.keys
    }
  }

  /// The words for what a key does, beside it in a key legend.
  public var legend: Legend {
    _read { yield storage.groups.legend }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.legend
    }
  }

  /// The words for lines that are folded or hidden, in every kind that has some.
  @_spi(Kinds) public var lines: Lines {
    _read { yield storage.groups.lines }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.lines
    }
  }

  /// The words of a message.
  @_spi(Kinds) public var message: Message {
    _read { yield storage.groups.message }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.message
    }
  }

  /// The words of a nav.
  @_spi(Kinds) public var nav: Nav {
    _read { yield storage.groups.nav }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.nav
    }
  }

  /// The words of a one-time code.
  @_spi(Kinds) public var otp: Otp {
    _read { yield storage.groups.otp }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.otp
    }
  }

  /// The words of an overlay.
  @_spi(Kinds) public var overlay: Overlay {
    _read { yield storage.groups.overlay }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.overlay
    }
  }

  /// The words of a pager.
  @_spi(Kinds) public var pager: Pager {
    _read { yield storage.groups.pager }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.pager
    }
  }

  /// The words of a picker.
  @_spi(Kinds) public var picker: Picker {
    _read { yield storage.groups.picker }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.picker
    }
  }

  /// The words of a picker sheet.
  @_spi(Kinds) public var pickerSheet: PickerSheet {
    _read { yield storage.groups.pickerSheet }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.pickerSheet
    }
  }

  /// The words of a questionnaire.
  @_spi(Kinds) public var questions: Questions {
    _read { yield storage.groups.questions }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.questions
    }
  }

  /// The words of a scroll.
  @_spi(Kinds) public var scroll: Scroll {
    _read { yield storage.groups.scroll }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.scroll
    }
  }

  /// The words of a split view.
  public var splitView: SplitView {
    _read { yield storage.groups.splitView }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.splitView
    }
  }

  /// The words of a stack trace.
  @_spi(Kinds) public var stacktrace: Stacktrace {
    _read { yield storage.groups.stacktrace }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.stacktrace
    }
  }

  /// The words of a table.
  @_spi(Kinds) public var table: Table {
    _read { yield storage.groups.table }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.table
    }
  }

  /// The words of a tabs.
  @_spi(Kinds) public var tabs: Tabs {
    _read { yield storage.groups.tabs }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.tabs
    }
  }

  /// The words of a toggle.
  @_spi(Kinds) public var toggle: Toggle {
    _read { yield storage.groups.toggle }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.toggle
    }
  }

  /// The words for the units of a length of time.
  @_spi(Kinds) public var units: Units {
    _read { yield storage.groups.units }
    _modify {
      ensureUniqueStorage()
      yield &storage.groups.units
    }
  }

  /// The English words.
  public init() {}

  public static func == (one: Self, other: Self) -> Bool {
    one.storage === other.storage || one.storage.groups == other.storage.groups
  }

  private mutating func ensureUniqueStorage() {
    if !isKnownUniquelyReferenced(&storage) {
      storage = Storage(storage.groups)
    }
  }
}

// MARK: - Environment

private enum WordingKey: EnvironmentKey {
  static let defaultValue = Wording()
}

extension EnvironmentValues {
  /// The words the library draws itself, for a view of the program's own that says the same.
  ///
  /// ```swift
  /// EnvironmentReader { environment in
  ///   Text(environment.wording.legend.back)
  /// }
  /// ```
  public var wording: Wording {
    get { self[WordingKey.self] }
    set { self[WordingKey.self] = newValue }
  }
}

extension View {
  /// Sets the words the library draws itself in this view: once, on the root of a program.
  ///
  /// Dialogs, menus and every other layer opened from this view take them too. See
  /// ``Wording`` for how a program writes its own.
  ///
  /// Pass a wording held in a `static let`. A function is equal only to itself, so a wording
  /// that writes a sentence in a `body` is a new one each time the body runs, and every view
  /// that draws a word is then drawn again.
  public func wording(_ wording: Wording) -> some View {
    environment(\.wording, wording)
  }
}

// MARK: - Sentences

/// A function that writes a sentence, held so that a group of words can be compared: a
/// function equals only itself.
@_spi(Kinds)
@propertyWrapper
public struct _WordingSentence<Function: Sendable>: Equatable, Sendable {
  private final class Box: Sendable {
    let function: Function

    init(_ function: Function) {
      self.function = function
    }
  }

  private var box: Box

  public var wrappedValue: Function {
    get { box.function }
    set { box = Box(newValue) }
  }

  public init(wrappedValue: Function) {
    box = Box(wrappedValue)
  }

  public static func == (one: Self, other: Self) -> Bool {
    one.box === other.box
  }
}

extension Wording {
  /// `number` with a comma between every three digits, as the English words write one.
  package static func grouped(_ number: Int) -> String {
    let digits = String(abs(number))
    var grouped = ""
    for (offset, digit) in digits.enumerated() {
      if offset > 0, (digits.count - offset).isMultiple(of: 3) {
        grouped.append(",")
      }
      grouped.append(digit)
    }
    return number < 0 ? "-" + grouped : grouped
  }

  /// `bytes` in the decimal unit that keeps it under a thousand, with one decimal below ten.
  static func size(_ bytes: Int) -> String {
    let units = ["B", "kB", "MB", "GB", "TB"]
    var unit = 0
    var divisor = 1
    while bytes / divisor >= 1_000, unit < units.count - 1 {
      divisor *= 1_000
      unit += 1
    }
    let whole = bytes / divisor
    guard unit > 0, whole < 10 else {
      return "\(whole) \(units[unit])"
    }
    let tenth = bytes % divisor * 10 / divisor
    return tenth == 0 ? "\(whole) \(units[unit])" : "\(whole).\(tenth) \(units[unit])"
  }
}
