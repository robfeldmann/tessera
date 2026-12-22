/// The lines of a select's menu: the options a query leaves, in their order, with a header
/// over each run of a group and a rule before the options of none that follow one.
struct SelectList: Equatable {
  struct Line: Equatable, RowRingLine {
    enum Content: Equatable {
      /// The place of a menu without options.
      case empty
      case header(String)
      case option(SelectOption)
      case separator
    }

    var content: Content

    var option: SelectOption? {
      guard case .option(let option) = content else {
        return nil
      }
      return option
    }

    var rowID: String? {
      option?.value
    }

    var isEnabled: Bool {
      option?.isDisabled == false
    }

    var isFirst: Bool {
      true
    }
  }

  private(set) var lines: [Line] = []
  /// The options listed, in their order.
  private(set) var options: [SelectOption]

  /// The list of the options whose label holds `filter`, whatever the case of its letters;
  /// all of them for an empty one.
  init(_ options: [SelectOption], filter: String) {
    self.options =
      filter.isEmpty
      ? options
      : options.filter { Self.match(of: filter, in: $0.title) != nil }
    var group: String?
    for option in self.options {
      if option.group != group {
        group = option.group
        if let group {
          lines.append(Line(content: .header(group)))
        } else {
          lines.append(Line(content: .separator))
        }
      }
      lines.append(Line(content: .option(option)))
    }
    if lines.isEmpty {
      lines = [Line(content: .empty)]
    }
  }

  /// The characters of `text` that are `query`, whatever the case of their letters; `nil`
  /// when it does not hold the query or the query is empty.
  static func match(of query: String, in text: String) -> Range<Int>? {
    guard !query.isEmpty else {
      return nil
    }
    let sought = query.map { $0.lowercased() }
    let letters = text.map { $0.lowercased() }
    guard letters.count >= sought.count else {
      return nil
    }
    let start = (0...letters.count - sought.count).first { start in
      letters[start..<start + sought.count].elementsEqual(sought)
    }
    return start.map { $0..<$0 + sought.count }
  }

  /// The index of the option the cursor is on: the one whose value is `value` while it can
  /// be chosen, else the first that can; `nil` when none can.
  func cursor(at value: String?) -> Int? {
    options.firstIndex { $0.value == value && !$0.isDisabled }
      ?? options.firstIndex { !$0.isDisabled }
  }

  /// The value of the option a `move` from the one at `value` goes to. Up and down go round
  /// from one end to the other, a page stops at the ends.
  func target(_ move: RowMove, from value: String?) -> String? {
    let enabled = options.map { !$0.isDisabled }
    let current = cursor(at: value)
    var target = RowCursor.target(move, from: current, enabled: enabled)
    if target == nil {
      switch move {
      case .next: target = enabled.firstIndex(of: true)
      case .previous: target = enabled.lastIndex(of: true)
      default: break
      }
    }
    return (target ?? current).map { options[$0].value }
  }

  /// The value of the next option that can be chosen after the one at `value`, going
  /// round, whose label starts with `typed`, whatever the case of its letters.
  func seek(_ typed: String, from value: String?) -> String? {
    guard let start = cursor(at: value) else {
      return nil
    }
    let typed = typed.lowercased()
    for step in 1...options.count {
      let option = options[(start + step) % options.count]
      if !option.isDisabled, option.title.lowercased().hasPrefix(typed) {
        return option.value
      }
    }
    return nil
  }
}

extension SelectOption {
  /// What the option and the trigger show of it.
  var title: String {
    label ?? value
  }
}
