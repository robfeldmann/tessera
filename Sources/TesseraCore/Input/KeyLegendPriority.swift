/// How long the key legend keeps a key as its row narrows.
///
/// A legend too narrow for every key drops whole entries, those of the lowest priority
/// first, and entries of equal priority together. The scale runs from 0 to 1000, with four
/// named levels:
///
/// | Level | Value |
/// | ----- | ----- |
/// | ``required`` | 1000 |
/// | ``high`` | 750 |
/// | ``standard``, the default | 500 |
/// | ``low`` | 250 |
///
/// A key of priority ``required`` is dropped last, but that cannot promise it a place: on
/// a screen too narrow for the entries of that priority, they are dropped too.
///
/// Any number works as well as a level. Tessera's own views rank their keys close around
/// ``standard``:
///
/// | Value    | Keys of Tessera's views                                                                                                                                                                                                                                                       |
/// | -------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
/// | 550      | Move in a list, table, tree, or breadcrumb; flip a toggle; open a date or a picker; pick a day; answer a question; press Enter on a checklist or a message; fold a stack trace; comment on or edit a document; submit a field; cancel an edit or a drag                       |
/// | 546, 544 | Space on a question: 546 where it alone ticks an answer, and 544 elsewhere                                                                                                                                                                                                    |
/// | 545      | Turn a page; go back in a navigation stack; move in a stack trace, or among the actions of a message or the answers to a question                                                                                                                                             |
/// | 540      | Choose in a menu or a search panel; move in a calendar by day, week, or preset; move a slider, a split divider, or a carousel; switch views; press Space on a checklist                                                                                                       |
/// | 535      | Press Enter on a row of a list, table, or tree; show more tabs                                                                                                                                                                                                                |
/// | 530      | Page through a list, table, or tree; move in a document or a checklist; close a menu, a picker, a calendar, or a popover; answer a confirmation; run an action of an attachment; open a menu bar; copy a message                                                              |
/// | 520      | Open or close a branch of a tree; move in a menu; switch the scope or tab of a search panel; pick a table row; open a breadcrumb; show or hide a preview of terminal output; press the highlighted button of a confirmation; remove an attachment; turn a calendar by a month |
/// | 510      | Tab to a named stop; go to today in a calendar; open or leave a submenu; step along a menu bar; move in a confirmation or an attachment; fold code; select in a document; scroll a diff sideways                                                                              |
/// | 500      | Scroll a scroll view; switch a section; edit text; choose a side of a segmented toggle; press a button; every key given no priority                                                                                                                                           |
/// | 490      | The arrows that move focus in a `focusGroup()`; go back in a question while writing an answer                                                                                                                                                                                 |
///
/// The table gives the usual value of each kind of key; a view can rank a key otherwise where its
/// state calls for it. A scroll hint that takes only the room the other keys leave, such as that of
/// a scroll view without the focus, ranks below every value here and below ``low``.
///
/// The values of Tessera's views may change between versions. Their order against the named levels
/// does not: ``high`` stays above them and ``low`` below them, but for that scroll hint.
///
/// Name a level to rank a key of your own against all of those, or give a number to place
/// it between two of them:
///
/// ```swift
/// ReadingList()
///   .keyBinding("q", label: "quit", priority: .high) { running = false }
///   .keyBinding("r", label: "refresh", priority: 540) { reload() }
/// ```
///
/// A narrow legend gives up the list's `page`, at 530, before `refresh`, and `refresh`
/// before the list's `move`, at 550. `quit` outlasts them all.
public struct KeyLegendPriority: Comparable, ExpressibleByFloatLiteral,
  ExpressibleByIntegerLiteral, Hashable, RawRepresentable, Sendable
{
  /// Dropped after the keys of every lower priority.
  public static let required: Self = 1_000

  /// Kept longer than the keys of Tessera's views.
  public static let high: Self = 750

  /// The priority of a key given none.
  public static let standard: Self = 500

  /// Dropped before the keys of Tessera's views, except a scroll hint that takes only the room the
  /// other keys leave, such as that of a scroll view without the focus.
  public static let low: Self = 250

  /// Below every priority a program can give: listed only in the room the others leave.
  package static let spare = Self(unchecked: -.infinity)

  /// The priority as a number: the larger is kept longer.
  public let rawValue: Double

  /// The priority `rawValue`, which must be finite.
  public init(rawValue: Double) {
    precondition(rawValue.isFinite, "A key legend priority must be finite.")
    self.rawValue = rawValue
  }

  /// The priority a float literal writes.
  public init(floatLiteral value: Double) {
    self.init(rawValue: value)
  }

  /// The priority an integer literal writes.
  public init(integerLiteral value: Int) {
    self.init(rawValue: Double(value))
  }

  private init(unchecked rawValue: Double) {
    self.rawValue = rawValue
  }

  public static func < (lhs: Self, rhs: Self) -> Bool {
    lhs.rawValue < rhs.rawValue
  }
}
