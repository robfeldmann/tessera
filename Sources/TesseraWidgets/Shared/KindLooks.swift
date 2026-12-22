import TesseraCore
import TesseraTerminalANSI

// swiftlint:disable sorted_enum_cases
// The first case of each question is the look the page draws, so the order is the meaning.

/// An open look: a question with two answers, where the first case is the look the kind's
/// design page draws and the second is its alternative. A settled question has no type:
/// the look that was picked is the kind's only drawing.
@_spi(Looks) public protocol KindLook: CaseIterable, Equatable, Sendable {}

extension KindLook {
  /// The look the design page draws.
  @_spi(Looks) public static var drawn: Self { allCases[allCases.startIndex] }

  /// The alternative to the drawn look.
  @_spi(Looks) public static var alternative: Self {
    allCases[allCases.index(after: allCases.startIndex)]
  }
}

/// How a calendar marks what is chosen and what is today.
@_spi(Looks) public enum CalendarEndsLook: KindLook {
  /// Caps outside a chosen day or a range, and today in parens, as the design page draws.
  case caps
  /// Brackets around each chosen day, and today underlined only.
  case brackets
}

/// How tall a week of a calendar's month is.
@_spi(Looks) public enum CalendarWeekLook: KindLook {
  /// One row, as the design page draws.
  case oneRow
  /// Its row and a blank one under it that takes a press for it.
  case twoRows
}

/// Whether a floating overlay casts a shadow.
@_spi(Looks) public enum OverlayShadowLook: KindLook {
  /// None, as the design page draws.
  case flat
  /// A `surface` shadow one cell right of the card and below it.
  case cast
}

/// The kinds' open looks, one property for each: every kind with an open look reads its
/// property and draws the one look or the other, so the `looks` program can draw both side
/// by side on the same data. A look is added here when a design page leaves it undecided
/// and removed when it is settled; with none open the struct has no properties.
///
/// The default draws every question's first look, the one the design page draws. A subtree
/// takes other looks through the `\.kindLooks` environment value.
@_spi(Looks) public struct KindLooks: Equatable, Sendable {
  /// Whether a field's hint stays under its error or warning.
  public var fieldHint = FieldHintLook.drawn
  /// Which side of its column a `grid` field's label stands on.
  public var fieldLabelSide = FieldLabelSideLook.drawn
  /// Where a field's error or warning draws.
  public var fieldMessage = FieldMessageLook.drawn
  /// How wide the control of a `grid` field is offered.
  public var fieldWell = FieldWellLook.drawn

  /// The line a list shows while it has no rows.
  public var listEmpty = ListEmptyLook.drawn

  /// The mark of a page strip's current page.
  public var pagerCurrent = PagerCurrentLook.drawn

  /// Whether a switch's mark is a box or a track.
  public var switchMark = SwitchMarkLook.drawn
  /// Whether a disabled switch draws its reason.
  public var switchReason = SwitchReasonLook.drawn
  /// Which side of its label a switch's mark stands on.
  public var switchSide = SwitchSideLook.drawn

  /// The mark of a row of tabs' active tab.
  public var tabsMark = TabsMarkLook.drawn

  /// How a `danger` button reads without colour.
  @_spi(Looks) public var buttonDanger = ButtonDanger.drawn
  /// Whether an `md` button pads its label inside its caps.
  @_spi(Looks) public var buttonSize = ButtonSize.drawn
  /// The divider between the buttons of a `buttons` group.
  @_spi(Looks) public var buttonsDivider = ButtonsDivider.drawn

  /// Where an editor's buttons stand.
  @_spi(Looks) public var editorButtonPlace = EditorButtonPlaceLook.drawn
  /// Where an editor's mode chip stands.
  @_spi(Looks) public var editorMode = EditorModeLook.drawn

  /// Whether an input or an editor is a well or a ring when it does not say.
  @_spi(Looks) public var inputFrame = InputFrameLook.drawn
  /// The mark of a focused input.
  @_spi(Looks) public var inputFocus = InputFocusLook.drawn
  /// How a disabled input reads.
  @_spi(Looks) public var inputDisabled = InputDisabledLook.drawn
  /// What shows and hides a secret.
  @_spi(Looks) public var inputReveal = InputRevealLook.drawn
  /// The end of a value too long for an input at rest.
  @_spi(Looks) public var inputLongValue = InputLongValueLook.drawn

  /// Whether a code's cell is a ring or a well.
  @_spi(Looks) public var otpCell = OtpCellLook.drawn

  /// How many columns a menu gives its icons and checks.
  public var menuMarks = MenuMarksLook.drawn
  /// Where a dense menu draws a row's detail.
  public var menuDenseDetail = MenuDenseDetailLook.drawn

  /// How a strip menubar draws its open title.
  public var menubarOpenTitle = MenubarOpenTitle.drawn

  /// How a nav draws its active pill.
  public var navActivePill = NavActivePill.drawn

  /// Whether an overlay's card casts a shadow.
  public var overlayShadow = OverlayShadowLook.drawn

  /// How a tree tells a folder from a file where the icon has no glyph.
  public var treeFolders = TreeFoldersLook.drawn

  /// How a table draws a button in a cell.
  public var tableButton = TableButtonLook.drawn

  /// How a calendar marks its chosen days and today.
  public var calendarEnds = CalendarEndsLook.drawn
  /// How tall a week of a calendar's month is.
  public var calendarWeek = CalendarWeekLook.drawn
  /// The track of a slider.
  public var sliderTrack = SliderTrackLook.drawn
  /// Whether a slider draws step buttons.
  public var sliderArrows = SliderArrowsLook.drawn
  /// Where a slider draws its ticks.
  public var sliderTicks = SliderTicksLook.drawn
  /// Looks that draw the first look of every question.
  public init() {}
}

// MARK: - The environment

private enum KindLooksKey: EnvironmentKey {
  static let defaultValue = KindLooks()
}

private enum DrawsAsFocusedKey: EnvironmentKey {
  static let defaultValue = false
}

private enum RowsDrawAsFocusedKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  /// Whether an input draws its focused form without having focus.
  var drawsAsFocused: Bool {
    get { self[DrawsAsFocusedKey.self] }
    set { self[DrawsAsFocusedKey.self] = newValue }
  }

  /// Whether a list draws its focused form without having focus, as the one in a card at
  /// a caret does, which takes the keys while the field keeps focus.
  var rowsDrawAsFocused: Bool {
    get { self[RowsDrawAsFocusedKey.self] }
    set { self[RowsDrawAsFocusedKey.self] = newValue }
  }

  /// The looks the kinds in this subtree draw.
  @_spi(Looks) public var kindLooks: KindLooks {
    get { self[KindLooksKey.self] }
    set { self[KindLooksKey.self] = newValue }
  }
}

// MARK: - Drawing modes

/// How a subtree is drawn: with the terminal's own colours and glyphs, with no colour, or in
/// ASCII glyphs.
@_spi(Looks) public enum KindLooksDrawing: CaseIterable, Equatable, Sendable {
  /// The colours and glyphs the terminal gives the whole tree.
  case terminal
  /// No colour: the roles resolve to attributes alone, as under `NO_COLOR`.
  case noColor
  /// The ASCII glyph family in place of the Unicode one.
  case ascii
}

extension View {
  /// Draws this view's subtree in `drawing`, whatever the terminal gives the rest of the tree.
  @_spi(Looks) @ViewBuilder
  public func kindLooksDrawing(_ drawing: KindLooksDrawing) -> some View {
    switch drawing {
    case .terminal:
      self
    case .noColor:
      environment(\.styleRoles, StyleRoles(TerminalColorInputs(depth: .noColor)))
    case .ascii:
      environment(\.charset, .ascii)
    }
  }

  /// Draws the inputs of this subtree as if each had focus, which a sample that takes none
  /// needs to show a look of the focused form.
  @_spi(Looks) public func kindLooksFocused() -> some View {
    environment(\.drawsAsFocused, true)
  }
}

// swiftlint:enable sorted_enum_cases
