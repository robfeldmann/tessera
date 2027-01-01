// Every word, with its English. A comment says where the word is drawn, and what it means
// where the English alone could be read two ways: whoever translates sees nothing else.
//
// A word is `package` while every view that draws it is, and becomes public with the first
// one that does. The words of a calendar and its field are public ahead of their views.

// MARK: - Shared

extension Wording {
  /// The names of the keys, as a keycap and a key legend spell them where a key has no glyph:
  /// `esc` and `space` always, the others in the ASCII charset.
  public struct Keys: Equatable, Sendable {
    public var alt = "alt"
    public var backspace = "bksp"
    /// The key macOS marks `⌘`.
    public var command = "cmd"
    public var control = "ctrl"
    /// The key that deletes forward.
    public var delete = "del"
    public var down = "down"
    public var end = "end"
    public var enter = "enter"
    public var escape = "esc"
    public var home = "home"
    public var left = "left"
    public var pageDown = "pgdn"
    public var pageUp = "pgup"
    public var right = "right"
    public var shift = "shift"
    public var space = "space"
    public var tab = "tab"
    public var up = "up"
  }

  /// What a key does, beside it in a key legend: `esc close`.
  public struct Legend: Equatable, Sendable {
    /// Goes to another action of a message or an attachment.
    public var action = "action"
    /// Goes back to the screen, the menu or the question before.
    public var back = "back"
    /// The title of a button or the name of a control, beside the key that presses it: `Save`
    /// is written `save` among the lower-case words of a legend.
    public var buttonTitle: @Sendable (_ title: String) -> String {
      get { buttonTitleSentence }
      set { buttonTitleSentence = newValue }
    }
    @_WordingSentence private var buttonTitleSentence:
      @Sendable (_ title: String) -> String = { $0.lowercased() }
    /// Gives up what was begun: half a range of days, a held thumb, a confirm, a note, a
    /// selection of words.
    public var cancel = "cancel"
    /// Goes back from a written answer to the choices of its question.
    public var choices = "choices"
    /// Chooses the option or the row under the cursor.
    public var choose = "choose"
    /// Empties an input.
    public var clear = "clear"
    /// Closes a layer, such as a menu, a calendar or a dialog.
    public var close = "close"
    /// Hides what is under a row of a tree in a search panel.
    public var closeBranch = "close"
    /// Opens the comment under the cursor in a document, or a new one on the selected words.
    public var comment = "comment"
    /// Goes to the day before or after.
    public var day = "day"
    /// Makes the number in an input smaller.
    public var decrease = "decrease"
    /// Ends the changing of a document's text, which keeps what was written.
    public var done = "done"
    /// Starts to change the text of a document.
    public var edit = "edit"
    /// Folds a phase of a checklist, or a run of library calls in a stack trace.
    public var fold = "fold"
    /// Hides the open steps of a checklist.
    public var hide = "hide"
    /// Moves the thumb of a slider up.
    public var higher = "higher"
    /// Makes the number in an input larger.
    public var increase = "increase"
    /// Answers the question of an action on a row with no, or closes a note whose text comes
    /// back when the note is opened again.
    public var keep = "keep"
    /// Leaves the popover of a checklist for the next view.
    public var leave = "leave"
    /// Moves the thumb of a slider down.
    public var lower = "lower"
    /// Opens a menu that has no title.
    public var menu = "menu"
    /// Goes to the menus of a menu bar.
    public var menus = "menus"
    /// Turns to the month before or after.
    public var month = "month"
    /// Opens the menu of the filters there is no room for.
    package var moreFilters = "more filters"
    /// Asks a pagination for more items.
    public var moreItems = "more"
    /// Opens the menu of the folded tabs, which a tab bar has no room for.
    public var moreTabs = "menu"
    /// Moves the cursor among rows, options, buttons or words.
    public var move = "move"
    /// Moves the divider between two panes.
    public var moveDivider = "move"
    /// Starts a new line in a text.
    public var newLine = "new line"
    /// Goes back to the newest of a text that is still arriving.
    public var newest = "newest"
    /// Goes to the next slide or menu.
    public var next = "next"
    /// Goes to the next part of a search panel.
    public var nextPart = "next part"
    /// Goes to the next question.
    public var nextQuestion = "next"
    /// Opens a row, a menu or a calendar.
    public var open = "open"
    /// Shows or hides what is under a row of a tree.
    public var openBranch = "open"
    /// Takes the other thumb of a slider of a range.
    public var otherThumb = "other thumb"
    /// Goes from a row of a tree to the one it is under.
    public var out = "out"
    /// Moves by a screenful.
    public var page = "page"
    /// Picks the day under the cursor.
    public var pickDay = "pick"
    /// Selects the row under the cursor, or takes it out of the selection.
    public var pickRow = "pick"
    /// Goes to the range of days before or after in the list beside a calendar.
    public var preset = "preset"
    /// Presses the button under the cursor.
    public var press = "press"
    /// Goes to the slide or the menu before.
    public var previous = "previous"
    /// Takes a thing away: an attachment's ×, and yes to a question about removing a row.
    public var remove = "remove"
    /// Puts the divider between two panes back where it was at first.
    public var resetDivider = "reset"
    /// Opens the menu of a search panel's scopes.
    public var scopes = "scopes"
    public var scroll = "scroll"
    /// Selects words of a document.
    public var select = "select"
    /// Shows the open steps of a checklist.
    public var show = "show"
    /// Shows the characters of a secret, or hides them.
    public var showOrHide = "show or hide"
    /// Goes on without an answer to the question.
    public var skip = "skip"
    /// Sorts a table by the column of the head the keys are on.
    public var sort = "sort"
    /// Sends a text or the answers.
    public var submit = "submit"
    /// Goes to the scope before or after in a search panel.
    public var switchScope = "scope"
    /// Goes to an entry of a tab bar by its digit.
    public var switchSection = "section"
    /// Goes to the tab before or after in a search panel.
    public var switchTab = "tab"
    /// Goes to the entry of a tab bar before or after the current one.
    public var switchView = "view"
    /// Takes back the pick of a question that takes one answer.
    public var takeBack = "take back"
    /// Ticks a choice of a question that takes several.
    public var tick = "tick"
    /// Goes to today in a calendar.
    public var today = "today"
    /// Turns a toggle on or off.
    public var toggle = "toggle"
    /// Turns a filter on or off.
    package var turnOnOrOff = "turn on or off"
    /// Unfolds a phase of a checklist, or a run of library calls in a stack trace.
    public var unfold = "unfold"
    /// Goes to the week before or after.
    public var week = "week"
  }

  /// Lines a kind counts, folds or hides.
  public struct Lines: Equatable, Sendable {
    /// The mark between the thousands of a count: ``Wording/groupingSeparator``.
    package var grouping = ","

    /// How many lines came before those that show.
    public var earlier: @Sendable (_ count: Int) -> String {
      get {
        earlierSentence ?? { [grouping] in
          "\(Wording.grouped($0, by: grouping)) earlier \($0 == 1 ? "line" : "lines")"
        }
      }
      set { earlierSentence = newValue }
    }
    @_WordingOverride private var earlierSentence: (@Sendable (_ count: Int) -> String)?
    /// How many lines a text has, after the name of a value in a JSON tree.
    public var inText: @Sendable (_ count: Int) -> String {
      get {
        inTextSentence ?? { [grouping] in
          "(\(Wording.grouped($0, by: grouping)) \($0 == 1 ? "line" : "lines"))"
        }
      }
      set { inTextSentence = newValue }
    }
    @_WordingOverride private var inTextSentence: (@Sendable (_ count: Int) -> String)?

    /// How many lines come after those that show.
    public var more: @Sendable (_ count: Int) -> String {
      get {
        moreSentence ?? { [grouping] in
          "\(Wording.grouped($0, by: grouping)) more \($0 == 1 ? "line" : "lines")"
        }
      }
      set { moreSentence = newValue }
    }
    @_WordingOverride private var moreSentence: (@Sendable (_ count: Int) -> String)?
    /// What `count` lines are called, where ``Scroll/newBelow`` counts them.
    public var noun: @Sendable (_ count: Int) -> String {
      get { nounSentence }
      set { nounSentence = newValue }
    }
    @_WordingSentence private var nounSentence: @Sendable (_ count: Int) -> String = {
      $0 == 1 ? "line" : "lines"
    }
    /// Folds the lines again.
    public var showLess = "Show less"
  }

  /// The units of a length of time, after its number: `2m 05s`, `450 ms`.
  public struct Units: Equatable, Sendable {
    public var day = "d"
    public var hour = "h"
    /// Minutes with a blank before them, in the value of a slider: `2 min 5 s`.
    public var longMinute = "min"
    public var millisecond = "ms"
    public var minute = "m"
    public var second = "s"
  }
}

// MARK: - Layout and chrome

extension Wording {
  /// The words of a card: how its work stands, in its head.
  public struct Card: Equatable, Sendable {
    /// The work waits for an answer.
    public var ask = "Ask"
    public var cancelled = "Canceled"
    public var done = "Done"
    public var failed = "Failed"
    public var pending = "Pending"
    public var running = "Running"
  }

  public struct Confirm: Equatable, Sendable {
    /// The button that does nothing.
    public var cancel = "Cancel"
  }

  /// The words of an `Empty` made with `search(text:)`.
  public struct Empty: Equatable, Sendable {
    /// The line under ``noResults``.
    public var noResultsAdvice = "Check the spelling or try a new search."
    /// The title where a search for `query` found nothing.
    public var noResults: @Sendable (_ query: String) -> String {
      get { noResultsSentence }
      set { noResultsSentence = newValue }
    }

    @_WordingSentence private var noResultsSentence:
      @Sendable (_ query: String) -> String = {
        "No results for \"\($0)\""
      }
  }

  public struct Overlay: Equatable, Sendable {
    /// The name of the button at the end of the head, which draws ``Keys/escape``.
    public var close = "Close"
  }

  /// The words of a scroll view's button over its last row, which counts what is below. A
  /// `noun` is the program's name for `count` of the things in it, `nil` when it gave none.
  public struct Scroll: Equatable, Sendable {
    /// The button that goes a screenful down, where nothing counts what is below.
    public var more = "More"

    /// The name of the button that goes to the end, where `count` things are new; `0` when
    /// none is.
    public var goToNewest: @Sendable (_ count: Int, _ noun: String?) -> String {
      get { goToNewestSentence }
      set { goToNewestSentence = newValue }
    }
    /// The button that goes a screenful down, with what is below it.
    public var moreBelow: @Sendable (_ count: Int, _ noun: String?) -> String {
      get { moreBelowSentence }
      set { moreBelowSentence = newValue }
    }
    /// The button that goes to the end, with what has come there since.
    public var newBelow: @Sendable (_ count: Int, _ noun: String?) -> String {
      get { newBelowSentence }
      set { newBelowSentence = newValue }
    }
    /// The name of the button that goes a screenful down; `count` is `0` when nothing counts
    /// what is below.
    public var pageDown: @Sendable (_ count: Int, _ noun: String?) -> String {
      get { pageDownSentence }
      set { pageDownSentence = newValue }
    }

    @_WordingSentence private var goToNewestSentence:
      @Sendable (_ count: Int, _ noun: String?) -> String = { count, noun in
        count > 0 ? "\(Self.tag(count, "new", noun)), go to newest" : "Go to newest"
      }
    @_WordingSentence private var moreBelowSentence:
      @Sendable (_ count: Int, _ noun: String?) -> String = { count, noun in
        Self.tag(count, "more", noun)
      }
    @_WordingSentence private var newBelowSentence:
      @Sendable (_ count: Int, _ noun: String?) -> String = { count, noun in
        Self.tag(count, "new", noun)
      }
    @_WordingSentence private var pageDownSentence:
      @Sendable (_ count: Int, _ noun: String?) -> String = { count, noun in
        "\(count > 0 ? Self.tag(count, "more", noun) : "More"), page down"
      }

    private static func tag(_ count: Int, _ state: String, _ noun: String?) -> String {
      "\(count > 999 ? "999+" : "\(count)") \(state)\(noun.map { " \($0)" } ?? "")"
    }
  }

  public struct SplitView: Equatable, Sendable {
    /// What a key legend says Tab goes to where the divider is next.
    public var divider = "divider"
    /// The name of the divider between two panes.
    public var resizePanes = "Resize panes"
  }
}

// MARK: - Lists and data

extension Wording {
  /// The words of an attached file: its state, its type and its buttons.
  public struct Attachment: Equatable, Sendable {
    /// The library's own ``size``, which takes the wording's decimal mark.
    private static let englishSize = _WordingSentence<@Sendable (Int) -> String> {
      Wording.size($0)
    }

    /// A failed upload the program gives no reason for.
    public var failed = "Upload failed"
    /// The type of a file that neither its name nor its media type tells, where another has
    /// `PNG` or `CSV`; also the name of one that has none. A tile has 14 cells for it.
    public var file = "File"
    /// A file that has arrived and is being read, where the program does not say what is done.
    public var processing = "Processing"
    /// The name of the × that takes the file away.
    public var remove = "Remove"
    /// The button of a failed upload.
    public var retry = "Retry"
    /// The size of a file: `212 kB`, `2.4 MB`.
    public var size: @Sendable (_ bytes: Int) -> String {
      get { sizeSentence.wrappedValue }
      set { sizeSentence.wrappedValue = newValue }
    }
    private var sizeSentence = Self.englishSize
    /// A file that is on its way.
    public var uploading = "Uploading"

    /// The size of a file of `bytes`: the program's own words for it, else the library's
    /// with `decimalSeparator`.
    package func written(size bytes: Int, decimalSeparator: String) -> String {
      sizeSentence == Self.englishSize
        ? Wording.size(bytes, decimalSeparator: decimalSeparator) : size(bytes)
    }
  }

  /// The words of a stack of avatars.
  public struct Avatars: Equatable, Sendable {
    /// The mark between the thousands of a count: ``Wording/groupingSeparator``.
    package var grouping = ","

    /// How many avatars a stack leaves out, on the tile after those that show: `+3`.
    public var more: @Sendable (_ count: Int) -> String {
      get {
        moreSentence ?? { [grouping] in "+\(Wording.grouped($0, by: grouping))" }
      }
      set { moreSentence = newValue }
    }
    @_WordingOverride private var moreSentence: (@Sendable (_ count: Int) -> String)?
  }

  /// The words of a breadcrumb.
  public struct Breadcrumb: Equatable, Sendable {
    /// The name of the fold that holds the `count` crumbs there is no room for.
    public var folded: @Sendable (_ count: Int) -> String {
      get { foldedSentence }
      set { foldedSentence = newValue }
    }
    @_WordingSentence private var foldedSentence: @Sendable (_ count: Int) -> String = {
      "\($0) folded"
    }
  }

  /// The words of a carousel: the names of what a press on its chrome goes to.
  public struct Carousel: Equatable, Sendable {
    public var next = "next"
    public var previous = "previous"
    /// The slide `number`, counted from 1, and its name when it has one.
    public var slide: @Sendable (_ number: Int, _ name: String?) -> String {
      get { slideSentence }
      set { slideSentence = newValue }
    }
    @_WordingSentence private var slideSentence:
      @Sendable (_ number: Int, _ name: String?) -> String = { number, name in
        name.map { "Slide \(number), \($0)" } ?? "Slide \(number)"
      }
  }

  /// The words of a chart: what follows a number that was shortened, such as `1.2k`.
  public struct Chart: Equatable, Sendable {
    /// After a number of thousand millions.
    public var billion = "B"
    /// After a number of millions.
    public var million = "M"
    /// After a number of thousands.
    public var thousand = "k"
  }

  /// The words of an image.
  public struct Image: Equatable, Sendable {
    /// In the box of a picture that is not drawn and has neither a description nor a file name.
    public var unnamed = "Image"
  }

  /// The words of a pagination. A `noun` is the program's name for its items, `nil` when it gave
  /// none. The numbers of ``page``, ``pageOf`` and ``range`` are drawn stronger than the rest.
  public struct Pagination: Equatable, Sendable {
    /// The mark between the thousands of a count: ``Wording/groupingSeparator``.
    package var grouping = ","

    /// Where every page shows and only pages are counted.
    public var allPagesShown: @Sendable (_ pages: Int) -> String {
      get {
        allPagesShownSentence ?? { [grouping] in
          "All \(Wording.grouped($0, by: grouping)) pages shown"
        }
      }
      set { allPagesShownSentence = newValue }
    }
    @_WordingOverride private var allPagesShownSentence:
      (@Sendable (_ pages: Int) -> String)?
    /// Where every item shows.
    public var allShown: @Sendable (_ items: Int, _ noun: String?) -> String {
      get {
        allShownSentence ?? { [grouping] items, noun in
          "All \(Wording.grouped(items, by: grouping))\(Self.after(noun)) shown"
        }
      }
      set { allShownSentence = newValue }
    }
    @_WordingOverride private var allShownSentence:
      (@Sendable (_ items: Int, _ noun: String?) -> String)?
    /// How many items follow, beside ``showMore``.
    public var itemsLeft: @Sendable (_ items: Int) -> String {
      get {
        itemsLeftSentence ?? { [grouping] in
          "\(Wording.grouped($0, by: grouping)) left"
        }
      }
      set { itemsLeftSentence = newValue }
    }
    @_WordingOverride private var itemsLeftSentence: (@Sendable (_ items: Int) -> String)?
    /// The button for more while they load.
    public var loading = "Loading…"
    /// The name of the arrow to the page after.
    public var next = "next"
    /// The current page, where nothing counts them.
    public var page: @Sendable (_ page: Int) -> String {
      get {
        pageSentence ?? { [grouping] in
          "Page \(Wording.grouped($0, by: grouping))"
        }
      }
      set { pageSentence = newValue }
    }
    @_WordingOverride private var pageSentence: (@Sendable (_ page: Int) -> String)?
    /// The current page among `pages`.
    public var pageOf: @Sendable (_ page: Int, _ pages: Int) -> String {
      get {
        pageOfSentence ?? { [grouping] page, pages in
          "Page \(Wording.grouped(page, by: grouping)) of \(Wording.grouped(pages, by: grouping))"
        }
      }
      set { pageOfSentence = newValue }
    }
    @_WordingOverride private var pageOfSentence:
      (@Sendable (_ page: Int, _ pages: Int) -> String)?
    /// How many pages follow, beside ``showMore``.
    public var pagesLeft: @Sendable (_ pages: Int) -> String {
      get {
        pagesLeftSentence ?? { [grouping] in
          "\(Wording.grouped($0, by: grouping)) \($0 == 1 ? "page" : "pages") left"
        }
      }
      set { pagesLeftSentence = newValue }
    }
    @_WordingOverride private var pagesLeftSentence: (@Sendable (_ pages: Int) -> String)?
    /// The name of the arrow to the page before.
    public var previous = "previous"
    /// The items the page shows, from `first` to `last` among `total`; all three are `0` where
    /// there is none.
    public var range:
      @Sendable (_ first: Int, _ last: Int, _ total: Int, _ noun: String?) -> String
    {
      get {
        rangeSentence ?? { [grouping] in
          "\(Self.shown(from: $0, to: $1, of: $2, by: grouping)) of \(Wording.grouped($2, by: grouping))\(Self.after($3))"
        }
      }
      set { rangeSentence = newValue }
    }
    @_WordingOverride private var rangeSentence:
      (@Sendable (_ first: Int, _ last: Int, _ total: Int, _ noun: String?) -> String)?
    /// The button for more: `items` of them, `nil` when nothing says how many.
    public var showMore: @Sendable (_ items: Int?, _ noun: String?) -> String {
      get {
        showMoreSentence ?? { [grouping] items, noun in
          "Show\(items.map { " \(Wording.grouped($0, by: grouping))" } ?? "") more\(Self.after(noun))"
        }
      }
      set { showMoreSentence = newValue }
    }
    @_WordingOverride private var showMoreSentence:
      (@Sendable (_ items: Int?, _ noun: String?) -> String)?

    private static func after(_ noun: String?) -> String {
      noun.map { " \($0)" } ?? ""
    }

    private static func shown(
      from first: Int, to last: Int, of total: Int, by grouping: String
    ) -> String {
      total == 0
        ? "0"
        : "\(Wording.grouped(first, by: grouping))–\(Wording.grouped(last, by: grouping))"
    }
  }

  /// The words of a table.
  public struct Table: Equatable, Sendable {
    /// The button that lets go of the selection.
    public var clear = "Clear"
    /// How many rows are selected.
    public var selected: @Sendable (_ rows: Int) -> String {
      get { selectedSentence }
      set { selectedSentence = newValue }
    }
    @_WordingSentence private var selectedSentence: @Sendable (_ rows: Int) -> String = {
      "\($0) selected"
    }
  }

  /// The words of a tab bar.
  public struct TabBar: Equatable, Sendable {
    /// The entry that holds those there is no room for, before their count.
    public var more = "More"
  }
}

// MARK: - Input

extension Wording {
  /// A day of the week.
  public enum Weekday: CaseIterable, Sendable {
    case monday
    case tuesday
    case wednesday
    case thursday
    case friday
    case saturday
    case sunday
  }

  /// The words of a calendar and of the field that opens one, and how they write a date.
  ///
  /// The names of months stand in a list from January, those of weekdays in one from Monday,
  /// whatever day a week starts on. A month without a name is written as its number, and a
  /// weekday without one has an empty heading.
  ///
  /// The order and the marks of a written date are a pattern, in the letters of Unicode's
  /// date formats:
  ///
  /// |Letters|What is written|
  /// |---|---|
  /// |`d`, `dd`|the day of the month, `dd` with two digits|
  /// |`M`, `MM`|the number of the month, `MM` with two digits|
  /// |`MMM`, `MMMM`|the month's name inside a date, short or whole|
  /// |`L` to `LLLL`|the same for a month alone, without a day|
  /// |`y`, `yy`|the year, `yy` with its last two digits|
  ///
  /// Every other character is written as it stands. A letter of the table that is a word of
  /// the language goes between apostrophes, as in `d 'de' MMM`, and two apostrophes write
  /// one. The ASCII charset writes the dashes, the ellipsis and the special spaces of a
  /// pattern as `-`, `...` and a blank.
  ///
  /// A pattern of two dates goes over to the second one at the first letter it repeats: in
  /// `MMM d – d, y` the second `d` is the last day.
  ///
  /// ```swift
  /// words.dates.shortMonthNames = [
  ///   "Jan", "Feb", "Mär", "Apr", "Mai", "Jun", "Jul", "Aug", "Sep", "Okt", "Nov", "Dez",
  /// ]
  /// words.dates.datePattern = "d. MMM y"
  /// words.dates.dateRangeInMonthPattern = "d.–d. MMM y"
  /// ```
  public struct Dates: Equatable, Sendable {
    /// The names of the months inside a date, none where they are ``monthNames``.
    private var inDateMonthNames: [String] = []
    /// The short names of the months inside a date, none where they are ``shortMonthNames``.
    private var inDateShortMonthNames: [String] = []

    /// A day in the field: `Oct 30, 2026`.
    public var datePattern = "MMM d, y"
    /// Two days of a month in the field: `Oct 19 – 30, 2026`.
    public var dateRangeInMonthPattern = "MMM d – d, y"
    /// Two days of a year in the field, in different months: `Oct 28 – Nov 3, 2026`.
    public var dateRangeInYearPattern = "MMM d – MMM d, y"
    /// Two days of different years, in the field and over a week:
    /// `Dec 28, 2026 – Jan 3, 2027`.
    public var dateRangePattern = "MMM d, y – MMM d, y"
    /// The day a week starts on, in a calendar the program gives none.
    public var firstWeekday = Weekday.monday
    /// The names of the twelve months, as one stands alone over a calendar.
    public var monthNames = [
      "January", "February", "March", "April", "May", "June", "July", "August",
      "September", "October", "November", "December",
    ]
    /// The names of the twelve months beside a day, which some languages put in another case.
    /// They are ``monthNames`` until set.
    public var monthNamesInDate: [String] {
      get { inDateMonthNames.isEmpty ? monthNames : inDateMonthNames }
      set { inDateMonthNames = newValue }
    }
    /// The month over a calendar: `October 2026`.
    public var monthTitlePattern = "LLLL y"
    /// The name of the arrow to the month after.
    public var nextMonth = "next"
    /// A range in the field that has its first day and waits for the last: `Oct 19, 2026 – …`.
    public var openDateRangePattern = "MMM d, y – …"
    /// A field with no day yet.
    public var pickDate = "Pick a date"
    /// A field for a range with no day yet.
    public var pickDates = "Pick dates"
    /// The name of the arrow to the month before.
    public var previousMonth = "previous"
    /// The short names of the twelve months, as one stands alone. They take the place of
    /// ``monthNames`` over a calendar where the whole name has no room.
    public var shortMonthNames = [
      "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
    ]
    /// The short names of the twelve months beside a day. They are ``shortMonthNames`` until
    /// set.
    public var shortMonthNamesInDate: [String] {
      get { inDateShortMonthNames.isEmpty ? shortMonthNames : inDateShortMonthNames }
      set { inDateShortMonthNames = newValue }
    }
    /// The short names of the seven weekdays. They head a calendar's columns, cut to three
    /// cells, where the ``veryShortWeekdayNames`` do not tell the days apart.
    public var shortWeekdayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    /// The names of the seven weekdays over a calendar's columns, which have three cells each.
    public var veryShortWeekdayNames = ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
    /// One day over a week of a calendar: `Oct 12`.
    public var weekTitleDayPattern = "MMM d"
    /// Two days of a month over a week of a calendar: `Oct 24 – 30`.
    public var weekTitleInMonthPattern = "MMM d – d"
    /// Two days of a year in different months over a week of a calendar: `Oct 28 – Nov 3`.
    public var weekTitlePattern = "MMM d – MMM d"
  }

  /// The words of an input, and the names of the marks at its end.
  public struct Input: Equatable, Sendable {
    /// The name of the mark that empties the input.
    public var clearMark = "clear"
    /// The name of the arrow that makes the number smaller.
    public var decreaseMark = "dec"
    /// The button that hides the characters of a secret.
    public var hide = "Hide"
    /// The name of the arrow that makes the number larger.
    public var increaseMark = "inc"
    /// The name of the button that says ``show`` or ``hide``.
    public var revealMark = "reveal"
    /// The button that shows the characters of a secret.
    public var show = "Show"
  }

  public struct OneTimeCodeField: Equatable, Sendable {
    /// The name of the cell `number`, counted from 1.
    public var cell: @Sendable (_ number: Int) -> String {
      get { cellSentence }
      set { cellSentence = newValue }
    }

    @_WordingSentence private var cellSentence: @Sendable (_ number: Int) -> String = {
      "cell \($0)"
    }
  }

  public struct Picker: Equatable, Sendable {
    /// How many options match the search among `total`.
    @_WordingSentence package var matches:
      @Sendable (_ count: Int, _ total: Int) -> String = { count, total in
        "\(count) of \(total)"
      }
    /// The menu of a picker without options.
    public var noOptions = "No options"
    /// The menu where no option matches the search.
    public var nothingFound = "Nothing found"
    /// The search with nothing typed.
    public var search = "Type to search…"
    /// The picker with no option chosen.
    public var select = "Select…"
  }

  /// The words of a search panel. A `noun` is the program's name for its rows, `nil` when it
  /// gave none.
  public struct SearchPanel: Equatable, Sendable {
    /// The mark between the thousands of a count: ``Wording/groupingSeparator``.
    package var grouping = ","

    /// The control that opens the menu of the actions where there is no room for them all,
    /// and the head over them there.
    public var actions = "Actions"
    /// The button that empties a search no row matches.
    public var clearSearch = "Clear search"
    /// How many rows there are, beside the search field.
    public var count: @Sendable (_ count: Int) -> String {
      get {
        countSentence ?? { [grouping] in
          Wording.grouped($0, by: grouping)
        }
      }
      set { countSentence = newValue }
    }
    @_WordingOverride private var countSentence: (@Sendable (_ count: Int) -> String)?
    /// The control that opens the menu of the filters.
    package var filter = "Filter"
    /// The head over the filters in a menu.
    package var filters = "Filters"
    /// A price of nothing.
    package var free = "free"
    /// The button that answers the question of an action with no.
    public var keep = "Keep"
    /// How many rows match the search among `total`.
    public var matches: @Sendable (_ count: Int, _ total: Int) -> String {
      get {
        matchesSentence ?? { [grouping] count, total in
          "\(Wording.grouped(count, by: grouping)) of \(Wording.grouped(total, by: grouping))"
        }
      }
      set { matchesSentence = newValue }
    }
    @_WordingOverride private var matchesSentence:
      (@Sendable (_ count: Int, _ total: Int) -> String)?
    /// The name of the control that opens the menu of the filters there is no room for.
    package var moreFilters = "More filters"
    /// The tab that holds those there is no room for, before their count.
    public var moreTabs = "More"
    /// The panel where no row matches `query`.
    public var noMatches: @Sendable (_ noun: String?, _ query: String) -> String {
      get { noMatchesSentence }
      set { noMatchesSentence = newValue }
    }
    @_WordingSentence private var noMatchesSentence:
      @Sendable (_ noun: String?, _ query: String) -> String = { noun, query in
        "No \(noun ?? "rows") match \(query)"
      }
    /// The panel that has no rows at all.
    public var none: @Sendable (_ noun: String?) -> String {
      get { noneSentence }
      set { noneSentence = newValue }
    }
    @_WordingSentence private var noneSentence: @Sendable (_ noun: String?) -> String = {
      "No \($0 ?? "rows") yet"
    }
    /// The button that removes a row, beside ``keep``, where the program names none.
    package var remove = "Remove"
    /// The control that opens the menu of the scopes, and the head over them in a menu.
    public var scopes = "Scopes"
    /// The head over the tabs in a menu.
    public var tabs = "Tabs"
  }

  /// The words of a toggle's state.
  public struct Toggle: Equatable, Sendable {
    /// A toggle that stands for several, some on and some off, as the value of a field.
    public var fieldMixed = "mixed"
    /// A toggle that is off, as the value of a field.
    public var fieldOff = "false"
    /// A toggle that is on, as the value of a field.
    public var fieldOn = "true"
    /// The side of a segment that turns it off.
    public var off = "Off"
    /// The side of a segment that turns it on.
    public var on = "On"
  }
}

// MARK: - Work and text

extension Wording {
  /// The words of a checklist.
  public struct Checklist: Equatable, Sendable {
    /// Where every step is finished.
    public var allDone = "All done"
    /// After a step that was cancelled.
    public var cancelled = "cancelled"
    /// The name of the step `text`, which was cancelled.
    public var cancelledStep: @Sendable (_ text: String) -> String {
      get { cancelledStepSentence }
      set { cancelledStepSentence = newValue }
    }
    @_WordingSentence private var cancelledStepSentence:
      @Sendable (_ text: String) -> String = {
        "\($0), cancelled"
      }
    /// The name of the one row that stands for the whole checklist.
    public var capsule = "capsule"
    /// After a step that failed.
    public var failed = "failed"
    /// The name of the step `text`, which failed.
    public var failedStep: @Sendable (_ text: String) -> String {
      get { failedStepSentence }
      set { failedStepSentence = newValue }
    }
    @_WordingSentence private var failedStepSentence:
      @Sendable (_ text: String) -> String = {
        "\($0), failed"
      }
    /// The name of the row that says ``stepsOpen``.
    public var reminder = "reminder"
    /// How many steps are neither done nor cancelled.
    public var stepsOpen: @Sendable (_ count: Int) -> String {
      get { stepsOpenSentence }
      set { stepsOpenSentence = newValue }
    }
    @_WordingSentence private var stepsOpenSentence: @Sendable (_ count: Int) -> String =
      {
        "\($0) \($0 == 1 ? "step" : "steps") still open"
      }
  }

  public struct Code: Equatable, Sendable {
    /// The mark between the thousands of a count: ``Wording/groupingSeparator``.
    package var grouping = ","

    /// The button that copies the code.
    public var copy = "Copy"
    /// What that button reads for a while once the code was sent to the clipboard.
    public var copyDone = "Copied"
    /// The lines a fold holds, from `first` to `last`, which are equal for one line.
    public var lines: @Sendable (_ first: Int, _ last: Int) -> String {
      get {
        linesSentence ?? { first, last in
          first == last ? "line \(first)" : "lines \(first) to \(last)"
        }
      }
      set { linesSentence = newValue }
    }
    @_WordingOverride private var linesSentence:
      (@Sendable (_ first: Int, _ last: Int) -> String)?
    /// At the end of a line that is cut, how many characters follow.
    public var moreCharacters: @Sendable (_ count: Int) -> String {
      get {
        moreCharactersSentence ?? { [grouping] in
          "… \(Wording.grouped($0, by: grouping)) more \($0 == 1 ? "character" : "characters")"
        }
      }
      set { moreCharactersSentence = newValue }
    }
    @_WordingOverride private var moreCharactersSentence:
      (@Sendable (_ count: Int) -> String)?
  }

  public struct Diff: Equatable, Sendable {
    /// The mark between the thousands of a count: ``Wording/groupingSeparator``.
    package var grouping = ","

    /// In place of the lines of a file that is no text.
    public var binaryFilesDiffer = "Binary files differ"
    /// A file made from another; `change` is the two paths with an arrow between them.
    public var copied: @Sendable (_ change: String) -> String {
      get { copiedSentence }
      set { copiedSentence = newValue }
    }
    @_WordingSentence private var copiedSentence: @Sendable (_ change: String) -> String =
      {
        "Copied \($0)"
      }
    /// The button that copies the diff.
    public var copy = "Copy"
    /// What that button reads for a while once the diff was sent to the clipboard.
    public var copyDone = "Copied"
    /// A diff with no lines.
    public var noChanges = "No changes"
    /// Under the last line of a file that does not end in a line break.
    public var noNewline = "No newline at end of file"
    /// A file with a new name; `change` is the two paths with an arrow between them.
    public var renamed: @Sendable (_ change: String) -> String {
      get { renamedSentence }
      set { renamedSentence = newValue }
    }
    @_WordingSentence private var renamedSentence:
      @Sendable (_ change: String) -> String = {
        "Renamed \($0)"
      }
    /// How many lines between two changes are left out.
    public var unchanged: @Sendable (_ lines: Int) -> String {
      get {
        unchangedSentence ?? { [grouping] in
          "\(Wording.grouped($0, by: grouping)) unchanged \($0 == 1 ? "line" : "lines")"
        }
      }
      set { unchangedSentence = newValue }
    }
    @_WordingOverride private var unchangedSentence: (@Sendable (_ lines: Int) -> String)?
  }

  public struct DocumentView: Equatable, Sendable {
    /// The button that opens a note on the selected words.
    public var comment = "Comment"
    /// The button that deletes the comment whose note is open.
    public var delete = "Delete"
    /// The button that keeps the note as it is written.
    public var save = "Save"
    /// On a comment whose words are no longer in the document.
    public var wordsGone = "Words gone"
  }

  /// What is wrong with a text that is not JSON.
  public struct JSON: Equatable, Sendable {
    /// The mark between the thousands of a count: ``Wording/groupingSeparator``.
    package var grouping = ","

    /// Where the first mistake is, and what it is.
    public var mistake: @Sendable (_ line: Int, _ column: Int, _ reason: String) -> String
    {
      get {
        mistakeSentence ?? { [grouping] in
          "Line \(Wording.grouped($0, by: grouping)), column \(Wording.grouped($1, by: grouping)): \($2)"
        }
      }
      set { mistakeSentence = newValue }
    }
    @_WordingOverride private var mistakeSentence:
      (@Sendable (_ line: Int, _ column: Int, _ reason: String) -> String)?
    /// A closing bracket that does not match what it would close: the other one, or one
    /// too many.
    public var bracketMismatch = "a bracket does not match"
    /// A key without a colon after it.
    public var colonMissing = "a colon is missing"
    /// A comma with no value after it, or two of them.
    public var commaExtra = "a comma too many"
    /// Two values with nothing between them.
    public var commaMissing = "a comma is missing"
    /// What is no string, number, `true`, `false` or `null`.
    public var notAValue = "not a value"
    /// A string or a key without one of its quotes.
    public var quoteMissing = "a quote is missing"
    /// More after the value.
    public var textAfterEnd = "text after the end"
    /// Objects and lists beyond the depth that is read.
    public var tooDeep = "nested too deeply"
    /// An object or a list without its closing bracket.
    public var unclosed = "a bracket is not closed"
    /// Anything else.
    public var unexpected = "something unexpected"
    /// A colon with no value after it.
    public var valueMissing = "a value is missing"
  }

  /// The words Markdown is drawn with, in a `MarkdownView` and in a `DocumentView`.
  public struct Markdown: Equatable, Sendable {
    /// The title of a `[!CAUTION]` callout.
    public var caution = "Caution"
    /// What stands before the description of an image; nothing stands there when empty.
    public var image = "[img]"
    /// The title of an `[!IMPORTANT]` callout.
    public var important = "Important"
    /// The title of a `[!NOTE]` callout.
    public var note = "Note"
    /// The title of a `[!TIP]` callout.
    public var tip = "Tip"
    /// The title of a `[!WARNING]` callout.
    public var warning = "Warning"

    package init() {}
  }

  /// The words of a message.
  public struct Message: Equatable, Sendable {
    /// The button that copies the words of the body.
    public var copy = "Copy"
    /// What the `copy` action reads for a while once the body was sent to the clipboard.
    public var copyDone = "Copied"
    /// What Enter does on a reaction that is not yours.
    public var react = "react"
    /// A message that is on its way.
    public var sending = "Sending"
    /// What Enter does on your own reaction.
    public var takeBack = "take back"
  }

  /// The words of a questionnaire.
  public struct Questions: Equatable, Sendable {
    private typealias HintSentence = @Sendable (_ keys: Hint) -> String

    /// What ``hint`` says the keys of a question do.
    public struct Hint: Equatable, Sendable {
      /// How many of the choices a digit chooses, from 1; `0` when none has one.
      public var choices: Int
      /// Whether a digit ticks its choice, one of several, rather than picking the only one.
      public var ticks: Bool
      /// The digit that goes to the line for an answer of one's own, or past nine choices the
      /// arrow or the name of the key; `nil` when the question has none.
      public var ownAnswerKey: String?
      /// The key that goes on without an answer: `]` on a choice, Page Down in the written
      /// answer; `nil` when the question cannot be left out or has an answer.
      public var skipKey: String?
      /// The same key where an optional question has an answer, which going on keeps;
      /// `nil` otherwise, and on the last question.
      public var nextKey: String?

      package init(
        choices: Int, ticks: Bool, ownAnswerKey: String?, skipKey: String?,
        nextKey: String?
      ) {
        self.choices = choices
        self.ticks = ticks
        self.ownAnswerKey = ownAnswerKey
        self.skipKey = skipKey
        self.nextKey = nextKey
      }
    }

    /// How many of the `total` questions have an answer.
    public var answered: @Sendable (_ count: Int, _ total: Int) -> String {
      get { answeredSentence }
      set { answeredSentence = newValue }
    }
    @_WordingSentence private var answeredSentence:
      @Sendable (_ count: Int, _ total: Int) -> String = { count, total in
        "\(count) of \(total) answered"
      }
    /// The button to the question before.
    public var back = "Back"
    /// The line that says what the keys of a question do; empty for none.
    public var hint: @Sendable (_ keys: Hint) -> String {
      get { hintSentence }
      set { hintSentence = newValue }
    }
    @_WordingSentence private var hintSentence: HintSentence = { keys in
      var parts: [String] = []
      if keys.choices > 0 {
        parts.append(
          (keys.choices == 1 ? "1 " : "1 to \(keys.choices) ")
            + (keys.ticks ? "ticks" : "picks one"))
      }
      if let key = keys.ownAnswerKey {
        parts.append("\(key) to write your own")
      }
      if let key = keys.skipKey {
        parts.append("\(key) skips")
      }
      if let key = keys.nextKey {
        parts.append("\(key) next")
      }
      return parts.joined(separator: ", ")
    }
    /// The key ``Hint/ownAnswerKey`` names where the charset has no arrow.
    public var downKey = "Down"
    /// The button to the question after.
    public var next = "Next"
    /// The key ``Hint/skipKey`` names in the written answer.
    public var pageDownKey = "PgDn"
    /// The question `number`, counted from 1, among `total`.
    public var position: @Sendable (_ number: Int, _ total: Int) -> String {
      get { positionSentence }
      set { positionSentence = newValue }
    }
    @_WordingSentence private var positionSentence:
      @Sendable (_ number: Int, _ total: Int) -> String = { number, total in
        "\(number) of \(total)"
      }
    /// The button that goes on without an answer.
    public var skip = "Skip"
    /// The button that sends the answers.
    public var submit = "Submit"
  }

  /// The words of a stack trace. The text it copies stays as engines write one, in English.
  public struct Stacktrace: Equatable, Sendable {
    /// The function of a call that has no name.
    public var anonymous = "<anonymous>"
    /// A call where a trace is plain lines, by the name of its function.
    public var call: @Sendable (_ function: String) -> String {
      get { callSentence }
      set { callSentence = newValue }
    }
    @_WordingSentence private var callSentence: @Sendable (_ function: String) -> String =
      {
        "at \($0)"
      }
    /// The button that copies the trace.
    public var copy = "Copy"
    /// What that button reads for a while once the trace was sent to the clipboard.
    public var copyDone = "Copied"
    /// The heading of an error with no type.
    public var error = "Error"
    /// How many calls inside libraries are folded into this row.
    public var libraryFrames: @Sendable (_ count: Int) -> String {
      get { libraryFramesSentence }
      set { libraryFramesSentence = newValue }
    }
    @_WordingSentence private var libraryFramesSentence:
      @Sendable (_ count: Int) -> String = {
        "\($0) library \($0 == 1 ? "frame" : "frames")"
      }
    /// In place of the source of a call that has none.
    public var noSource = "There is no source to show here"
  }
}

// MARK: - Comparison

// A state that lays out its lines again for a new word compares the one it lays out with. A
// whole group differs whenever a program writes any sentence of it in a `body`.

extension Wording.Code {
  /// Whether `other` has the same ``moreCharacters``.
  package func countsCharacters(as other: Self) -> Bool {
    _moreCharactersSentence == other._moreCharactersSentence && grouping == other.grouping
  }
}

extension Wording.Lines {
  /// Whether `other` has the same ``inText``.
  package func countsTextLines(as other: Self) -> Bool {
    _inTextSentence == other._inTextSentence && grouping == other.grouping
  }
}

extension Wording.SearchPanel {
  /// Whether `other` has the same ``count``.
  package func countsRows(as other: Self) -> Bool {
    _countSentence == other._countSentence
  }
}

extension Wording.Stacktrace {
  /// Whether `other` writes a call and an error with no type the same way.
  package func writesCalls(as other: Self) -> Bool {
    anonymous == other.anonymous && error == other.error
      && _callSentence == other._callSentence
  }
}
