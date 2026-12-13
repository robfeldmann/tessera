import TesseraCore
import TesseraTerminalANSI

// swiftlint:disable sorted_enum_cases
// The first case of each question is the look the page draws, so the order is the meaning.

/// A question with two looks: the first case is the look the kind's design page draws, the
/// second is its alternative.
@_spi(Looks) public protocol KindLook: CaseIterable, Equatable, Sendable {}

extension KindLook {
  /// The look the design page draws.
  @_spi(Looks) public static var drawn: Self { allCases[allCases.startIndex] }

  /// The alternative to the drawn look.
  @_spi(Looks) public static var alternative: Self {
    allCases[allCases.index(after: allCases.startIndex)]
  }
}

/// The looks of the kinds' open questions, one property for each: every kind that has a
/// question reads its property and draws the one look or the other, so both can be tried
/// side by side on the same data.
///
/// The default draws every question's first look, the one the design page draws. A subtree
/// takes other looks through the `\.kindLooks` environment value.
@_spi(Looks) public struct KindLooks: Equatable, Sendable {
  /// Whether the status cell of an avatar tone with no mark of its own stays blank.
  public var avatarToneMarks: AvatarToneMarks
  /// Whether the tiles of an avatar group touch or have a blank cell between them.
  public var avatarsGap: AvatarsGap
  /// Whether every tone of a badge is tinted or only three of them.
  public var badgeFill: BadgeFill
  /// The role a neutral badge fills in.
  public var badgeNeutral: BadgeNeutral
  /// What a selected card is drawn with.
  public var cardSelected: CardSelected
  /// How many rows the `xs` size of a column gap takes.
  public var colXs: ColXs
  /// Whether a key's ASCII word is short or spelled out.
  public var kbdAsciiWords: KbdAsciiWords
  /// Whether the values of a key and value list share one column or follow their keys.
  public var kvColumn: KVColumn
  /// Whether the sizes of a meter's bar differ in glyph and height or share one row.
  public var meterBarSizes: MeterBarSizes
  /// Whether a meter's level is marked before its label or told by colour alone.
  public var meterLevelMark: MeterLevelMark
  /// What a progress bar with no known fraction shows.
  public var progressIndeterminate: ProgressIndeterminate
  /// The role a neutral progress bar fills in.
  public var progressNeutral: ProgressNeutral
  /// The order of a progress bar's label, bar and percent.
  public var progressOrder: ProgressOrder
  /// Whether a clipped column of a row is marked.
  public var rowCutMark: RowCutMark
  /// The role a neutral segment takes.
  public var segNeutral: SegNeutral
  /// How a segment's tone shows when the segment has no icon.
  public var segToneNoIcon: SegToneNoIcon
  /// How many rows each size of a spacer takes.
  public var spacerSizes: SpacerSizes
  /// Whether a toned value of a stats tile has a mark before it.
  public var statsTonedValue: StatsTonedValue
  /// How the status strip is set off from the content above it.
  public var statusRule: StatusRule

  /// Looks that draw the first look of every question, with any listed look replaced.
  public init(
    avatarToneMarks: AvatarToneMarks = .drawn,
    avatarsGap: AvatarsGap = .drawn,
    badgeFill: BadgeFill = .drawn,
    badgeNeutral: BadgeNeutral = .drawn,
    cardSelected: CardSelected = .drawn,
    colXs: ColXs = .drawn,
    kbdAsciiWords: KbdAsciiWords = .drawn,
    kvColumn: KVColumn = .drawn,
    meterBarSizes: MeterBarSizes = .drawn,
    meterLevelMark: MeterLevelMark = .drawn,
    progressIndeterminate: ProgressIndeterminate = .drawn,
    progressNeutral: ProgressNeutral = .drawn,
    progressOrder: ProgressOrder = .drawn,
    rowCutMark: RowCutMark = .drawn,
    segNeutral: SegNeutral = .drawn,
    segToneNoIcon: SegToneNoIcon = .drawn,
    spacerSizes: SpacerSizes = .drawn,
    statsTonedValue: StatsTonedValue = .drawn,
    statusRule: StatusRule = .drawn
  ) {
    self.avatarToneMarks = avatarToneMarks
    self.avatarsGap = avatarsGap
    self.badgeFill = badgeFill
    self.badgeNeutral = badgeNeutral
    self.cardSelected = cardSelected
    self.colXs = colXs
    self.kbdAsciiWords = kbdAsciiWords
    self.kvColumn = kvColumn
    self.meterBarSizes = meterBarSizes
    self.meterLevelMark = meterLevelMark
    self.progressIndeterminate = progressIndeterminate
    self.progressNeutral = progressNeutral
    self.progressOrder = progressOrder
    self.rowCutMark = rowCutMark
    self.segNeutral = segNeutral
    self.segToneNoIcon = segToneNoIcon
    self.spacerSizes = spacerSizes
    self.statsTonedValue = statsTonedValue
    self.statusRule = statusRule
  }
}

// MARK: - The questions

/// The status cell of an avatar whose tone is `neutral`, `accent`, `muted` or `user`: blank,
/// or a dot (`●` for `accent` and `user`, `○` for `neutral` and `muted`).
@_spi(Looks) public enum AvatarToneMarks: KindLook {
  case blank
  case dots
}

/// The tiles of an avatar group: touching, or one blank cell between them.
@_spi(Looks) public enum AvatarsGap: KindLook {
  case touching
  case spaced
}

/// The fill of a badge: five tones solid and three tinted, or every tone tinted.
@_spi(Looks) public enum BadgeFill: KindLook {
  case mixed
  case tinted
}

/// The fill of a neutral badge: `primary`, or `secondary`.
@_spi(Looks) public enum BadgeNeutral: KindLook {
  case primary
  case secondary
}

/// A selected card: a heavy ring in `accent`, or no ring of its own, so that only a focused
/// card takes the heavy ring, in `focus`.
@_spi(Looks) public enum CardSelected: KindLook {
  case accentRing
  case focusRingOnly
}

/// The `xs` size of a column gap: no rows, or one row.
@_spi(Looks) public enum ColXs: KindLook {
  case zeroRows
  case oneRow
}

/// The ASCII spelling of a key: short words (`bksp`, `pgup`), or spelled out (`backspace`,
/// `pageup`).
@_spi(Looks) public enum KbdAsciiWords: KindLook {
  case short
  case spelledOut
}

/// The values of a key and value list: in one column after the widest key, or each one cell
/// after its own key.
@_spi(Looks) public enum KVColumn: KindLook {
  case shared
  case own
}

/// The sizes of a meter's bar: different in glyph and height, or one row for every size.
@_spi(Looks) public enum MeterBarSizes: KindLook {
  case byGlyphAndHeight
  case oneRow
}

/// A meter's level: a `⚠` or `✘` before the label, or told by colour alone.
@_spi(Looks) public enum MeterLevelMark: KindLook {
  case marked
  case colourOnly
}

/// A progress bar with no known fraction: a sliding bar, or a spinner glyph before the label.
@_spi(Looks) public enum ProgressIndeterminate: KindLook {
  case slidingBar
  case spinner
}

/// The fill of a neutral progress bar: `accent`, or `primary`.
@_spi(Looks) public enum ProgressNeutral: KindLook {
  case accent
  case primary
}

/// The order of a progress bar's parts: bar then label, or label, bar and then the percent.
@_spi(Looks) public enum ProgressOrder: KindLook {
  case barFirst
  case labelFirst
}

/// A clipped column of a row: marking nothing, or an ellipsis on the last row.
@_spi(Looks) public enum RowCutMark: KindLook {
  case unmarked
  case ellipsis
}

/// A neutral segment: lifted to `primary`, or left in `secondary`.
@_spi(Looks) public enum SegNeutral: KindLook {
  case lifted
  case secondary
}

/// A segment's tone with no icon: it colours the text, or only the lift shows it.
@_spi(Looks) public enum SegToneNoIcon: KindLook {
  case tintedText
  case liftOnly
}

/// The sizes of a spacer: `sm` and `md` both one row, or `sm` one row, `md` two and `lg`
/// three.
@_spi(Looks) public enum SpacerSizes: KindLook {
  case smAndMdAlike
  case stepped
}

/// A toned value of a stats tile: only bold when the colour is off, or a tone mark before
/// the value.
@_spi(Looks) public enum StatsTonedValue: KindLook {
  case boldOnly
  case toneMark
}

/// The status strip: a rule above it, two rows, or one row on a `surface` fill.
@_spi(Looks) public enum StatusRule: KindLook {
  case ruleAbove
  case surfaceFill
}

// MARK: - The environment

private enum KindLooksKey: EnvironmentKey {
  static let defaultValue = KindLooks()
}

extension EnvironmentValues {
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
}

// swiftlint:enable sorted_enum_cases
