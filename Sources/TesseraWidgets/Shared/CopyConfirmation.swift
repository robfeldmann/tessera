@_spi(Kinds) import TesseraCore

/// Whether a control that copies still says that it has. A view notes each copy sent from
/// it, asks to be drawn again when the time is up, and ends it as it reconciles.
///
/// The host writes the text to the terminal, which confirms nothing, so this says that the
/// text was sent and not that the clipboard holds it.
package struct CopyConfirmation: Equatable, Sendable {
  /// How long the control says so after the latest copy.
  static let duration = Duration.seconds(2)

  private(set) var end: Duration?
  private var text = ""

  var isShowing: Bool { end != nil }

  /// Starts the time over at `now`, when `text` was sent. A view that cannot say again
  /// what it would copy gives none.
  mutating func note(at now: Duration, of text: String = "") {
    end = now + Self.duration
    self.text = text
  }

  /// Ends it once the time is up at `now`, or once `text`, what a copy would send now, is
  /// no longer what was sent.
  mutating func expire(at now: Duration, of text: String = "") {
    if let end, now >= end || text != self.text {
      self = Self()
    }
  }

  /// What the key legend says of the copy key meanwhile: `done`, in its own case.
  func legend(_ done: String, in wording: Wording) -> KeyDeclaration.Confirmation? {
    end.map {
      KeyDeclaration.Confirmation(label: wording.legend.buttonTitle(done), until: $0)
    }
  }

  /// One instant, when the time is up, and none while nothing is said.
  func tickRequirement(in environment: EnvironmentValues) -> TickRequirement {
    guard let end, environment.surfaceKind != .described else {
      return .none
    }
    return .at(end)
  }
}
