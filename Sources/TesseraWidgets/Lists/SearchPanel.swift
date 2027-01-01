import TesseraCore

/// A sheet over the page in which a person searches rows and chooses one.
///
/// ```swift
/// if isChoosing {
///   SearchPanel(items: recipes.map { SearchPanelItem($0.name, value: $0.id) })
///     .title("Recipes")
///     .placeholder("Search recipes")
///     .onActivate { id in open(id) }
///     .onClose { isChoosing = false }
/// }
/// ```
///
/// The panel is open from when it is in the page, and takes every key. Typing goes to its
/// search field and narrows the rows to those whose label holds the letters, in their order;
/// the first of them is selected. The arrows and the page keys move the selection. Enter or
/// a click on the selected row chooses it: the panel does the action of ``onActivate(_:)``
/// and stays open until the program takes it out of the page. Escape, or a click outside,
/// closes it and calls ``onClose(_:)``; take it out of the page there.
///
/// ### Selection
///
/// A row is known by its value. A panel made without a selection keeps the selected row
/// itself. One made with a binding, or with a plain value the program changes in
/// ``onSelect(_:)``, leaves it to the program, as for a preview of the selected row.
///
/// While there are rows, one is selected. When nothing is, or the selected row goes, the
/// panel selects the first one, or the one now in its place, and tells the program at once. A
/// panel over a constant binding shows its choice, and a person can neither move nor choose
/// it.
///
/// ### Search
///
/// The panel holds the text of its search field, or a program holds it in ``query(_:)``. A
/// program that finds the rows itself, in a file system or a database, says in
/// ``matched(to:)`` which text they match; until those are the rows of the text in the
/// field, none of them can be chosen. The field takes typing meanwhile, and while
/// ``state(_:)`` says that the rows load or failed, so a slow search loses no letters.
///
/// A panel redraws as quickly over ten thousand rows as over ten when `items` stays the same
/// array. Keep that array and make it anew when what it shows changes, rather than on every
/// frame.
public struct SearchPanel<Value: Hashable, Preview: View>: View {
  private let items: [SearchPanelItem<Value>]
  private let selection: Selection
  private var control: SearchPanelControl<Preview>
  private var currentValues: [Value] = []
  private var expandedValues: Binding<Set<Value>>?
  private var scopeChoice: SearchPanelChoice?
  private var tabChoice: SearchPanelChoice?
  private var queryText: Binding<String>?
  private var matchedText: String?
  private var buttons: [SearchPanelAction<Value>] = []
  private var editAction: ((String) -> Void)?
  private var selectAction: ((Value) -> Void)?
  private var activateAction: ((Value) -> Void)?

  public var body: some View {
    var control = control
    control.program = program
    control.scope = scopeChoice?.read()
    control.tab = tabChoice?.read()
    control.actions = namedActions
    if let editAction {
      control = control.onEdit { text, _ in editAction(text) }
    }
    if let queryText {
      control = control.onEdit { [editAction] text, _ in
        queryText.wrappedValue = text
        editAction?(text)
      }
    }
    return control
  }

  private var program: SearchPanelProgram {
    let (buttons, selection) = (buttons, selection)
    let (selectAction, activateAction) = (selectAction, activateAction)
    var program = SearchPanelProgram(
      rows: SearchPanelRows(items),
      selection: selection.isHeldByPanel
        ? .panel
        : .program(
          selection.value.map { ValueKey(value: $0) }, isConstant: selection.isConstant),
      select: {
        selection.write?(Self.value(of: $0))
        selectAction?(Self.value(of: $0))
      },
      activate: { activateAction?(Self.value(of: $0)) },
      act: { action, row in
        buttons[action].onNothing?()
        if let row {
          buttons[action].onRow?(Self.value(of: row))
        }
      })
    program.question = { action, row in
      buttons[action].question?(Self.value(of: row))
    }
    program.scope = scopeChoice
    program.tab = tabChoice
    program.current = currentValues.map { ValueKey(value: $0) }
    program.isActivated = activateAction != nil
    program.query = queryText?.wrappedValue
    program.readQuery = queryText.map { text in { text.wrappedValue } }
    program.isQueryConstant = queryText?.isConstant == true
    program.matched = matchedText
    if let expandedValues {
      program.isExpandedConstant = expandedValues.isConstant
      program.readExpanded = {
        let values = expandedValues.wrappedValue
        return SearchPanelExpanded(all: ValueKey(value: values)) {
          Set(values.lazy.map { ValueKey(value: $0) })
        }
      }
      program.expand = { key, isExpanded in
        var values = expandedValues.wrappedValue
        if isExpanded {
          values.insert(Self.value(of: key))
        } else {
          values.remove(Self.value(of: key))
        }
        expandedValues.wrappedValue = values
      }
    }
    return program
  }

  /// The buttons, each with an id of its own that is no act of the panel.
  private var namedActions: [SearchPanelButton] {
    var names = PickerTexts(reserving: SearchPanelControl<Preview>.ownActs)
    return zip(buttons, names.claim(buttons.map(\.button.id))).map { action, id in
      var button = action.button
      button.id = id
      return button
    }
  }

  private init(
    _ items: [SearchPanelItem<Value>], _ selection: Selection, preview: () -> Preview
  ) {
    self.items = items
    self.selection = selection
    control = SearchPanelControl(preview: preview)
    if Preview.self != EmptyView.self {
      control.previewPlacement = .side
    }
  }

  /// A panel of `items` that keeps the selected row itself, with `preview` beside the rows.
  public init(
    items: [SearchPanelItem<Value>], @ViewBuilder preview: () -> Preview
  ) {
    self.init(items, Selection(isHeldByPanel: true), preview: preview)
  }

  /// A panel of `items` with the row of `selection` selected, and `preview` beside the rows.
  /// Another row is selected when the program answers ``onSelect(_:)`` with it.
  public init(
    items: [SearchPanelItem<Value>], selection: Value?,
    @ViewBuilder preview: () -> Preview
  ) {
    self.init(items, Selection(value: selection), preview: preview)
  }

  /// A panel of `items` with the row of `selection` selected, and `preview` beside the rows.
  /// The value of the row a person selects is written to it.
  public init(
    items: [SearchPanelItem<Value>], selection: Binding<Value>,
    @ViewBuilder preview: () -> Preview
  ) {
    self.init(items, Selection(selection), preview: preview)
  }

  /// A panel of `items` with the row of `selection` selected, and `preview` beside the rows.
  /// The value of the row a person selects is written to it, and of the first one when it is
  /// `nil`.
  public init(
    items: [SearchPanelItem<Value>], selection: Binding<Value?>,
    @ViewBuilder preview: () -> Preview
  ) {
    self.init(items, Selection(selection), preview: preview)
  }

  /// The program's value behind `key`, which was made from one.
  private static func value(of key: ValueKey) -> Value {
    guard let value = key.value.base as? Value else {
      preconditionFailure("A panel's row has a value of another type.")
    }
    return value
  }

  // MARK: The head

  /// This panel titled `title`.
  public func title(_ title: some SpansConvertible) -> Self {
    setting(\.control.title, title.spans)
  }

  /// This panel with `subtitle` after its title.
  public func subtitle(_ subtitle: some SpansConvertible) -> Self {
    setting(\.control.subtitle, subtitle.spans)
  }

  /// This panel with `icon` before its title.
  public func icon(_ icon: IconName) -> Self {
    setting(\.control.icon, icon)
  }

  // MARK: The search

  /// This panel showing `text` in its search field while that is empty.
  public func placeholder(_ text: String) -> Self {
    setting(\.control.placeholder, text)
  }

  /// This panel with the text of its search field in `query`.
  ///
  /// The binding has the last word: when it changes or refuses what a person types, the field
  /// shows its text. Over a constant binding the field takes no typing.
  public func query(_ query: Binding<String>) -> Self {
    setting(\.queryText, query)
  }

  /// This panel doing `perform` with the text of its search field when a person changes it,
  /// after it is written to the binding of ``query(_:)``.
  public func onEdit(_ perform: @escaping (_ query: String) -> Void) -> Self {
    setting(\.editAction, perform)
  }

  /// This panel over rows the program found itself for the text `query`. The panel shows them
  /// all, in their order.
  ///
  /// ```swift
  /// SearchPanel(items: found.rows)
  ///   .query($query)
  ///   .matched(to: found.query)
  /// ```
  ///
  /// While `query` is not exactly the text in the search field, the rows are those of an earlier
  /// search. They stay in sight, and a person can neither select nor choose one. When it is,
  /// the first row is selected.
  public func matched(to query: String) -> Self {
    setting(\.matchedText, query)
  }

  // MARK: The rows

  /// This panel calling its rows `noun`, a plural such as "recipes", where it says that there
  /// are none.
  public func noun(_ noun: String) -> Self {
    setting(\.control.noun, noun)
  }

  /// This panel marking the rows of `values` as the ones in use.
  public func current(_ values: [Value]) -> Self {
    setting(\.currentValues, values)
  }

  /// This panel laying its rows out as `layout` says.
  public func layout(_ layout: SearchPanelLayout) -> Self {
    setting(\.control.layout, layout)
  }

  /// This panel with the facts of its rows in `columns`, each under its head. The facts are
  /// those of ``SearchPanelItem/facts(_:)``, in the order of the columns.
  ///
  /// ```swift
  /// .columns {
  ///   SearchPanelColumn("Time").trailing()
  ///   if showsServings {
  ///     SearchPanelColumn("Serves").trailing()
  ///   }
  /// }
  /// ```
  ///
  /// A fact belongs to the column in its place, and those past the last column are not drawn.
  /// Put a column that is not always there last, or give the rows other facts without it.
  public func columns(
    @ColumnBuilder<SearchPanelColumn> _ columns: () -> [SearchPanelColumn]
  ) -> Self {
    setting(
      \.control.columns,
      columns().enumerated().map { place, column in
        var record = column.record
        record.id = SearchPanelColumn.id(at: place)
        return record
      })
  }

  /// This panel with the branches of `values` open, and all others closed. The set changes
  /// when a person opens or closes one.
  ///
  /// The panel keeps this by itself when nothing is given here. A search shows its matches
  /// in every branch, open or not, and leaves the set alone.
  public func expanded(_ values: Binding<Set<Value>>) -> Self {
    setting(\.expandedValues, values)
  }

  /// This panel with the column of scopes `items` beside its rows, and the one of `selection`
  /// marked. The value of the scope a person chooses is written to it.
  ///
  /// ```swift
  /// SearchPanel(items: rows(in: course))
  ///   .scopes(
  ///     selection: $course,
  ///     items: [SearchPanelScope("All", value: nil)]
  ///       + Course.allCases.map { SearchPanelScope($0.name, value: $0) })
  /// ```
  ///
  /// The panel does not know which rows are in a scope: give it those of the new one when
  /// `selection` changes. While they are on their way, ``state(_:)`` with
  /// ``SearchPanelState/loading`` keeps a person from choosing a row of the old one. A panel
  /// too narrow for the column lists the scopes in a menu in its head.
  public func scopes<Scope: Hashable>(
    selection: Binding<Scope>, items: [SearchPanelScope<Scope>]
  ) -> Self {
    let choice = SearchPanelChoice(
      items.map(\.value), labels: items.map(\.record.label), selection: selection)
    var copy = setting(\.scopeChoice, choice)
    copy.control.scopes = zip(items, choice.ids).map { item, id in
      var record = item.record
      record.id = id
      return record
    }
    return copy
  }

  /// This panel with the tabs `items` over its rows, and the one of `selection` marked. The
  /// value of the tab a person chooses is written to it.
  ///
  /// As with ``scopes(selection:items:)``, give the panel the rows of the new tab when
  /// `selection` changes. Tabs with no room are in a menu at the end of the line.
  public func tabs<Tab: Hashable>(
    selection: Binding<Tab>, items: [SearchPanelTab<Tab>]
  ) -> Self {
    let choice = SearchPanelChoice(
      items.map(\.value), labels: items.map(\.record.label), selection: selection)
    var copy = setting(\.tabChoice, choice)
    copy.control.tabs = zip(items, choice.ids).map { item, id in
      var record = item.record
      record.id = id
      return record
    }
    return copy
  }

  /// This panel showing `text` when it has no rows. A search that finds none says so itself.
  public func empty(_ text: some SpansConvertible) -> Self {
    setting(\.control.empty, text.spans)
  }

  /// This panel showing its rows, or in their place that they load or could not be loaded.
  public func state(_ state: SearchPanelState) -> Self {
    setting(\.control.state, state)
  }

  /// This panel saying `message` in ``SearchPanelState/failed``.
  public func message(_ message: some SpansConvertible) -> Self {
    setting(\.control.message, message.spans)
  }

  // MARK: The sheet

  /// This panel in the size `size`.
  public func size(_ size: SearchPanelSize) -> Self {
    setting(\.control.size, size)
  }

  /// This panel with its preview placed as `preview` says, beside the rows when nothing does.
  ///
  /// Beside the rows takes a panel of the size ``SearchPanelSize/lg`` or
  /// ``SearchPanelSize/screen`` in a wide window. In a smaller panel the preview stands
  /// under the rows.
  public func preview(_ preview: SearchPanelPreview) -> Self {
    setting(\.control.previewPlacement, preview)
  }

  /// This panel with the buttons `actions` in the bar at its foot.
  public func actions(_ actions: [SearchPanelAction<Value>]) -> Self {
    setting(\.buttons, actions)
  }

  /// This panel drawn where it stands in the page rather than over it.
  @_spi(Kinds) public func inPlace(_ inPlace: Bool = true) -> Self {
    setting(\.control, control.inPlace(inPlace))
  }

  // MARK: What a person does

  /// This panel doing `perform` with the value of the row a person selects, and of the one
  /// that takes the place of a row that went, after it is written to the binding.
  public func onSelect(_ perform: @escaping (_ value: Value) -> Void) -> Self {
    setting(\.selectAction, perform)
  }

  /// This panel doing `perform` with the value of the row a person chooses, with Enter or a
  /// click on the selected row. An action with the shortcut `enter` is done in its place.
  public func onActivate(_ perform: @escaping (_ value: Value) -> Void) -> Self {
    setting(\.activateAction, perform)
  }

  /// This panel doing `perform` when a person closes it. An action with the shortcut `esc` is
  /// done in its place.
  ///
  /// The panel is drawn no more from then on. Take it out of the page here, so that it opens
  /// again when it next comes into the page.
  public func onClose(_ perform: @escaping () -> Void) -> Self {
    setting(\.control, control.onClose(perform))
  }

  private func setting<Setting>(
    _ keyPath: WritableKeyPath<Self, Setting>, _ value: Setting
  ) -> Self {
    var copy = self
    copy[keyPath: keyPath] = value
    return copy
  }
}

extension SearchPanel {
  /// The selection as the program gave it.
  private struct Selection {
    var isHeldByPanel = false
    var value: Value?
    var write: ((Value) -> Void)?
    var isConstant = false

    init(isHeldByPanel: Bool) {
      self.isHeldByPanel = isHeldByPanel
    }

    init(value: Value?) {
      self.value = value
    }

    init(_ binding: Binding<Value>) {
      value = binding.wrappedValue
      write = { binding.wrappedValue = $0 }
      isConstant = binding.isConstant
    }

    init(_ binding: Binding<Value?>) {
      value = binding.wrappedValue
      write = { binding.wrappedValue = $0 }
      isConstant = binding.isConstant
    }
  }
}

extension SearchPanel where Preview == EmptyView {
  /// A panel of `items` that keeps the selected row itself.
  public init(items: [SearchPanelItem<Value>]) {
    self.init(items: items) {}
  }

  /// A panel of `items` with the row of `selection` selected. Another row is selected when
  /// the program answers ``onSelect(_:)`` with it.
  public init(items: [SearchPanelItem<Value>], selection: Value?) {
    self.init(items: items, selection: selection) {}
  }

  /// A panel of `items` with the row of `selection` selected. The value of the row a person
  /// selects is written to it.
  public init(items: [SearchPanelItem<Value>], selection: Binding<Value>) {
    self.init(items: items, selection: selection) {}
  }

  /// A panel of `items` with the row of `selection` selected. The value of the row a person
  /// selects is written to it, and of the first one when it is `nil`.
  public init(items: [SearchPanelItem<Value>], selection: Binding<Value?>) {
    self.init(items: items, selection: selection) {}
  }
}
