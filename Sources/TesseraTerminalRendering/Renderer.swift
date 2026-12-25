import Foundation
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Encodes damage-tracked terminal buffer frames.
package struct Renderer {
  private var currentStyle: Style?
  private var currentHyperlink: Hyperlink?
  private var eraseBeforeNextRepaint = false
  private var believedCursorPosition: TerminalPosition?
  /// The images sent since the last frame, which lost their placements with the old data.
  private var imagesSentAnew: Set<KittyImageID> = []
  private var sentImages: SentImages

  /// How often the pixels of two pictures have been compared to tell whether the terminal
  /// has one.
  package var imageComparisons: Int { sentImages.comparisons }

  /// - Parameter imageBudget: The bytes of pictures off the screen left in the terminal.
  package init(imageBudget: Int = 64 << 20) {
    sentImages = SentImages(budget: imageBudget)
  }

  package static func render(
    _ buffer: Buffer,
    colorCapability: ColorCapability = .truecolor,
    underlineRendering: UnderlineRenderingPolicy = .extended
  ) -> [UInt8] {
    render(
      previous: nil,
      current: buffer,
      colorCapability: colorCapability,
      underlineRendering: underlineRendering
    )
  }

  package static func render(
    previous: Buffer?,
    current: Buffer,
    colorCapability: ColorCapability = .truecolor,
    underlineRendering: UnderlineRenderingPolicy = .extended
  ) -> [UInt8] {
    var renderer = Self()
    var bytes: [UInt8] = []
    renderer.encodeFrame(
      previous: previous,
      current: current,
      wrapInSynchronizedOutput: false,
      colorCapability: colorCapability,
      underlineRendering: underlineRendering,
      renderHyperlinks: true,
      into: &bytes
    )
    return bytes
  }

  /// `images` with each placement numbered among those of its image: two pictures drawn
  /// under one id may be sent under two, and one picture under two.
  private static func numbered(_ images: [PlacedImage]) -> [PlacedImage] {
    var images = images
    for index in images.indices {
      let id = images[index].placement.id
      let number = images[..<index].count { $0.placement.id == id } + 1
      images[index].placement.placement = KittyPlacementID(rawValue: UInt32(number))
    }
    return images
  }

  package mutating func encodeFrame(
    previous: Buffer?,
    current: Buffer,
    wrapInSynchronizedOutput: Bool,
    colorCapability: ColorCapability,
    underlineRendering: UnderlineRenderingPolicy = .extended,
    renderHyperlinks: Bool = true,
    terminalClustersGraphemes: Bool = true,
    into bytes: inout [UInt8]
  ) {
    if wrapInSynchronizedOutput {
      ControlSequence.enterSynchronizedOutput.encode(into: &bytes)
    }

    // Whoever owns the terminal moves its cursor between frames, to a text field's caret
    // for one, so each frame places it anew.
    believedCursorPosition = nil

    let shouldErase =
      eraseBeforeNextRepaint || previous == nil || previous?.size != current.size
    if shouldErase {
      closeCurrentHyperlink(into: &bytes)
      ControlSequence.eraseInDisplay(.all).encode(into: &bytes)
      currentStyle = nil
      currentHyperlink = nil
      // The erase takes placements, and in some terminals the images' data with them, so
      // the pictures are sent anew; a terminal that kept the data is told to delete it.
      deleteImages(sentImages.removeAll(), into: &bytes)
    }

    let damagePrevious = shouldErase ? nil : previous
    for run in BufferDiff.damageRuns(previous: damagePrevious, current: current) {
      encode(
        run: run,
        from: current,
        colorCapability: colorCapability,
        underlineRendering: underlineRendering,
        renderHyperlinks: renderHyperlinks,
        terminalClustersGraphemes: terminalClustersGraphemes,
        into: &bytes
      )
    }
    encodePlacedImages(
      previous: damagePrevious?.placedImages ?? [], current: current.placedImages,
      into: &bytes)

    closeCurrentHyperlink(into: &bytes)
    ControlSequence.resetAttributes.encode(into: &bytes)
    currentStyle = Style()
    currentHyperlink = nil
    eraseBeforeNextRepaint = false

    if wrapInSynchronizedOutput {
      ControlSequence.exitSynchronizedOutput.encode(into: &bytes)
    }
  }

  package mutating func invalidate() {
    currentStyle = nil
    currentHyperlink = nil
    eraseBeforeNextRepaint = true
  }

  /// Has the next frame place the image `id` again wherever it shows it: a terminal drops
  /// the placements of an image when it is sent anew.
  package mutating func noteImageSent(_ id: KittyImageID) {
    imagesSentAnew.insert(id)
  }

  /// Forgets the pictures sent, for a terminal that has deleted its images: the next frame
  /// sends those it places again.
  package mutating func forgetImages() {
    _ = sentImages.removeAll()
  }

  /// Deletes the placements that are gone, sends the data of pictures the terminal does not
  /// have, places the images that are new, moved, or sent anew, and deletes the data of
  /// pictures long off the screen. The erase of a full repaint has deleted the placements.
  ///
  /// A placement that stays is not sent again: a terminal that has lost the image answers
  /// each one with an error, and the frame drawn for that answer would ask for the next.
  private mutating func encodePlacedImages(
    previous: [PlacedImage], current: [PlacedImage], into bytes: inout [UInt8]
  ) {
    defer { imagesSentAnew.removeAll() }
    sentImages.startFrame()
    let previous = Self.numbered(previous.map { sentImages.known($0) })
    let current = Self.numbered(
      current.map { placed in
        let (image, transmission) = sentImages.place(placed)
        if let transmission {
          ControlSequence.kittyGraphics(.transmit(transmission)).encode(into: &bytes)
          imagesSentAnew.insert(transmission.id)
        }
        return image
      })
    for image in previous {
      let placement = image.placement
      guard let id = placement.placement,
        !current.contains(where: {
          $0.placement.id == placement.id && $0.placement.placement == id
        })
      else {
        continue
      }
      ControlSequence.kittyGraphics(.delete(.placement(placement.id, id)))
        .encode(into: &bytes)
    }
    for image in current
    where imagesSentAnew.contains(image.placement.id) || !previous.contains(image) {
      ControlSequence.cursorPosition(image.position).encode(into: &bytes)
      ControlSequence.kittyGraphics(.place(image.placement)).encode(into: &bytes)
    }
    deleteImages(sentImages.expire(), into: &bytes)
  }

  private func deleteImages(_ ids: [KittyImageID], into bytes: inout [UInt8]) {
    for id in ids {
      ControlSequence.kittyGraphics(.delete(.image(id))).encode(into: &bytes)
    }
  }

  private mutating func encode(
    run: RowDamageRun,
    from buffer: Buffer,
    colorCapability: ColorCapability,
    underlineRendering: UnderlineRenderingPolicy,
    renderHyperlinks: Bool,
    terminalClustersGraphemes: Bool,
    into bytes: inout [UInt8]
  ) {
    let columnCount = buffer.size.columns
    var column = run.columns.lowerBound
    var end = run.columns.upperBound
    while column < end {
      let current = column
      column += 1
      let cell = buffer[run.row, current]
      guard cell.content != .continuation else {
        continue
      }
      if current >= run.columns.upperBound, cell.diffPolicy == .opaque || cell.isRaw {
        break
      }

      let position = TerminalPosition(column: current, row: run.row)
      if believedCursorPosition != position {
        ControlSequence.cursorPosition(position).encode(into: &bytes)
        believedCursorPosition = position
      }

      let hyperlink = renderHyperlinks ? cell.style.hyperlink : nil
      hyperlinkDelta(to: hyperlink, into: &bytes)
      sgrDelta(
        from: currentStyle,
        to: cell.style,
        colorCapability: colorCapability,
        underlineRendering: underlineRendering,
        into: &bytes
      )
      currentStyle = cell.style
      currentHyperlink = hyperlink

      switch cell.content {
      case .blank:
        ControlSequence.text(" ").encode(into: &bytes)
        believedCursorPosition = TerminalPosition(column: current + 1, row: run.row)
      case .continuation:
        break
      case .raw(let payload):
        ControlSequence.raw(payload).encode(into: &bytes)
        believedCursorPosition = TerminalPosition(
          column: current + cell.width, row: run.row)
      case .grapheme(let grapheme):
        let text = terminalText(for: grapheme)
        if terminalClustersGraphemes || text.unicodeScalars.count < 2 {
          ControlSequence.text(text).encode(into: &bytes)
          believedCursorPosition = TerminalPosition(
            column: current + cell.width, row: run.row)
          continue
        }
        // A terminal that does not cluster advances by the width of each code point, not of
        // the grapheme. A grapheme that would carry it past the right margin is drawn as
        // blanks, so the row neither wraps nor scrolls the screen. Any other is drawn over
        // blanks of its own cells, in case its first code point is narrower than the cells
        // the width table gives it, and the cells to its right that its code points can
        // reach are redrawn from the buffer whether they changed or not.
        let advance = unclusteredAdvance(of: text)
        let blanks = ControlSequence.text(String(repeating: " ", count: cell.width))
        blanks.encode(into: &bytes)
        if current + advance > columnCount {
          believedCursorPosition = TerminalPosition(
            column: current + cell.width, row: run.row)
          continue
        }
        ControlSequence.cursorPosition(position).encode(into: &bytes)
        ControlSequence.text(text).encode(into: &bytes)
        believedCursorPosition = nil
        end = max(end, min(current + max(advance, cell.width), columnCount))
      }
    }
  }

  private mutating func hyperlinkDelta(to target: Hyperlink?, into bytes: inout [UInt8]) {
    guard currentHyperlink != target else {
      return
    }
    closeCurrentHyperlink(into: &bytes)
    if let target {
      ControlSequence.openHyperlink(target).encode(into: &bytes)
    }
  }

  private mutating func closeCurrentHyperlink(into bytes: inout [UInt8]) {
    guard currentHyperlink != nil else {
      return
    }
    ControlSequence.closeHyperlink.encode(into: &bytes)
    currentHyperlink = nil
  }

  private func terminalText(for grapheme: String) -> String {
    guard grapheme.unicodeScalars.count > 1 else {
      return grapheme
    }

    return grapheme.precomposedStringWithCanonicalMapping
  }
}

/// The cells a terminal that does not cluster advances while drawing one grapheme: each
/// code point moves the cursor by its own width.
private func unclusteredAdvance(of text: String) -> Int {
  text.unicodeScalars.reduce(0) { total, scalar in
    total + terminalCellWidth(of: String(scalar))
  }
}

extension Cell {
  fileprivate var isRaw: Bool {
    if case .raw = content {
      return true
    }
    return false
  }
}
