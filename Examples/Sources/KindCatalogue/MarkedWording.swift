import Tessera

extension Wording {
  /// Every word of the library in letters that are not English: `Running` is `Сдююъюф`.
  ///
  /// Each letter stands for one of the same width and case, so a screen is laid out as it is
  /// in English and an English letter left on it was not taken from the wording.
  static let marked: Self = {
    var words = Self()
    mark(
      &words.attachment, \.failed, \.file, \.processing, \.remove, \.retry, \.uploading)
    mark(&words.attachment.size)
    mark(&words.avatars.more)
    mark(&words.breadcrumb.folded)
    mark(&words.card, \.ask, \.cancelled, \.done, \.failed, \.pending, \.running)
    mark(&words.carousel, \.next, \.previous)
    mark(&words.carousel.slide)
    mark(&words.chart, \.billion, \.million, \.thousand)
    mark(
      &words.checklist, \.allDone, \.cancelled, \.capsule, \.failed, \.reminder
    )
    mark(&words.checklist.cancelledStep)
    mark(&words.checklist.failedStep)
    mark(&words.checklist.stepsOpen)
    mark(&words.code, \.copy, \.copyDone)
    mark(&words.code.lines)
    mark(&words.code.moreCharacters)
    mark(&words.confirm, \.cancel)
    mark(&words.dates, \.nextMonth, \.pickDate, \.pickDates, \.previousMonth)
    mark(
      &words.dates, \.monthNames, \.monthNamesInDate, \.shortMonthNames,
      \.shortMonthNamesInDate, \.shortWeekdayNames, \.veryShortWeekdayNames)
    words.dates.firstWeekday = .sunday
    repunctuate(
      &words.dates, \.datePattern, \.dateRangeInMonthPattern, \.dateRangeInYearPattern,
      \.dateRangePattern, \.monthTitlePattern, \.openDateRangePattern,
      \.weekTitleDayPattern, \.weekTitleInMonthPattern, \.weekTitlePattern)
    mark(&words.diff, \.binaryFilesDiffer, \.copy, \.copyDone, \.noChanges, \.noNewline)
    mark(&words.diff.copied)
    mark(&words.diff.renamed)
    mark(&words.diff.unchanged)
    mark(&words.documentView, \.comment, \.delete, \.save, \.wordsGone)
    mark(&words.empty, \.noResultsAdvice)
    mark(&words.empty.noResults)
    mark(&words.image, \.unnamed)
    mark(&words.json.mistake)
    mark(
      &words.json, \.bracketMismatch, \.colonMissing,
      \.commaExtra, \.commaMissing, \.notAValue,
      \.quoteMissing,
      \.textAfterEnd, \.tooDeep, \.unclosed, \.unexpected, \.valueMissing)
    mark(
      &words.input, \.clearMark, \.decreaseMark, \.hide, \.increaseMark, \.revealMark,
      \.show)
    mark(
      &words.keys, \.alt, \.backspace, \.command, \.control, \.delete, \.down, \.end,
      \.enter, \.escape, \.home, \.left, \.pageDown, \.pageUp, \.right, \.shift,
      \.space, \.tab, \.up)
    mark(
      &words.legend, \.action, \.back, \.cancel, \.choices, \.choose, \.clear, \.close,
      \.closeBranch,
      \.comment, \.day, \.decrease, \.done, \.edit, \.fold, \.hide, \.higher,
      \.increase,
      \.keep, \.leave, \.lower, \.menu, \.menus, \.month, \.moreFilters, \.moreItems,
      \.moreTabs,
      \.move,
      \.moveDivider, \.newest, \.newLine, \.next, \.nextPart, \.nextQuestion, \.open,
      \.openBranch,
      \.otherThumb, \.out, \.page, \.pickDay, \.pickRow, \.preset, \.press, \.previous,
      \.remove, \.resetDivider, \.scopes, \.scroll, \.select, \.show, \.showOrHide,
      \.skip, \.sort, \.submit, \.switchScope, \.switchSection, \.switchTab, \.switchView,
      \.takeBack,
      \.tick,
      \.today, \.toggle, \.turnOnOrOff, \.unfold, \.week)
    mark(&words.legend.buttonTitle)
    mark(&words.lines, \.showLess)
    mark(&words.lines.earlier)
    mark(&words.lines.inText)
    mark(&words.lines.more)
    mark(&words.lines.noun)
    mark(&words.markdown, \.caution, \.image, \.important, \.note, \.tip, \.warning)
    mark(&words.message, \.copy, \.copyDone, \.react, \.sending, \.takeBack)
    mark(&words.oneTimeCodeField.cell)
    mark(&words.overlay, \.close)
    mark(&words.pagination, \.loading, \.next, \.previous)
    mark(&words.pagination.allPagesShown)
    mark(&words.pagination.allShown)
    mark(&words.pagination.itemsLeft)
    mark(&words.pagination.page)
    mark(&words.pagination.pageOf)
    mark(&words.pagination.pagesLeft)
    mark(&words.pagination.range)
    mark(&words.pagination.showMore)
    mark(&words.picker, \.noOptions, \.nothingFound, \.search, \.select)
    mark(&words.picker.matches)
    mark(
      &words.searchPanel, \.actions, \.clearSearch, \.filter, \.filters, \.free, \.keep,
      \.moreFilters, \.moreTabs, \.remove, \.scopes, \.tabs)
    mark(&words.searchPanel.count)
    mark(&words.searchPanel.matches)
    mark(&words.searchPanel.noMatches)
    mark(&words.searchPanel.none)
    mark(&words.questions, \.back, \.downKey, \.next, \.pageDownKey, \.skip, \.submit)
    mark(&words.questions.answered)
    mark(&words.questions.hint)
    mark(&words.questions.position)
    mark(&words.scroll, \.more)
    mark(&words.scroll.goToNewest)
    mark(&words.scroll.moreBelow)
    mark(&words.scroll.newBelow)
    mark(&words.scroll.pageDown)
    mark(&words.splitView, \.divider, \.resizePanes)
    mark(&words.stacktrace, \.anonymous, \.copy, \.copyDone, \.error, \.noSource)
    mark(&words.stacktrace.call)
    mark(&words.stacktrace.libraryFrames)
    mark(&words.tabBar, \.more)
    mark(&words.table, \.clear)
    mark(&words.table.selected)
    mark(&words.toggle, \.fieldMixed, \.fieldOff, \.fieldOn, \.off, \.on)
    mark(&words.units, \.day, \.hour, \.longMinute, \.millisecond, \.minute, \.second)
    words.decimalSeparator = ","
    words.groupingSeparator = "."
    return words
  }()

  private static func mark<Group>(
    _ group: inout Group, _ words: WritableKeyPath<Group, String>...
  ) {
    for word in words {
      group[keyPath: word] = marked(group[keyPath: word])
    }
  }

  private static func mark<Group>(
    _ group: inout Group, _ lists: WritableKeyPath<Group, [String]>...
  ) {
    for list in lists {
      group[keyPath: list] = group[keyPath: list].map(marked)
    }
  }

  /// Puts a dot for each blank after a month or a day: a pattern's letters are no word of
  /// English, and its marks are as wide as before.
  private static func repunctuate<Group>(
    _ group: inout Group, _ patterns: WritableKeyPath<Group, String>...
  ) {
    for pattern in patterns {
      group[keyPath: pattern].replace(" ", with: ".")
    }
  }

  private static func mark<each Value>(
    _ sentence: inout @Sendable (repeat each Value) -> String
  ) {
    let english = sentence
    sentence = { (value: repeat each Value) in marked(english(repeat each value)) }
  }

  /// `english` with each letter of A to Z as the Cyrillic one at its place from А.
  private static func marked(_ english: String) -> String {
    var marked = String.UnicodeScalarView()
    for scalar in english.unicodeScalars {
      let isLetter = scalar.isASCII && scalar.properties.isAlphabetic
      marked.append(isLetter ? Unicode.Scalar(scalar.value + 0x3CF) ?? scalar : scalar)
    }
    return String(marked)
  }
}
