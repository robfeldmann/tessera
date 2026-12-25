/// The lines of a picker's menu: the options a query leaves, in their order, with a header
/// over each run of a group and a rule before the options of none that follow one.
struct PickerMenuList: Equatable {
  /// The list last built of one set of options, so what one key asks of it filters them
  /// once.
  final class Cache {
    private var last: (filter: String, list: PickerMenuList)?

    /// The list of `options`, which are the same at every call, for `filter`.
    func list(_ options: [PickerMenuOption], filter: String) -> PickerMenuList {
      if let last, last.filter == filter {
        return last.list
      }
      let list = PickerMenuList(options, filter: filter)
      last = (filter, list)
      return list
    }
  }

  struct Line: Equatable, RowRingLine {
    enum Content: Equatable {
      /// The place of a menu without options.
      case empty
      case header(String)
      case option(PickerMenuOption)
      case separator
    }

    var content: Content

    var option: PickerMenuOption? {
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
  private(set) var options: [PickerMenuOption]

  /// The list of the options whose label holds `filter`, whatever the case of its letters;
  /// all of them for an empty one.
  init(_ options: [PickerMenuOption], filter: String) {
    let sought = Self.letters(of: filter)
    self.options =
      sought.isEmpty
      ? options
      : options.filter { Self.match(of: sought, in: $0.title) != nil }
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

  /// The characters of `text`, each in lower case.
  static func letters(of text: String) -> [String] {
    text.map { $0.lowercased() }
  }

  /// The characters of `text` that are `sought`, the ``letters(of:)`` of a query, whatever
  /// the case of their letters; `nil` when it does not hold them or there are none.
  static func match(of sought: [String], in text: String) -> Range<Int>? {
    sought.isEmpty ? nil : match(of: sought, in: letters(of: text))
  }

  /// The places in `letters`, the ``letters(of:)`` of a text, that hold `sought`.
  static func match(of sought: [String], in letters: [String]) -> Range<Int>? {
    guard !sought.isEmpty, letters.count >= sought.count else {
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

  /// The place of the option whose value is `value` among those that can be chosen; `nil`
  /// when it is not one of them.
  func place(of value: String) -> Int? {
    var place = 0
    for option in options where !option.isDisabled {
      if option.value == value {
        return place
      }
      place += 1
    }
    return nil
  }

  /// The value of the option at `place` among those that can be chosen, or of the last of
  /// them when there are fewer; `nil` when there are none.
  func value(at place: Int) -> String? {
    var left = place
    var last: String?
    for option in options where !option.isDisabled {
      last = option.value
      if left == 0 {
        break
      }
      left -= 1
    }
    return last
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

extension PickerMenuOption {
  /// What the option and the trigger show of it.
  var title: String {
    label ?? value
  }
}
