import TesseraCore

/// What a person, or a surface that hosts the view, does to a ``TextEntry``.
///
/// Each one has a described form, so a key, a paste, a press and a surface that sends the
/// event itself all change the text in one place, ``TextEntry/receive(_:state:)``.
package enum TextEntryEvent: Equatable {
  /// The selection goes to the clipboard.
  case copy
  /// The selection goes to the clipboard and out of the text.
  case cut
  /// A key's or a paste's command.
  case edit(TextEditCommand)
  /// The caret goes before the character at this place, counted as a reader counts them. At
  /// a place between two rows of a wrapped line, `holdsRowEnd` keeps it at the end of the
  /// first.
  case place(Int, holdsRowEnd: Bool = false)
  /// The edit taken back last is made again.
  case redo
  /// The whole text is this one now, as a surface with a text field of its own reports it.
  case replace(String)
  /// A secret shows its text, or hides it.
  case reveal(Bool)
  /// A press on the text, or a drag from it, selects.
  case span(TextEditSpan)
  /// A secret shows its text when it is hidden and hides it when it shows.
  case toggleReveal
  /// The last edit is taken back.
  case undo

  /// Whether the event would change the text.
  package var changesText: Bool {
    switch self {
    case .edit(.delete), .edit(.insert), .edit(.paste), .replace, .cut, .undo, .redo: true
    case .edit(.move), .edit(.submit), .place, .span, .copy, .reveal, .toggleReveal: false
    }
  }

  /// The event `described` spells, or `nil` when it is not one of a text's.
  package init?(_ described: DescribedEvent) {
    switch (described.name, described.value) {
    case ("insert", .string(let text)?): self = .edit(.insert(text))
    case ("paste", .string(let text)?): self = .edit(.paste(text))
    case ("submit", nil): self = .edit(.submit)
    case ("change", .string(let text)?): self = .replace(text)
    case ("place", .integer(let place)?): self = .place(place)
    case ("placeRowEnd", .integer(let place)?): self = .place(place, holdsRowEnd: true)
    case ("select", .record(let fields)?):
      let anchor: Int?
      switch fields["anchor"] {
      case nil: anchor = nil
      case .integer(let place)?: anchor = place
      default: return nil
      }
      let by: String
      switch fields["by"] {
      case .name(let name)?, .string(let name)?: by = name
      default: return nil
      }
      guard case .integer(let head)? = fields["cursor"],
        let unit = TextEditUnit(rawValue: by)
      else {
        return nil
      }
      self = .span(
        TextEditSpan(
          anchor: anchor, head: head, unit: unit,
          holdsRowEnd: fields["rowEnd"] == .bool(true)))
    case ("copy", nil): self = .copy
    case ("cut", nil): self = .cut
    case ("undo", nil): self = .undo
    case ("redo", nil): self = .redo
    case ("reveal", .bool(let isShown)?): self = .reveal(isShown)
    case ("reveal", nil): self = .toggleReveal
    case ("delete", .name(let name)?), ("delete", .string(let name)?):
      guard let movement = TextEditMovement(rawValue: name) else {
        return nil
      }
      self = .edit(.delete(movement))
    case ("move", .name(let name)?), ("select", .name(let name)?),
      ("move", .string(let name)?), ("select", .string(let name)?):
      guard let movement = TextEditMovement(rawValue: name) else {
        return nil
      }
      self = .edit(.move(movement, extending: described.name == "select"))
    default:
      return nil
    }
  }

  /// The event as a described one. One that carries text of a secret is marked, so nothing
  /// that records events keeps it.
  package func described(isSecret: Bool) -> DescribedEvent {
    switch self {
    case .edit(.insert(let text)):
      DescribedEvent(name: "insert", value: .string(text), isSecret: isSecret)
    case .edit(.paste(let text)):
      DescribedEvent(name: "paste", value: .string(text), isSecret: isSecret)
    case .edit(.submit):
      DescribedEvent(name: "submit")
    case .edit(.delete(let movement)):
      DescribedEvent(name: "delete", value: .name(movement.rawValue))
    case .edit(.move(let movement, let isExtending)):
      DescribedEvent(
        name: isExtending ? "select" : "move", value: .name(movement.rawValue))
    case .place(let place, let holdsRowEnd):
      DescribedEvent(name: holdsRowEnd ? "placeRowEnd" : "place", value: .integer(place))
    case .span(let span):
      {
        var fields: [String: DescriptionValue] = [
          "cursor": .integer(span.head), "by": .name(span.unit.rawValue),
          "rowEnd": .bool(span.holdsRowEnd),
        ]
        fields["anchor"] = span.anchor.map(DescriptionValue.integer)
        return DescribedEvent(name: "select", value: .record(fields))
      }()
    case .copy: DescribedEvent(name: "copy")
    case .cut: DescribedEvent(name: "cut")
    case .undo: DescribedEvent(name: "undo")
    case .redo: DescribedEvent(name: "redo")
    case .replace(let text):
      DescribedEvent(name: "change", value: .string(text), isSecret: isSecret)
    case .reveal(let isShown):
      DescribedEvent(name: "reveal", value: .bool(isShown))
    case .toggleReveal: DescribedEvent(name: "reveal")
    }
  }
}
