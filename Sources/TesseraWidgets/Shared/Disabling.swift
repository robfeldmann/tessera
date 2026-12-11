import TesseraCore

/// Whether a control, a row or an action is dimmed and inert, and why: its `disabled`.
@_spi(Kinds) public enum Disabling: Hashable, PropValue, Sendable {
  /// Dimmed and inert, with this reason as its tooltip.
  case reason(String)
  /// Dimmed and inert.
  case yes

  package static var propKinds: PropKinds { [.name, .record] }

  package static var names: Set<String> { ["yes"] }

  package static var fields: Set<String> { ["reason"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .reason(let reason): .record(["reason": .string(reason)])
    case .yes: .name("yes")
    }
  }
}
