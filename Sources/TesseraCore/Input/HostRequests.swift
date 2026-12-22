import TesseraTerminalInput

/// What a view that takes an event asks of the host that sent it, such as to put text on
/// the clipboard.
///
/// The graph hands an empty one to ``DescribedView/receive(_:asking:)`` or
/// ``StatefulView/receive(_:state:asking:)`` with each event, and keeps what the view asked
/// only when it answers ``EventDisposition/handled``. The host takes it from the graph after
/// the event, with ``ViewGraph/takeCopyRequest()``, and carries it out in its own way: a
/// terminal host writes to the terminal, and a host with a clipboard of its own sets that.
package struct HostRequests {
  /// The text to put on the clipboard, or `nil` when the view asked for none.
  package private(set) var copiedText: String?

  package init() {}

  /// Asks the host to put `text` on the clipboard, in place of any text asked for before.
  ///
  /// An empty `text` asks for nothing, so a view with nothing selected leaves the clipboard
  /// as it is. The view is told neither whether the host can write its clipboard nor
  /// whether it did. A view that holds a secret must not hand its text over.
  package mutating func copy(_ text: String) {
    guard !text.isEmpty else {
      return
    }
    copiedText = text
  }
}

/// The text a view asked its host to put on the clipboard while it took an event.
package struct CopyRequest: Equatable, Sendable {
  /// The node whose view asked, so a host that keeps records can tell whether the view
  /// holds a secret.
  package var node: NodeIdentity

  /// The text, which is never empty.
  package var text: String
}

extension InputEvent {
  /// Whether this is a deliberate act that may put text on the clipboard: a key, a press, a
  /// drag or a release, and not a paste, a turn of the wheel or a movement of the pointer.
  var mayCopy: Bool {
    switch self {
    case .key:
      return true
    case .mouse(let mouse):
      switch mouse.kind {
      case .press, .drag, .release: return true
      case .move, .scroll: return false
      }
    default:
      return false
    }
  }
}
