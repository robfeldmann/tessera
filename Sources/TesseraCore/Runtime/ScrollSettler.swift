import TesseraTerminalCore

/// What the reveal step found of the focused view after a layout.
private struct RevealRecord {
  /// The focused view.
  var identity: NodeIdentity
  /// Its ``DescribedView/revealRect`` as it gave it, in its own coordinates.
  var rect: Rect?
  /// Whether that rectangle, held to the frame, or the frame when the view gives none,
  /// showed as much of itself as its scroll ports can show: no port that holds it had to
  /// move.
  var showed: Bool
  /// The rows the nearest ``_RevealsWhole`` view around the view has besides the view's,
  /// none when there is no such view.
  var beside: Int
  /// The offset each scroll port that holds the view is to draw at the next layout, by
  /// the port's node.
  var offsets: [ObjectIdentifier: TerminalPosition]
}

/// What a view larger than its scroll view shows when focus arrives at it, in place of
/// its first row and column.
enum RevealedPart {
  case lastColumn
  case lastRow
  /// Nothing: a press moved focus to a view that ``_StaysUnderPress``.
  case pressed
  /// What it shows already.
  case shown
}

/// A move of a scroll port the reveal step works out before it makes any.
private struct PortMove {
  /// The node of the scroll view.
  let node: RuntimeNode
  /// The offset the port drew at the last layout.
  let drawn: TerminalPosition
  /// The offset the port is to move to.
  var offset: TerminalPosition
}

/// Settles the scroll ports after a layout: moves them to bring the focused view into
/// sight, and reports the ports the program observes.
final class ScrollSettler {
  // swiftformat:sort:begin
  /// Whether the focused view took the last event other than a turn of the wheel, until
  /// a reveal step finds its rectangle moved: a rectangle the view moved itself comes into
  /// sight through every scroll port, one the program moved only through the ports that
  /// neither the user nor the program moved last.
  private var focusTookInput = false
  /// What the reveal step found of the focused view after the last layout, which the next
  /// compares with what it finds to tell why it brings a rectangle into sight.
  private var lastReveal: RevealRecord?
  /// The observer nodes the last walk over the input targets gave a scroll view, so a
  /// later scroll view of the same observer is not its nearest.
  private var observedObservers: Set<ObjectIdentifier> = []
  /// What ``lastReveal`` held when a layer's owner took the layer's keys, which stands again
  /// once the view it is of has focus back: that view only lent the keys, so it is still
  /// where the user and the program left it.
  private var revealBelowOwner: RevealRecord?
  /// Whether a layout left the reveal step undone because a press was held, as
  /// ``revealFocus(identity:node:isLayerOwner:isHeld:part:)`` says, so the end of the
  /// hold runs it.
  private(set) var revealIsOwed = false
  /// The nodes of each ``_ScrollPortObserver`` whose scroll view the last walk over the
  /// input targets found at a port other than the one last given it, with that port, in
  /// document order.
  private var unreportedPorts: [(observer: RuntimeNode, port: ScrollPort)] = []
  /// Whether a turn of the wheel moved something since the reveal step last ran, so a
  /// chosen row the turn moved is not brought into sight.
  private var wheelTurnedSinceReveal = false
  // swiftformat:sort:end

  /// How many ports the last walk over the input targets left to report.
  var unreportedPortCount: Int {
    unreportedPorts.count
  }
}

// MARK: - Revealing the focused view

extension ScrollSettler {
  /// Records whether the focused view, `focused`, took the event `record` dispatched, which
  /// decides how the next layout reveals it.
  func noteDispatch(_ record: DispatchRecord, focused: NodeIdentity?) {
    if case .mouse(let mouse) = record.event, case .scroll = mouse.kind {
      focusTookInput = false
    } else {
      let tookInput =
        record.disposition == .handled && record.handler != nil
        && record.handler == focused
      // A reveal a held press put off is still for the event the view took then.
      focusTookInput = tookInput || (revealIsOwed && focusTookInput)
    }
  }

  /// Records that a new press reached the graph with none held.
  ///
  /// A turn that moved something was laid out before this press, so one still noted moved
  /// nothing, and must not pass for a turn during the hold.
  func notePressBegan() {
    wheelTurnedSinceReveal = false
  }

  /// Has the next reveal treat the focused view as one focus just landed on, so it is
  /// brought back into sight, and run even when no layout is pending.
  func revealAgain() {
    lastReveal = nil
    revealBelowOwner = nil
    revealIsOwed = true
  }

  /// Records that a view took a turn of the wheel.
  func noteWheelTurn() {
    wheelTurnedSinceReveal = true
  }

  /// Brings into sight the focused view, or the part of it its
  /// ``DescribedView/revealRect`` names, from the frames of the last layout, and answers
  /// whether that moved a port through the program's binding, which the root is evaluated
  /// again to show. `identity` is the focused view's, or `nil` when none has focus or the
  /// graph routes no input, `node` is its node, and `isHeld` says whether a held press keeps
  /// the view from being brought into sight.
  ///
  /// The step moves the scroll ports that hold the rectangle when focus has just landed
  /// on the view, first to show the nearest ``_RevealsWhole`` view that holds it, when
  /// one does, then to show the view and then its rectangle; when the rectangle moved
  /// within the view, unless a turn of the wheel moved it, through every port when the
  /// view moved it on an event it took and else through the ports that neither the user
  /// moved last nor the program moved since; and when the rectangle showed at the last
  /// layout and does not now, as after a resize, through those same ports. When the
  /// ``_RevealsWhole`` view grew around a rectangle that showed, as when an error appears
  /// under a control, it also shows what grew, through the ports that have not moved
  /// since. Otherwise, as after a scroll by the user or the program, it moves nothing.
  ///
  /// A focus group says with `part` what a view larger than its port shows of itself when
  /// focus lands on it: its end when focus came from the view after it, or what it shows.
  ///
  /// A layer's owner that holds the layer's keys, which `isLayerOwner` says, takes focus
  /// from the view under the layer only to route them. When that view has focus again, the
  /// step goes on as though focus had never left it, so closing a menu scrolls nothing that
  /// stayed in sight and undoes no scroll a row of the menu made.
  ///
  /// While a press is held the step moves nothing and is owed: the press can move focus,
  /// and scrolling the view then would take what was pressed from under the pointer, so
  /// its release would land on something else. It runs once the hold ends, in the same
  /// step even when nothing else changed: at the release, when the view that took the
  /// press leaves the graph, or when no visible view asks for pointer input. A paste or a
  /// key during the hold ends the wait too, so that the keyboard keeps showing what it
  /// moves after a release the terminal never reported; letting go of a key does not, as
  /// it moves nothing. A turn of the wheel during the hold settles what is owed: the step
  /// records what it finds and moves nothing, so the page stays where the user put it.
  func revealFocus(
    identity: NodeIdentity?, node: RuntimeNode?, isLayerOwner: Bool, isHeld: Bool,
    part: RevealedPart?
  ) -> Bool {
    revealIsOwed = false
    guard identity != nil else {
      lastReveal = nil
      revealBelowOwner = nil
      wheelTurnedSinceReveal = false
      focusTookInput = false
      return false
    }
    guard !isHeld || wheelTurnedSinceReveal else {
      revealIsOwed = true
      return false
    }
    // An update that rebuilt the focused view leaves no node until the next layout.
    guard let node, let view = node.view as? any DescribedView else {
      return false
    }
    if isLayerOwner {
      if revealBelowOwner == nil, lastReveal?.identity != node.identity {
        revealBelowOwner = lastReveal
      }
    } else if let below = revealBelowOwner {
      revealBelowOwner = nil
      if below.identity == node.identity {
        lastReveal = below
        // What the layer's owner took is not the view's.
        focusTookInput = false
      }
    }
    let turnedWheel = wheelTurnedSinceReveal
    wheelTurnedSinceReveal = false
    let frame = node.frame
    // The rectangle as the view gives it tells whether it moved; cut to the frame, it
    // changes with the frame's size too, as in a resize.
    let given = view.revealRect
    let rect = given.flatMap {
      $0.intersection(Rect(origin: TerminalPosition(column: 0, row: 0), size: frame.size))
    }
    let target = Self.seeable(
      rect.map { $0.offset(by: frame.origin) } ?? frame, of: node)
    var moves: [PortMove] = []
    reveal(target, of: node, keeping: [], into: &moves)
    let shows = !moves.contains { $0.offset != $0.drawn }
    let whole = Self.viewRevealedWhole(around: node)
    let beside = whole.map { $0.frame.size.rows - frame.size.rows } ?? 0
    if let last = lastReveal, last.identity == node.identity {
      if given != last.rect {
        let tookInput = focusTookInput
        focusTookInput = false
        if turnedWheel {
          moves.removeAll()
        } else if !tookInput {
          moves.removeAll()
          reveal(
            target, of: node, keeping: Self.movedPorts(of: node, since: last),
            into: &moves)
        }
      } else if last.showed, !shows {
        moves.removeAll()
        reveal(
          target, of: node, keeping: Self.movedPorts(of: node, since: last), into: &moves)
      } else {
        moves.removeAll()
      }
      if let whole, beside > last.beside, last.showed, !turnedWheel {
        let kept = Self.portsMovedSince(last, around: node)
        // What grew under the view comes after the whole, so a port too small for both
        // shows it rather than the whole's first row, and the view comes last.
        let below = Rect(
          column: frame.origin.column, row: frame.origin.row,
          columns: frame.size.columns,
          rows: whole.frame.maxRow - frame.origin.row)
        reveal(
          Self.seeable(whole.frame, of: whole), of: whole, keeping: kept, into: &moves)
        reveal(Self.seeable(below, of: whole), of: whole, keeping: kept, into: &moves)
        reveal(Self.seeable(frame, of: node), of: node, keeping: kept, into: &moves)
        reveal(target, of: node, keeping: kept, into: &moves)
      }
    } else {
      focusTookInput = false
      if part == .pressed || part == .shown && rect == nil {
        moves.removeAll()
      } else if rect != nil || whole != nil || part != nil {
        moves.removeAll()
        // Each rectangle moves the ports only as far as it needs from where the one before
        // left them, so what comes later wins when a port cannot show both.
        if let whole {
          let seen = Self.seeable(whole.frame, of: whole)
          reveal(seen, of: whole, keeping: [], into: &moves)
          // A view taller than its port shows its first row, where its label is.
          let top = Rect(
            origin: seen.origin, size: TerminalSize(columns: seen.size.columns, rows: 1))
          reveal(top, of: whole, keeping: [], into: &moves)
        }
        // A view taller than a port that holds it is brought in by the part it names alone,
        // so what is above it stays while that part shows.
        if rect == nil || !Self.isTallerThanAPort(node) {
          reveal(Self.seeable(frame, of: node), of: node, keeping: [], into: &moves)
          if let end = part.flatMap({ Self.end(of: frame, $0) }) {
            reveal(end, of: node, keeping: [], into: &moves)
          }
        }
        reveal(target, of: node, keeping: [], into: &moves)
      }
    }
    if isHeld {
      moves.removeAll()
      focusTookInput = false
    }
    lastReveal = RevealRecord(
      identity: node.identity, rect: given, showed: shows, beside: beside,
      offsets: Self.portOffsets(of: node, after: moves))
    return move(moves)
  }

  /// Works out, into `moves`, the moves of the scroll ports that hold `node` which bring
  /// `rect`, in the coordinates of the screen, into sight after the moves already there:
  /// innermost first, each port the least distance that shows the part of `rect` it holds
  /// in the part of its viewport that can be seen, by it or by scrolling a port above it;
  /// on an axis where that part of `rect` covers that part of the viewport the port stays,
  /// and where it is larger without covering it the port goes to its first row or column. A
  /// port whose node is in `kept` stays where it is.
  private func reveal(
    _ rect: Rect, of node: RuntimeNode, keeping kept: Set<ObjectIdentifier>,
    into moves: inout [PortMove]
  ) {
    var rect = rect.offset(by: Self.shift(of: node, by: moves))
    var ancestor = node.parent
    while let portNode = ancestor {
      ancestor = portNode.parent
      guard portNode.holdsScrollPort,
        let port = (portNode.view as? any _ScrollPortView)?.port
      else {
        continue
      }
      guard
        let seen = Rect(origin: portNode.frame.origin, size: port.viewportSize)
          .intersection(portNode.roomUnderScrollPorts)
      else {
        return
      }
      let viewport = seen.offset(by: Self.shift(of: portNode, by: moves))
      let index = moves.firstIndex { $0.node === portNode }
      let current = index.map { moves[$0].offset } ?? port.offset
      var wanted = current
      if !kept.contains(ObjectIdentifier(portNode)) {
        wanted = port.held(
          TerminalPosition(
            column: current.column
              + Self.revealDistance(of: rect.columnRange, in: viewport.columnRange),
            row: current.row
              + Self.revealDistance(of: rect.rowRange, in: viewport.rowRange)))
      }
      if let index {
        moves[index].offset = wanted
      } else if wanted != current {
        moves.append(PortMove(node: portNode, drawn: port.offset, offset: wanted))
      }
      let moved = rect.offset(
        by: TerminalPosition(
          column: current.column - wanted.column, row: current.row - wanted.row))
      guard let shown = moved.intersection(viewport) else {
        return
      }
      rect = shown
    }
  }

  /// Moves each scroll port `moves` names, marking it as not moved by the user, and
  /// answers whether one moved through the program's binding, where its view keeps its
  /// offset.
  private func move(_ moves: [PortMove]) -> Bool {
    var movedProgram = false
    for move in moves where move.offset != move.drawn {
      guard let scroller = move.node.view as? any _ScrollPortView else {
        continue
      }
      let kept = move.node.scrollOffset
      guard scroller.scroll(to: move.offset) == .handled else {
        continue
      }
      move.node.isScrolledByUser = false
      if move.node.scrollOffset == kept {
        movedProgram = true
      }
    }
    return movedProgram
  }
}

extension ScrollSettler {
  /// The offset each scroll port that holds `node` is to draw once `moves` are made, by
  /// the port's node.
  private static func portOffsets(
    of node: RuntimeNode, after moves: [PortMove]
  ) -> [ObjectIdentifier: TerminalPosition] {
    var offsets: [ObjectIdentifier: TerminalPosition] = [:]
    var ancestor = node.parent
    while let portNode = ancestor {
      ancestor = portNode.parent
      guard portNode.holdsScrollPort,
        let port = (portNode.view as? any _ScrollPortView)?.port
      else {
        continue
      }
      offsets[ObjectIdentifier(portNode)] =
        moves.first { $0.node === portNode }?.offset ?? port.offset
    }
    return offsets
  }

  /// The nodes of the scroll ports that hold `node` and that the user moved last, or that
  /// moved since `record`.
  private static func movedPorts(
    of node: RuntimeNode, since record: RevealRecord
  ) -> Set<ObjectIdentifier> {
    var moved = portsMovedSince(record, around: node)
    var ancestor = node.parent
    while let portNode = ancestor {
      ancestor = portNode.parent
      if portNode.holdsScrollPort, portNode.isScrolledByUser {
        moved.insert(ObjectIdentifier(portNode))
      }
    }
    return moved
  }

  /// The nodes of the scroll ports that hold `node` and drew another offset than the one
  /// `record` left them to draw: the user or the program moved them since. A port that
  /// follows the last row of its content counts as moved: as many rows dropped above as
  /// came in below move the content under the same offset.
  private static func portsMovedSince(
    _ record: RevealRecord, around node: RuntimeNode
  ) -> Set<ObjectIdentifier> {
    var moved: Set<ObjectIdentifier> = []
    var ancestor = node.parent
    while let portNode = ancestor {
      ancestor = portNode.parent
      guard portNode.holdsScrollPort,
        let port = (portNode.view as? any _ScrollPortView)?.port
      else {
        continue
      }
      let key = ObjectIdentifier(portNode)
      if let offset = record.offsets[key],
        offset != port.offset || port.anchor?.isFollowing == true
      {
        moved.insert(key)
      }
    }
    return moved
  }

  /// How far the content moves on screen, from where the last layout drew it, at `node`
  /// once the scroll ports above it make `moves`.
  private static func shift(of node: RuntimeNode, by moves: [PortMove])
    -> TerminalPosition
  {
    var column = 0
    var row = 0
    var ancestor = node.parent
    while let above = ancestor, !moves.isEmpty {
      if let move = moves.first(where: { $0.node === above }) {
        column += move.drawn.column - move.offset.column
        row += move.drawn.row - move.offset.row
      }
      ancestor = above.parent
    }
    return TerminalPosition(column: column, row: row)
  }

  /// The nearest ``_RevealsWhole`` view that holds `node`.
  private static func viewRevealedWhole(around node: RuntimeNode) -> RuntimeNode? {
    var ancestor = node.parent
    while let current = ancestor, !(current.view is any _RevealsWhole) {
      ancestor = current.parent
    }
    return ancestor
  }

  /// Whether a scroll port that holds `node` shows fewer rows than `node` has.
  private static func isTallerThanAPort(_ node: RuntimeNode) -> Bool {
    var ancestor = node.parent
    while let portNode = ancestor {
      ancestor = portNode.parent
      if portNode.holdsScrollPort,
        let port = (portNode.view as? any _ScrollPortView)?.port,
        node.frame.size.rows > port.viewportSize.rows
      {
        return true
      }
    }
    return false
  }

  /// The last row of `frame`, or its last column; `nil` when `part` is neither.
  private static func end(of frame: Rect, _ part: RevealedPart) -> Rect? {
    switch part {
    case .lastColumn:
      Rect(
        column: max(frame.maxColumn - 1, frame.origin.column), row: frame.origin.row,
        columns: min(frame.size.columns, 1), rows: frame.size.rows)
    case .lastRow:
      Rect(
        column: frame.origin.column, row: max(frame.maxRow - 1, frame.origin.row),
        columns: frame.size.columns, rows: min(frame.size.rows, 1))
    case .shown, .pressed:
      nil
    }
  }

  /// The part of `rect` that can be seen at `node`, by it or by scrolling a port above
  /// it, or all of `rect` when none can. What a frame or the screen cuts off no scroll
  /// shows, so it is not what is brought into sight.
  private static func seeable(_ rect: Rect, of node: RuntimeNode) -> Rect {
    rect.intersection(node.roomUnderScrollPorts) ?? rect
  }

  /// How far a port's offset moves on one axis so that `span` shows in `viewport`: not at
  /// all when it covers the viewport already, to the span's start when it is larger than
  /// the viewport or starts before it, and else the least distance that shows its end.
  private static func revealDistance(of span: Range<Int>, in viewport: Range<Int>) -> Int
  {
    if span.lowerBound <= viewport.lowerBound, span.upperBound >= viewport.upperBound {
      return 0
    }
    if span.count > viewport.count || span.lowerBound < viewport.lowerBound {
      return span.lowerBound - viewport.lowerBound
    }
    return max(span.upperBound - viewport.upperBound, 0)
  }
}

// MARK: - Reporting ports

extension ScrollSettler {
  /// Starts a walk over the input targets, which notes the ports to report again.
  func beginCollection() {
    unreportedPorts.removeAll(keepingCapacity: true)
    observedObservers.removeAll(keepingCapacity: true)
  }

  /// Gives `node`, which holds a scroll port, to each observer above it that has no scroll
  /// view yet in this walk, up to the next node out that holds a scroll port, and records
  /// the port to be reported after the walk to each whose last port differs.
  func collect(port node: RuntimeNode) {
    guard let port = (node.view as? any _ScrollPortView)?.port else {
      return
    }
    var ancestor = node.parent
    while let current = ancestor, !current.holdsScrollPort {
      if let observer = current.view as? any _ScrollPortObserver, observer.observesPorts,
        observedObservers.insert(ObjectIdentifier(current)).inserted,
        port != current.reportedScrollPort
      {
        unreportedPorts.append((current, port))
      }
      ancestor = current.parent
    }
  }

  /// Gives each observer the port the last walk found unreported, and answers whether the
  /// program ran anything for one.
  ///
  /// Every view is laid out and none is measured or drawn while the program runs.
  func reportPorts() -> Bool {
    guard !unreportedPorts.isEmpty else {
      return false
    }
    let reports = unreportedPorts
    unreportedPorts.removeAll(keepingCapacity: true)
    var programRan = false
    for (node, port) in reports {
      guard let observer = node.view as? any _ScrollPortObserver else {
        continue
      }
      let old = node.reportedScrollPort
      node.reportedScrollPort = port
      programRan = observer.observe(from: old, to: port) || programRan
    }
    return programRan
  }
}

extension Rect {
  /// This rectangle moved by `distance`.
  fileprivate func offset(by distance: TerminalPosition) -> Self {
    Rect(
      column: origin.column + distance.column, row: origin.row + distance.row,
      columns: size.columns, rows: size.rows)
  }
}
