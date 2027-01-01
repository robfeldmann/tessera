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
  /// The words of the views the view marks, one text to a line.
  private let markedText: () -> String

  /// The requests of the view at `node`, which may copy a text of up to `copyLimit` UTF-8
  /// bytes, or none when that is `nil`. `markedText` reads the words of the views it marks.
  init(
    node: NodeIdentity, copyLimit: Int?, markedText: @escaping () -> String = { "" }
  ) {
    self.node = node
    self.copyLimit = copyLimit
    self.markedText = markedText
  }

  /// Asks for the layer that holds the view to close, as Escape closes it. The view must
  /// then answer ``EventDisposition/handled``, or the request is dropped. A view of the
  /// page is in no layer, and the request does nothing.
  package mutating func closeLayer() {
    closesLayer = true
  }

  /// Asks the host to put on the clipboard the words of the views under this one that a
  /// ``_CopiedRegionView`` marks, one text to a line, as ``copy(_:)`` would, and answers
  /// whether they have any. With none, the clipboard stays as it is.
  package mutating func copyMarkedText() -> Bool {
    let text = markedText()
    copy(text)
    return !text.isEmpty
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

/// A view that shows words a view around it can copy.
package protocol _CopyableTextView: View {
  /// The words the view shows, without their styles.
  var copyableText: String { get }

  /// Whether there are any such words. Layout asks this, so a view whose words take work
  /// to build answers without building them.
  var hasCopyableText: Bool { get }
}

extension _CopyableTextView {
  package var hasCopyableText: Bool { !copyableText.isEmpty }
}

/// A view that builds only some of its rows, and reads the words of the others without
/// building them.
package protocol _PartlyBuiltView: View {
  /// The words of the rows before the built ones and of those after them, one text to a line.
  var unbuiltWords: (before: [String], after: [String]) { get }

  /// Whether ``unbuiltWords`` has any, without building them.
  var hasUnbuiltWords: Bool { get }
}

/// A view whose words are read before those of its siblings: a title that stands above what
/// it heads and follows it among them.
package protocol _LeadingWordsView: View {}

/// A view whose words ``HostRequests/copyMarkedText()`` puts on the clipboard: those of
/// every ``_CopyableTextView`` under it, and of the rows a ``_PartlyBuiltView`` under it
/// has not built.
package protocol _CopiedRegionView: View {}
