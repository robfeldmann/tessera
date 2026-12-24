import TesseraTerminalInput

/// What a view that takes an event asks of the host that sent it, such as to put text on
/// the clipboard, or to close the layer that holds the view.
///
/// The graph hands an empty one to ``DescribedView/receive(_:asking:)`` or
/// ``StatefulView/receive(_:state:asking:)`` with each event, and keeps what the view asked
/// only when it answers ``EventDisposition/handled``. The host takes it from the graph after
/// the event, with ``ViewGraph/takeCopyRequest()``, and carries it out in its own way: a
/// terminal host writes to the terminal, and a host with a clipboard of its own sets that.
package struct HostRequests {
  /// What the view asked to put on the clipboard, or `nil` when it asked for nothing.
  private(set) var copyRequest: CopyRequest?
  /// Whether the view asked for the layer that holds it to close.
  private(set) var closesLayer = false

  private let node: NodeIdentity
  /// The most UTF-8 bytes a copied text may have, or `nil` when no text is accepted.
  private let copyLimit: Int?

  /// The requests of the view at `node`, which may copy a text of up to `copyLimit` UTF-8
  /// bytes, or none when that is `nil`.
  init(node: NodeIdentity, copyLimit: Int?) {
    self.node = node
    self.copyLimit = copyLimit
  }

  /// Asks for the layer that holds the view to close, as Escape closes it. The view must
  /// then answer ``EventDisposition/handled``, or the request is dropped. A view of the
  /// page is in no layer, and the request does nothing.
  package mutating func closeLayer() {
    closesLayer = true
  }

  /// Asks the host to put `text` on the clipboard, in place of any text asked for before,
  /// and answers whether the host accepts it.
  ///
  /// A view that cuts deletes its text only when this answers `true`. It answers `false`
  /// for a text that is empty or longer than the host takes, for a host that writes no
  /// clipboard, and for an event that is no deliberate act of the user, and the clipboard
  /// then stays as it is. `true` says that the host will write the text, not that it
  /// arrived: a terminal may ignore a write without a word. The view must then answer
  /// ``EventDisposition/handled``, or the request is dropped. A view that holds a secret
  /// must not hand its text over.
  @discardableResult
  package mutating func copy(_ text: String) -> Bool {
    guard !text.isEmpty else {
      return false
    }
    let isAccepted = copyLimit.map { text.utf8.count <= $0 } ?? false
    copyRequest = CopyRequest(node: node, text: text, isAccepted: isAccepted)
      .replacing(copyRequest)
    return isAccepted
  }
}

/// The text a view asked its host to put on the clipboard while it took an event.
package struct CopyRequest: Equatable, Sendable {
  /// The node whose view asked, so a host that keeps records can tell whether the view
  /// holds a secret.
  package var node: NodeIdentity

  /// The text, which is never empty.
  package var text: String

  /// Whether the view was told that the host accepts the text. A host is handed a refused
  /// one so that it can say why it was refused.
  package var isAccepted: Bool

  /// The request that stands when this one is made after `earlier`: this one, unless it was
  /// refused and `earlier` was accepted, whose view may have deleted the text since.
  package func replacing(_ earlier: Self?) -> Self {
    guard let earlier, earlier.isAccepted, !isAccepted else {
      return self
    }
    return earlier
  }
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
