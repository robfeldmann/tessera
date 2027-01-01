import TesseraCore

/// A row of a ``SearchPanel``: a value of the program's, and what the panel shows for it.
///
/// ```swift
/// SearchPanelItem(recipe.name, value: recipe.id)
///   .detail(recipe.course)
///   .icon(.file)
/// ```
///
/// The label is what a search looks through. ``SearchPanelLayout/cards`` puts the detail on
/// a line of its own.
///
/// Rows may show the same label: their values tell them apart, so no two rows should have
/// the same one. A terminal that draws its own controls is sent a text for each row and
/// answers with it: a value that is a `String`, else a `String` raw value, else the label. A
/// row whose text an earlier one has is sent with a number after it.
public struct SearchPanelItem<Value: Hashable>: Equatable {
  let value: Value
  /// The row as it is drawn. Its id is given when all the rows are known.
  private(set) var row: SearchPanelRow
  private(set) var section: String?
  /// Whether it is a branch, which holds ``children`` or none yet.
  private(set) var isBranch = false
  private(set) var children: [Self] = []

  /// The text the value itself is sent as; `nil` when that is the label.
  var ownText: String? {
    value as? String ?? (value as? any RawRepresentable)?.rawValue as? String
  }

  /// A row that shows `label` for `value`.
  public init(_ label: some SpansConvertible, value: Value) {
    self.value = value
    row = SearchPanelRow(label, id: "")
  }

  /// This row with `detail` after its label, or on a line under it in
  /// ``SearchPanelLayout/cards``. A search does not look through it.
  public func detail(_ detail: some SpansConvertible) -> Self {
    setting(\.detail, detail.spans)
  }

  /// This row with `facts` after its label, each in the column of ``SearchPanel/columns(_:)``
  /// at its place. A search does not look through them.
  ///
  /// A row with fewer facts than there are columns leaves the last of them empty, and an empty
  /// string leaves one empty in between. Facts past the last column are not drawn.
  public func facts(_ facts: any SpansConvertible...) -> Self {
    var named: [String: SearchPanelFact] = [:]
    for (place, fact) in facts.enumerated() {
      named[SearchPanelColumn.id(at: place)] = .text(fact.spans)
    }
    return setting(\.facts, named)
  }

  /// This row under the header `title`, which it shares with the rows next to it that name the
  /// same one. The header counts them.
  ///
  /// The rows of a section have to stand together in `items`: where another section comes in
  /// between, the header is shown a second time. A row that names no section belongs to that of
  /// the row before it. A search that leaves a section no rows leaves out its header.
  public func section(_ title: String) -> Self {
    var copy = self
    copy.section = title
    return copy
  }

  /// This row as a branch that holds `children`, each of which may be a branch too.
  ///
  /// A branch is closed until a person opens it, or the program does in
  /// ``SearchPanel/expanded(_:)``. One without children yet is a branch too, so a program can
  /// load them when it opens. The panel shows a tree whenever one of its rows is a branch,
  /// whatever ``SearchPanel/layout(_:)`` says. In a tree the sections are those of the outermost
  /// rows.
  public func children(_ children: [Self]) -> Self {
    var copy = self
    copy.isBranch = true
    copy.children = children
    return copy
  }

  /// This row with `icon` before its label.
  public func icon(_ icon: IconName) -> Self {
    setting(\.icon, icon)
  }

  /// This row with the avatar `mark` before its label, in place of an icon.
  ///
  /// ``SearchPanelLayout/cards`` draws the mark. A row of one line leaves its place blank, so
  /// give it an ``icon(_:)`` instead.
  public func mark(_ mark: SearchPanelMark) -> Self {
    setting(\.mark, mark)
  }

  /// This row with a dot in the color of `tone` before its label.
  public func dot(_ tone: Tone) -> Self {
    setting(\.dot, tone)
  }

  /// This row with `badges` after its label.
  public func badges(_ badges: [Chip]) -> Self {
    setting(\.badges, badges)
  }

  /// This row with `chips` after its badges, each one on or off.
  public func chips(_ chips: [SearchPanelChip]) -> Self {
    setting(\.chips, chips)
  }

  /// This row tinted in the color of `tone`.
  public func tone(_ tone: Tone) -> Self {
    setting(\.tone, tone)
  }

  /// This row dimmed when `disabled` is true. A person can select it, and can neither choose
  /// it nor act on it.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? .yes : nil)
  }

  /// This row dimmed, with `reason` in place of its detail. A person can select it, and can
  /// neither choose it nor act on it.
  public func disabled(reason: String) -> Self {
    setting(\.disabled, .reason(reason))
  }

  /// This row with `text` as its tooltip, in a terminal that draws its own controls.
  public func help(_ text: String) -> Self {
    setting(\.help, text)
  }

  /// The row as it is drawn `level` branches deep. A branch is sent closed: what is open is
  /// kept apart from the rows, which are measured again when they change.
  func row(at level: Int) -> SearchPanelRow {
    var row = row
    row.depth = level
    row.isOpen = isBranch ? false : nil
    return row
  }

  private func setting<Setting>(
    _ keyPath: WritableKeyPath<SearchPanelRow, Setting>, _ value: Setting
  ) -> Self {
    var copy = self
    copy.row[keyPath: keyPath] = value
    return copy
  }
}

extension SearchPanelItem: Sendable where Value: Sendable {}

/// A button in the bar at the foot of a ``SearchPanel``, with what it does.
///
/// ```swift
/// SearchPanelAction("Cook", role: .primary) { id in cook(id) }
///   .keyboardShortcut("enter")
/// SearchPanelAction("New recipe") { addRecipe() }
///   .keyboardShortcut("ctrl", "n")
/// ```
///
/// An action whose closure takes a value acts on the selected row, and is dimmed while there
/// is none or it is disabled. The other kind acts on no row and works without one.
///
/// Its shortcut works while the panel is open. A shortcut that is a plain letter is typed
/// into the search field while that has the focus, so give it `ctrl` or `alt`. The action
/// with `enter` takes the place of ``SearchPanel/onActivate(_:)``, for a click on the
/// selected row as well. The one with `esc` closes the panel, and takes the place of
/// ``SearchPanel/onClose(_:)``.
///
/// An action can ask a question before it acts. `y` says yes and Escape says no. Enter
/// presses the button the cursor marks, which the arrows and Tab move: the question of an
/// action with the role `destructive` starts on the button that keeps the row, and any other
/// question on the button that does it.
public struct SearchPanelAction<Value: Hashable> {
  private(set) var button: SearchPanelButton
  /// What it does with a row; `nil` for an action on none.
  let onRow: ((Value) -> Void)?
  let onNothing: (() -> Void)?
  /// The question asked about a row first; `nil` for an action that is done at once.
  let question: ((Value) -> String)?

  /// A button for `role` that reads `label` and calls `action` with the value of the
  /// selected row. The primary one stands last in the bar.
  ///
  /// ```swift
  /// SearchPanelAction(
  ///   "Delete", role: .destructive, confirm: { id in "Delete \(name(of: id))?" }
  /// ) { id in
  ///   delete(id)
  /// }
  /// ```
  ///
  /// With `confirm` the panel first asks what it returns, in the place of the selected row.
  /// `y` or a click on the button that reads `label` says yes and calls `action`; Escape or a
  /// click on the other one keeps the row. Enter keeps the row of a destructive action and
  /// does any other action, until the arrows or Tab move the cursor. The question closes, and `action` is not called, when its row goes,
  /// is disabled or is no longer the selected one, and when the action goes, is disabled or
  /// would ask something else.
  public init(
    _ label: String, role: ButtonRole? = nil,
    confirm: ((_ value: Value) -> String)? = nil,
    action: @escaping (_ value: Value) -> Void
  ) {
    button = Self.button(label, role, needsRow: true)
    onRow = action
    onNothing = nil
    question = confirm
  }

  /// A button for `role` that reads `label` and calls `action`, whatever row is selected.
  /// The primary one stands last in the bar.
  public init(_ label: String, role: ButtonRole? = nil, action: @escaping () -> Void) {
    button = Self.button(label, role, needsRow: false)
    onRow = nil
    onNothing = action
    question = nil
  }

  private static func button(
    _ label: String, _ role: ButtonRole?, needsRow: Bool
  ) -> SearchPanelButton {
    var button = SearchPanelButton(label, id: label)
    button.isPrimary = role == .primary
    button.isDanger = role == .destructive
    button.needsRow = needsRow
    return button
  }

  /// This action done by a key as well: `first` and then the keys of `more`, held together,
  /// such as `"ctrl", "d"`.
  public func keyboardShortcut(_ first: String, _ more: String...) -> Self {
    setting(\.keys, [first] + more)
  }

  /// This action done by `keys`, held together, as well. An empty list gives it none.
  public func keyboardShortcut(_ keys: [String]) -> Self {
    setting(\.keys, keys)
  }

  /// This action at the right of the bar, before the primary one.
  public func trailing(_ trailing: Bool = true) -> Self {
    setting(\.isEnd, trailing)
  }

  /// This action drawn pressed when `pressed` is true, as a switch that is on.
  public func pressed(_ pressed: Bool = true) -> Self {
    setting(\.isOn, pressed)
  }

  /// This action dimmed and inert when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? .yes : nil)
  }

  /// This action dimmed and inert, with `reason` as its tooltip in a terminal that draws its
  /// own controls.
  public func disabled(reason: String) -> Self {
    setting(\.disabled, .reason(reason))
  }

  private func setting<Setting>(
    _ keyPath: WritableKeyPath<SearchPanelButton, Setting>, _ value: Setting
  ) -> Self {
    var copy = self
    copy.button[keyPath: keyPath] = value
    return copy
  }
}
