@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A picture of the program's own pixels, drawn in the cells it is given.
///
/// ```swift
/// Image(harbour, label: "Gull Quay at high tide")
///   .frame(maxHeight: 8)
/// ```
///
/// The program hands over the pixels as a ``Picture``; Tessera reads no image files. A
/// terminal that draws graphics gets the picture itself. Any other draws it in half blocks,
/// so that a cell holds two pixels, one above the other. Without colour there is no picture
/// to draw, and a box of the same size holds the label.
///
/// The picture keeps its shape and fills the width it is offered, growing as well as
/// shrinking; `frame(maxWidth:maxHeight:)` bounds it. Only where no width is offered does it
/// take its natural size, a column for each pixel of its width and a row for each two of its
/// height.
public struct Image: InteractiveKind {
  package static var role: String { "image" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("blob", \.blob),
      KindProp("builtin", \.builtin),
      KindProp("alt", \.alt),
      KindProp("width", \.width),
      KindProp("height", \.height),
      KindProp("path", \.path),
    ]
  }

  private var picture: Picture?
  /// The blob id of the picture: the SHA-256 the surface's blob reply returns.
  @_spi(Kinds) public var blob: String?
  /// The picture the surface ships, drawn instead of a blob.
  @_spi(Kinds) public var builtin: BuiltinImage?
  /// What the picture shows, in words: read aloud, standing in while there is no image to
  /// show, and used to title the viewer.
  @_spi(Kinds) public var alt: String?
  /// The picture's natural width in pixels, where the decoded one is wrong or unknown.
  @_spi(Kinds) public var width: Int?
  /// The picture's natural height in pixels, where the decoded one is wrong or unknown.
  @_spi(Kinds) public var height: Int?
  /// The file the zoom viewer may offer to open.
  @_spi(Kinds) public var path: String?

  private var clickAction: (() -> Void)?

  /// The views drawn over the picture.
  private let content: AnyView?

  package var pointerEvents: PointerInterest {
    clickAction == nil ? [] : .presses
  }

  public var body: some View {
    EnvironmentReader { environment in
      let picture = picture(in: environment)
      let size = size(of: picture)
      let drawn =
        environment.styleRoles.inputs.tier == .monochrome ? nil : picture
      // A slide that is the picture takes the slide's cells, as a card there does.
      let fillsSlide = environment.isCarouselSlide && environment._stackAxis == nil
      ImageLayout(size: size, fillsSlide: fillsSlide) {
        if let drawn, environment.drawsPictures {
          PlacedPicture(
            drawn.transmission, width: drawn.width, height: drawn.height,
            natural: size)
        } else {
          ImagePlate(pixels: drawn?.pixels, size: size)
        }
        ImageLabel(
          text: drawn == nil ? label(in: environment.wording) : nil,
          icon: size != nil && environment.charset != .ascii
            && environment.styleRoles.inputs.tier != .monochrome,
          isSized: size != nil || fillsSlide)
        VStack(alignment: .leading, spacing: 0) {
          Slot(content)
        }
      }
    }
    // A carousel draws no ring round a picture that is its slide.
    .layoutValue(key: CarouselSlideEdgeKey.self, value: .picture)
  }

  /// The picture the blob id `blob` names, with `alt` as its accessible name, and
  /// `content` drawn over it.
  @_spi(Kinds) public init<Content: View>(
    blob: String, alt: String? = nil, @ViewBuilder content: () -> Content
  ) {
    self.blob = blob
    self.alt = alt
    self.content = AnyView(content())
  }

  /// The picture the surface ships, `builtin`, with `alt` as its accessible name, and
  /// `content` drawn over it.
  @_spi(Kinds) public init<Content: View>(
    builtin: BuiltinImage, alt: String? = nil, @ViewBuilder content: () -> Content
  ) {
    self.builtin = builtin
    self.alt = alt
    self.content = AnyView(content())
  }

  /// This image with its natural size in pixels, where the decoded size is wrong or
  /// unknown.
  @_spi(Kinds) public func naturalSize(width: Int? = nil, height: Int? = nil) -> Self {
    setting(\.width, width).setting(\.height, height)
  }

  /// This image with the file `path` the zoom viewer may offer to open.
  @_spi(Kinds) public func path(_ path: String?) -> Self {
    setting(\.path, path)
  }

  /// This image calling `action` when a reader clicks it.
  @_spi(Kinds) public func onClick(_ action: @escaping () -> Void) -> Self {
    setting(\.clickAction, action)
  }

  /// What the box says: the `alt`, else the file name, else the word for a picture.
  private func label(in wording: Wording) -> String {
    if let alt, !alt.isEmpty {
      return alt
    }
    let name = path?.split { $0 == "/" || $0 == "\\" }.last
    return name.map(String.init) ?? wording.image.unnamed
  }

  /// The picture the program has handed over under the blob's name.
  private func picture(in environment: EnvironmentValues) -> Picture? {
    picture ?? blob.flatMap { environment.pictures[$0] }
  }

  /// The size in pixels the box is fitted by: what the program states, else `picture`'s.
  private func size(of picture: Picture?) -> PictureSize? {
    let shape = picture.map { PictureSize(width: $0.width, height: $0.height) }
    return PictureSize(width: width, height: height, shape: shape)
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    // The columns and rows of the box that the picture does not cover are not part of it.
    if let size = size(of: picture(in: pointer.environment)) {
      let drawn = PictureFit(
        width: size.width, height: size.height,
        in: ProposedSize(width: pointer.size.columns, height: pointer.size.rows)
      ).drawn
      guard pointer.position.column < drawn.columns, pointer.position.row < drawn.rows
      else {
        return nil
      }
    }
    switch pointer.kind {
    case .press(.left):
      return ImageEvent.press
    case .release(.left), .release(nil):
      let isClick = pointer.pressEvent == ImageEvent.press && pointer.isOnPressedView
      return isClick ? ImageEvent.click : nil
    default:
      return nil
    }
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    guard let clickAction, [ImageEvent.click, ImageEvent.press].contains(event) else {
      return .ignored
    }
    if event == ImageEvent.click {
      clickAction()
    }
    return .handled
  }
}

extension Image {
  /// The picture `picture`.
  ///
  /// - Parameters:
  ///   - picture: The decoded pixels.
  ///   - label: What the picture shows, in words. It stands in the box of a picture that is
  ///     not drawn, so write what a reader who cannot see it should know.
  public init(_ picture: Picture, label: String) {
    content = nil
    alt = label
    self.picture = picture
  }

  /// The picture the blob id `blob` names, with `alt` as its accessible name.
  @_spi(Kinds) public init(blob: String, alt: String? = nil) {
    self.blob = blob
    self.alt = alt
    content = nil
  }

  /// The picture the surface ships, `builtin`, with `alt` as its accessible name.
  @_spi(Kinds) public init(builtin: BuiltinImage, alt: String? = nil) {
    self.builtin = builtin
    self.alt = alt
    content = nil
  }
}

/// The events a click on an image is made of.
private enum ImageEvent {
  static let click = DescribedEvent(name: "click")
  /// The press, which the image takes so that its release counts as a click.
  static let press = DescribedEvent(name: "press")
}

// MARK: - Layout

/// Gives the picture or its box the cells its shape takes, the content those from the
/// upper left corner on, and the box's label the rows the content leaves.
///
/// Its subviews are the picture or box, the label and the content.
private struct ImageLayout: Equatable, Layout {
  /// The size in pixels the box is fitted by; `nil` for a box whose size nothing states.
  var size: PictureSize?
  /// Whether a box of no stated size takes the cells proposed, as a carousel's slide
  /// does; else its label sizes it.
  var fillsSlide: Bool

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    if let size {
      let fit = PictureFit(width: size.width, height: size.height, in: proposal)
      return TerminalSize(
        columns: min(fit.drawn.columns, fit.reserved.columns),
        rows: min(fit.drawn.rows, fit.reserved.rows))
    }
    if fillsSlide, let columns = proposal.width, let rows = proposal.height {
      return TerminalSize(columns: columns, rows: rows)
    }
    return subviews[1].sizeThatFits(proposal)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let offered = ProposedSize(width: bounds.size.columns, height: bounds.size.rows)
    let drawn =
      size.map { PictureFit(width: $0.width, height: $0.height, in: offered).drawn }
      ?? bounds.size
    func place(_ index: Int, row: Int, columns: Int, rows: Int) {
      let rect = Rect(
        column: bounds.origin.column, row: bounds.origin.row + row, columns: columns,
        rows: rows)
      subviews[subviews.index(subviews.startIndex, offsetBy: index)].place(
        at: rect.origin, proposal: ProposedSize(width: columns, height: rows),
        clip: rect.intersection(bounds)
          ?? Rect(origin: bounds.origin, size: TerminalSize(columns: 0, rows: 0)))
    }
    let content = subviews[2].sizeThatFits(
      ProposedSize(width: bounds.size.columns, height: drawn.rows))
    let covered = min(content.rows, drawn.rows)
    place(0, row: 0, columns: drawn.columns, rows: drawn.rows)
    place(1, row: covered, columns: drawn.columns, rows: drawn.rows - covered)
    place(2, row: 0, columns: bounds.size.columns, rows: drawn.rows)
  }
}

// MARK: - Drawing

/// The picture in half blocks, or the box that stands in for it.
private struct ImagePlate: Equatable, LeafView {
  /// The pixels to draw; `nil` for the box.
  var pixels: PixelBuffer?
  var size: PictureSize?

  func makeState() -> ScaledPicture { ScaledPicture() }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout ScaledPicture, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion, state: inout ScaledPicture,
    environment: EnvironmentValues
  ) {
    let area = region.bounds.size
    if let pixels, let size {
      let fit = PictureFit(
        width: size.width, height: size.height,
        in: ProposedSize(width: area.columns, height: area.rows))
      PictureRaster(pixels, fit: fit)
        .draw(in: &region, charset: environment.charset, scaled: &state)
      return
    }
    // The box holds no picture, so none is kept.
    state = ScaledPicture()
    let line = String(
      repeating: environment.charset == .ascii ? "." : "░", count: area.columns)
    let style = environment.styleRoles[.border]
    for row in 0..<area.rows {
      region.write(line, at: TerminalPosition(column: 0, row: row), style: style)
    }
  }
}

/// The name on the box: each line in the middle of its row, the lines in the middle of the
/// rows it has.
private struct ImageLabel: Equatable, LeafView {
  /// `nil` where a picture is drawn.
  var text: String?
  /// Whether the `image` icon leads the label.
  var icon: Bool
  /// Whether the box has a size of its own. The label of one that does keeps to three
  /// quarters of it, and the rows past the box are cut; one that does not is as large as
  /// the label.
  var isSized: Bool

  /// The label as written in `environment`.
  private func words(in environment: EnvironmentValues) -> String {
    let text = text?.withoutPrivateUse(in: environment.charset) ?? ""
    guard icon else {
      return text
    }
    return IconName.image.glyph(in: environment.charset).beforeLabel + text
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    // The label of a box with a size of its own has all the rows it is given.
    if isSized {
      return TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
    }
    let words = words(in: environment)
    let columns = max(min(proposal.width ?? .max, cellWidth(of: words) + 2), 0)
    let lines = CalendarText.wrap(words, width: columns - 2).count
    return TerminalSize(columns: columns, rows: min(proposal.height ?? lines, lines))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let area = region.bounds.size
    // One cell of the box shows at each side.
    let room = area.columns - 2
    guard text != nil, room > 0, area.rows > 0 else {
      return
    }
    let width = isSized ? min(max(area.columns * 3 / 4, 1), room) : room
    var lines = CalendarText.wrap(words(in: environment), width: width)
    if lines.count > area.rows {
      let mark = environment.charset == .ascii ? "..." : "…"
      lines[area.rows - 1] = CellText.cut(
        lines[(area.rows - 1)...].joined(separator: " "), to: width, mark: mark)
      lines.removeSubrange(area.rows...)
    }
    let top = (area.rows - lines.count) / 2
    let style = environment.styleRoles[.secondary]
    for (row, line) in lines.enumerated() {
      var column = (area.columns - cellWidth(of: line)) / 2
      // The blanks between words keep the default style, as blanks elsewhere do.
      for (index, word) in line.split(separator: " ", omittingEmptySubsequences: false)
        .enumerated()
      {
        if index > 0 {
          region.write(" ", at: TerminalPosition(column: column, row: top + row))
          column += 1
        }
        let word = String(word)
        region.write(
          word, at: TerminalPosition(column: column, row: top + row), style: style)
        column += cellWidth(of: word)
      }
    }
  }
}
