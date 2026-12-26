#if canImport(CGhosttyVT)

  import CGhosttyVT
  import IssueReporting
  import Synchronization
  import TesseraTerminalCore
  import TesseraTerminalANSI

  extension VirtualTerminal {
    /// Creates a Ghostty-backed virtual terminal session.
    public static func ghostty(cols: Int, rows: Int) -> Self {
      do {
        let state = try GhosttyTerminalState(columns: cols, rows: rows)
        return Self(
          feed: { bytes in state.feed(bytes) },
          resize: { size in try state.resize(to: size) },
          text: { row in state.text(row: row) },
          cell: { row, column in state.cell(row: row, column: column) },
          cursor: { state.cursorPosition() },
          kittyImages: { state.kittyImages() },
          kittyPlacements: { state.kittyPlacements() },
          snapshot: { state.snapshot() }
        )
      } catch {
        reportIssue("Failed to create Ghostty virtual terminal: \(error)")
        return Self()
      }
    }
  }

  private final class GhosttyTerminalState: Sendable {
    // A `Mutex`, not an actor: `VirtualTerminal`'s closures are synchronous.
    private let handles: Mutex<GhosttyTerminalHandles>

    init(columns: Int, rows: Int) throws {
      guard columns > 0, rows > 0 else {
        throw VirtualTerminalError.invalidSize(cols: columns, rows: rows)
      }
      guard columns <= Int(UInt16.max), rows <= Int(UInt16.max) else {
        throw VirtualTerminalError.invalidSize(cols: columns, rows: rows)
      }

      var terminal: GhosttyTerminal?
      try check(
        ghostty_terminal_new(nil, &terminal, UInt16(columns), UInt16(rows)),
        "ghostty_terminal_new"
      )

      // Zero bytes disables scrollback; snapshots read the active screen only.
      var scrollbackMaxBytes = 0
      var kittyImageStorageLimit = UInt64(64 * 1_024 * 1_024)
      do {
        try check(
          ghostty_terminal_set(
            terminal,
            GHOSTTY_TERMINAL_OPT_SCROLLBACK_MAX_BYTES,
            &scrollbackMaxBytes
          ),
          "ghostty_terminal_set scrollback max bytes"
        )
        try check(
          ghostty_terminal_set(
            terminal,
            GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_STORAGE_LIMIT,
            &kittyImageStorageLimit
          ),
          "ghostty_terminal_set kitty image storage limit"
        )
        // Grapheme clustering (DEC mode 2027) is off in a new terminal. It is on here, as
        // the reset default too, so a ZWJ sequence, a regional-indicator pair, and a
        // variation-selector-16 sequence take the cells their width says, and a full reset
        // keeps it.
        var graphemeClustering = GhosttyTerminalModeConfig(
          mode: ghostty_mode_new(2_027, false),
          value: true
        )
        try check(
          ghostty_terminal_set(
            terminal,
            GHOSTTY_TERMINAL_OPT_MODE_DEFAULT,
            &graphemeClustering
          ),
          "ghostty_terminal_set grapheme clustering default"
        )
      } catch {
        ghostty_terminal_free(terminal)
        throw error
      }

      var renderState: GhosttyRenderState?
      do {
        try check(ghostty_render_state_new(nil, &renderState), "ghostty_render_state_new")
      } catch {
        ghostty_terminal_free(terminal)
        throw error
      }

      var rowIterator: GhosttyRenderStateRowIterator?
      do {
        try check(
          ghostty_render_state_row_iterator_new(nil, &rowIterator),
          "ghostty_render_state_row_iterator_new"
        )
      } catch {
        ghostty_render_state_free(renderState)
        ghostty_terminal_free(terminal)
        throw error
      }

      var rowCells: GhosttyRenderStateRowCells?
      do {
        try check(
          ghostty_render_state_row_cells_new(nil, &rowCells),
          "ghostty_render_state_row_cells_new"
        )
      } catch {
        ghostty_render_state_row_iterator_free(rowIterator)
        ghostty_render_state_free(renderState)
        ghostty_terminal_free(terminal)
        throw error
      }

      self.handles = Mutex(
        GhosttyTerminalHandles(
          columns: columns,
          rows: rows,
          terminalAddress: try address(terminal, "ghostty_terminal_new"),
          renderStateAddress: try address(renderState, "ghostty_render_state_new"),
          rowIteratorAddress: try address(
            rowIterator,
            "ghostty_render_state_row_iterator_new"
          ),
          rowCellsAddress: try address(rowCells, "ghostty_render_state_row_cells_new")
        )
      )
    }

    func feed(_ bytes: [UInt8]) {
      self.handles.withLock { handles in
        bytes.withUnsafeBufferPointer { buffer in
          ghostty_terminal_vt_write(
            handles.terminal,
            buffer.baseAddress,
            buffer.count
          )
        }
      }
    }

    func resize(to size: TerminalSize) throws {
      guard size.columns > 0, size.rows > 0,
        size.columns <= Int(UInt16.max), size.rows <= Int(UInt16.max)
      else {
        throw VirtualTerminalError.invalidSize(cols: size.columns, rows: size.rows)
      }

      try self.handles.withLock { handles in
        try handles.resize(columns: size.columns, rows: size.rows)
      }
    }

    func text(row: Int) -> String {
      self.handles.withLock { handles in
        guard let cells = handles.cells(row: row) else {
          return ""
        }
        var text = ""
        while ghostty_render_state_row_cells_next(cells) {
          text.append(handles.currentCellCharacter())
        }
        return text
      }
    }

    func cell(row: Int, column: Int) -> RenderedCell {
      self.handles.withLock { handles in
        guard let cells = handles.cells(row: row), column >= 0 else {
          return .blank
        }
        let result = ghostty_render_state_row_cells_select(cells, UInt16(column))
        guard result == GHOSTTY_SUCCESS else {
          return .blank
        }
        return handles.currentRenderedCell(row: row, column: column)
      }
    }

    func cursorPosition() -> TerminalPosition {
      self.handles.withLock { handles in
        handles.cursorPosition()
      }
    }

    func kittyImages() -> [RenderedKittyImage] {
      self.handles.withLock { handles in
        handles.kittyImages()
      }
    }

    func kittyPlacements() -> [RenderedKittyPlacement] {
      self.handles.withLock { handles in
        handles.kittyPlacements()
      }
    }

    func snapshot() -> ScreenSnapshot {
      self.handles.withLock { handles in
        handles.updateRenderState()
        var rows: [[RenderedCell]] = []
        rows.reserveCapacity(handles.rows)
        handles.resetRowIterator()
        for _ in 0..<handles.rows {
          guard ghostty_render_state_row_iterator_next(handles.rowIterator) else {
            break
          }
          guard let rowCells = handles.currentRowCells() else {
            rows.append([])
            continue
          }
          var row: [RenderedCell] = []
          row.reserveCapacity(handles.columns)
          while ghostty_render_state_row_cells_next(rowCells) {
            row.append(handles.currentRenderedCell(row: rows.count, column: row.count))
          }
          rows.append(row)
        }
        var snapshot = ScreenSnapshot(cells: rows, cursor: handles.cursorPosition())
        snapshot.isCursorVisible = handles.isCursorVisible()
        return snapshot
      }
    }

    deinit {
      self.handles.withLock { handles in
        ghostty_render_state_row_cells_free(handles.rowCells)
        ghostty_render_state_row_iterator_free(handles.rowIterator)
        ghostty_render_state_free(handles.renderState)
        ghostty_terminal_free(handles.terminal)
      }
    }
  }

  private struct GhosttyTerminalHandles: Sendable {
    var columns: Int
    var rows: Int
    private var terminalAddress: UInt
    private var renderStateAddress: UInt
    private var rowIteratorAddress: UInt
    private var rowCellsAddress: UInt

    var terminal: GhosttyTerminal? { GhosttyTerminal(bitPattern: self.terminalAddress) }
    var renderState: GhosttyRenderState? {
      GhosttyRenderState(bitPattern: self.renderStateAddress)
    }
    var rowIterator: GhosttyRenderStateRowIterator? {
      GhosttyRenderStateRowIterator(bitPattern: self.rowIteratorAddress)
    }
    var rowCells: GhosttyRenderStateRowCells? {
      GhosttyRenderStateRowCells(bitPattern: self.rowCellsAddress)
    }

    init(
      columns: Int,
      rows: Int,
      terminalAddress: UInt,
      renderStateAddress: UInt,
      rowIteratorAddress: UInt,
      rowCellsAddress: UInt
    ) {
      self.columns = columns
      self.rows = rows
      self.terminalAddress = terminalAddress
      self.renderStateAddress = renderStateAddress
      self.rowIteratorAddress = rowIteratorAddress
      self.rowCellsAddress = rowCellsAddress
    }

    mutating func updateRenderState() {
      report(
        ghostty_render_state_update(self.renderState, self.terminal),
        "ghostty_render_state_update"
      )
    }

    mutating func resize(columns: Int, rows: Int) throws {
      try check(
        ghostty_terminal_resize(
          self.terminal,
          UInt16(columns),
          UInt16(rows),
          0,
          0
        ),
        "ghostty_terminal_resize"
      )
      self.columns = columns
      self.rows = rows
    }

    mutating func resetRowIterator() {
      self.updateRenderState()
      var iterator: GhosttyRenderStateRowIterator? = self.rowIterator
      withUnsafeMutablePointer(to: &iterator) { pointer in
        self.getRenderStateData(
          GHOSTTY_RENDER_STATE_DATA_ROW_ITERATOR,
          out: pointer,
          "ghostty_render_state_get row iterator"
        )
      }
      if let iterator {
        self.rowIteratorAddress = UInt(bitPattern: iterator)
      }
    }

    mutating func cells(row: Int) -> GhosttyRenderStateRowCells? {
      guard row >= 0, row < self.rows else {
        return nil
      }
      self.resetRowIterator()
      for _ in 0...row {
        guard ghostty_render_state_row_iterator_next(self.rowIterator) else {
          return nil
        }
      }
      return self.currentRowCells()
    }

    mutating func currentRowCells() -> GhosttyRenderStateRowCells? {
      var cells: GhosttyRenderStateRowCells? = self.rowCells
      withUnsafeMutablePointer(to: &cells) { pointer in
        self.getRowData(
          GHOSTTY_RENDER_STATE_ROW_DATA_CELLS,
          out: pointer,
          "ghostty_render_state_row_get cells"
        )
      }
      if let cells {
        self.rowCellsAddress = UInt(bitPattern: cells)
      }
      return cells
    }

    mutating func cursorPosition() -> TerminalPosition {
      self.updateRenderState()
      var column: UInt16 = 0
      var row: UInt16 = 0
      withUnsafeMutablePointer(to: &column) { pointer in
        self.getRenderStateData(
          GHOSTTY_RENDER_STATE_DATA_CURSOR_VIEWPORT_X,
          out: pointer,
          "ghostty_render_state_get cursor x"
        )
      }
      withUnsafeMutablePointer(to: &row) { pointer in
        self.getRenderStateData(
          GHOSTTY_RENDER_STATE_DATA_CURSOR_VIEWPORT_Y,
          out: pointer,
          "ghostty_render_state_get cursor y"
        )
      }
      return TerminalPosition(column: Int(column), row: Int(row))
    }

    /// Whether the cursor is shown, as of the last update of the render state.
    func isCursorVisible() -> Bool {
      var isVisible = false
      withUnsafeMutablePointer(to: &isVisible) { pointer in
        self.getRenderStateData(
          GHOSTTY_RENDER_STATE_DATA_CURSOR_VISIBLE,
          out: pointer,
          "ghostty_render_state_get cursor visible"
        )
      }
      return isVisible
    }

    mutating func kittyImages() -> [RenderedKittyImage] {
      var imagesByID: [UInt32: RenderedKittyImage] = [:]
      for placement in self.kittyPlacements() {
        if let image = self.kittyImage(id: placement.imageID) {
          imagesByID[placement.imageID] = image
        }
      }
      return imagesByID.keys.sorted().compactMap { imagesByID[$0] }
    }

    mutating func kittyPlacements() -> [RenderedKittyPlacement] {
      guard let graphics = self.kittyGraphics(),
        let iterator = self.kittyPlacementIterator(graphics: graphics)
      else {
        return []
      }
      defer { ghostty_kitty_graphics_placement_iterator_free(iterator) }

      var placements: [RenderedKittyPlacement] = []
      while ghostty_kitty_graphics_placement_next(iterator) {
        let imageID = self.placementUInt32(
          iterator: iterator,
          data: GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_IMAGE_ID,
          operation: "ghostty_kitty_graphics_placement_get image id"
        )
        let placementID = self.placementUInt32(
          iterator: iterator,
          data: GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_PLACEMENT_ID,
          operation: "ghostty_kitty_graphics_placement_get placement id"
        )
        let columns = self.placementUInt32(
          iterator: iterator,
          data: GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_COLUMNS,
          operation: "ghostty_kitty_graphics_placement_get columns"
        )
        let rows = self.placementUInt32(
          iterator: iterator,
          data: GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_ROWS,
          operation: "ghostty_kitty_graphics_placement_get rows"
        )
        let zIndex = self.placementInt32(
          iterator: iterator,
          data: GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_Z,
          operation: "ghostty_kitty_graphics_placement_get z"
        )
        guard let image = ghostty_kitty_graphics_image(graphics, imageID) else {
          continue
        }
        var selection = GhosttySelection(
          size: MemoryLayout<GhosttySelection>.size,
          start: emptyGridRef(),
          end: emptyGridRef(),
          rectangle: false
        )
        let rectResult = ghostty_kitty_graphics_placement_rect(
          iterator,
          image,
          self.terminal,
          &selection
        )
        guard rectResult == GHOSTTY_SUCCESS else {
          report(rectResult, "ghostty_kitty_graphics_placement_rect")
          continue
        }
        var placement = RenderedKittyPlacement(
          column: Int(min(selection.start.x, selection.end.x)),
          columns: Int(columns),
          imageID: imageID,
          placementID: placementID,
          row: Int(min(selection.start.y, selection.end.y)),
          rows: Int(rows),
          zIndex: zIndex
        )
        placement.source = self.placementSource(iterator: iterator)
        placements.append(placement)
      }
      return placements
    }

    /// The source rectangle a placement was given, which it has when a side is not 0.
    private func placementSource(
      iterator: GhosttyKittyGraphicsPlacementIterator
    ) -> KittyImageSource? {
      let sides = [
        GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_SOURCE_X,
        GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_SOURCE_Y,
        GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_SOURCE_WIDTH,
        GHOSTTY_KITTY_GRAPHICS_PLACEMENT_DATA_SOURCE_HEIGHT,
      ].map {
        Int(
          self.placementUInt32(
            iterator: iterator, data: $0,
            operation: "ghostty_kitty_graphics_placement_get source"))
      }
      guard sides != [0, 0, 0, 0] else {
        return nil
      }
      return KittyImageSource(x: sides[0], y: sides[1], width: sides[2], height: sides[3])
    }

    mutating func kittyGraphics() -> GhosttyKittyGraphics? {
      var graphics: GhosttyKittyGraphics?
      let result = withUnsafeMutablePointer(to: &graphics) { pointer in
        ghostty_terminal_get(
          self.terminal,
          GHOSTTY_TERMINAL_DATA_KITTY_GRAPHICS,
          pointer
        )
      }
      guard result == GHOSTTY_SUCCESS else {
        report(result, "ghostty_terminal_get kitty graphics")
        return nil
      }
      return graphics
    }

    mutating func kittyPlacementIterator(
      graphics: GhosttyKittyGraphics
    ) -> GhosttyKittyGraphicsPlacementIterator? {
      var iterator: GhosttyKittyGraphicsPlacementIterator?
      let newResult = ghostty_kitty_graphics_placement_iterator_new(nil, &iterator)
      guard newResult == GHOSTTY_SUCCESS else {
        report(newResult, "ghostty_kitty_graphics_placement_iterator_new")
        return nil
      }
      let getResult = withUnsafeMutablePointer(to: &iterator) { pointer in
        ghostty_kitty_graphics_get(
          graphics,
          GHOSTTY_KITTY_GRAPHICS_DATA_PLACEMENT_ITERATOR,
          pointer
        )
      }
      guard getResult == GHOSTTY_SUCCESS else {
        report(getResult, "ghostty_kitty_graphics_get placement iterator")
        if let iterator {
          ghostty_kitty_graphics_placement_iterator_free(iterator)
        }
        return nil
      }
      return iterator
    }

    mutating func kittyImage(id: UInt32) -> RenderedKittyImage? {
      guard let graphics = self.kittyGraphics(),
        let image = ghostty_kitty_graphics_image(graphics, id)
      else {
        return nil
      }

      var imageID = UInt32(0)
      var width = UInt32(0)
      var height = UInt32(0)
      var format = GHOSTTY_KITTY_IMAGE_FORMAT_RGB
      withUnsafeMutablePointer(to: &imageID) { pointer in
        self.getKittyImageData(
          image,
          GHOSTTY_KITTY_IMAGE_DATA_ID,
          out: pointer,
          "ghostty_kitty_graphics_image_get id"
        )
      }
      withUnsafeMutablePointer(to: &width) { pointer in
        self.getKittyImageData(
          image,
          GHOSTTY_KITTY_IMAGE_DATA_WIDTH,
          out: pointer,
          "ghostty_kitty_graphics_image_get width"
        )
      }
      withUnsafeMutablePointer(to: &height) { pointer in
        self.getKittyImageData(
          image,
          GHOSTTY_KITTY_IMAGE_DATA_HEIGHT,
          out: pointer,
          "ghostty_kitty_graphics_image_get height"
        )
      }
      withUnsafeMutablePointer(to: &format) { pointer in
        self.getKittyImageData(
          image,
          GHOSTTY_KITTY_IMAGE_DATA_FORMAT,
          out: pointer,
          "ghostty_kitty_graphics_image_get format"
        )
      }
      return RenderedKittyImage(
        format: RenderedKittyImageFormat(format),
        height: Int(height),
        id: imageID,
        width: Int(width)
      )
    }

    func placementUInt32(
      iterator: GhosttyKittyGraphicsPlacementIterator,
      data: GhosttyKittyGraphicsPlacementData,
      operation: String
    ) -> UInt32 {
      var value = UInt32(0)
      withUnsafeMutablePointer(to: &value) { pointer in
        report(ghostty_kitty_graphics_placement_get(iterator, data, pointer), operation)
      }
      return value
    }

    func placementInt32(
      iterator: GhosttyKittyGraphicsPlacementIterator,
      data: GhosttyKittyGraphicsPlacementData,
      operation: String
    ) -> Int32 {
      var value = Int32(0)
      withUnsafeMutablePointer(to: &value) { pointer in
        report(ghostty_kitty_graphics_placement_get(iterator, data, pointer), operation)
      }
      return value
    }

    func getKittyImageData(
      _ image: GhosttyKittyGraphicsImage,
      _ data: GhosttyKittyGraphicsImageData,
      out: UnsafeMutableRawPointer,
      _ operation: String
    ) {
      report(ghostty_kitty_graphics_image_get(image, data, out), operation)
    }

    /// The render-state cell being read, which is at `row` and `column` of the viewport.
    func currentRenderedCell(row: Int, column: Int) -> RenderedCell {
      var style = GhosttyStyle(
        size: MemoryLayout<GhosttyStyle>.size,
        fg_color: GhosttyStyleColor(
          tag: GHOSTTY_STYLE_COLOR_NONE,
          value: GhosttyStyleColorValue()
        ),
        bg_color: GhosttyStyleColor(
          tag: GHOSTTY_STYLE_COLOR_NONE,
          value: GhosttyStyleColorValue()
        ),
        underline_color: GhosttyStyleColor(
          tag: GHOSTTY_STYLE_COLOR_NONE,
          value: GhosttyStyleColorValue()
        ),
        bold: false,
        italic: false,
        faint: false,
        blink: false,
        inverse: false,
        invisible: false,
        strikethrough: false,
        overline: false,
        underline: 0
      )
      withUnsafeMutablePointer(to: &style) { pointer in
        self.getCellData(
          GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_STYLE,
          out: pointer,
          "ghostty_render_state_row_cells_get style"
        )
      }
      return RenderedCell(
        character: self.currentCellCharacter(),
        foreground: RenderedColor(style.fg_color),
        background: RenderedColor(style.bg_color),
        bold: style.bold,
        dim: style.faint,
        italic: style.italic,
        reverse: style.inverse,
        strikethrough: style.strikethrough,
        underlineStyle: UnderlineStyle(
          GhosttySgrUnderline(rawValue: numericCast(style.underline))
        ),
        underlineColor: RenderedColor(style.underline_color),
        hyperlinkURI: self.currentHyperlinkURI(row: row, column: column)
      )
    }

    /// The render state says only whether a cell is linked, so the URI of a linked one is
    /// read from the terminal's grid at the same place.
    func currentHyperlinkURI(row: Int, column: Int) -> String? {
      var cell: GhosttyCell = 0
      withUnsafeMutablePointer(to: &cell) { pointer in
        self.getCellData(
          GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_RAW,
          out: pointer,
          "ghostty_render_state_row_cells_get raw cell"
        )
      }
      var hasHyperlink = false
      report(
        ghostty_cell_get(cell, GHOSTTY_CELL_DATA_HAS_HYPERLINK, &hasHyperlink),
        "ghostty_cell_get hyperlink"
      )
      guard hasHyperlink else {
        return nil
      }

      var gridRef = emptyGridRef()
      let point = GhosttyPoint(
        tag: GHOSTTY_POINT_TAG_VIEWPORT,
        value: GhosttyPointValue(
          coordinate: GhosttyPointCoordinate(x: UInt16(column), y: UInt32(row))
        )
      )
      report(
        ghostty_terminal_grid_ref(self.terminal, point, &gridRef),
        "ghostty_terminal_grid_ref"
      )
      // With no buffer, the call only says how many bytes the URI takes.
      var length = 0
      _ = ghostty_grid_ref_hyperlink_uri(&gridRef, nil, 0, &length)
      var bytes = [UInt8](repeating: 0, count: length)
      bytes.withUnsafeMutableBufferPointer { buffer in
        report(
          ghostty_grid_ref_hyperlink_uri(
            &gridRef, buffer.baseAddress, buffer.count, &length),
          "ghostty_grid_ref_hyperlink_uri"
        )
      }
      return String(validating: bytes, as: UTF8.self)
    }

    func currentCellCharacter() -> Character {
      var length: UInt32 = 0
      withUnsafeMutablePointer(to: &length) { pointer in
        self.getCellData(
          GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_GRAPHEMES_LEN,
          out: pointer,
          "ghostty_render_state_row_cells_get grapheme length"
        )
      }
      guard length > 0 else {
        return " "
      }
      var codepoints = Array(repeating: UInt32(0), count: Int(length))
      codepoints.withUnsafeMutableBufferPointer { buffer in
        report(
          ghostty_render_state_row_cells_get(
            self.rowCells,
            GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_GRAPHEMES_BUF,
            buffer.baseAddress
          ),
          "ghostty_render_state_row_cells_get grapheme buffer"
        )
      }
      let scalars = codepoints.compactMap(UnicodeScalar.init)
      guard !scalars.isEmpty else {
        return " "
      }
      return Character(String(String.UnicodeScalarView(scalars)))
    }

    func getRenderStateData(
      _ data: GhosttyRenderStateData,
      out: UnsafeMutableRawPointer,
      _ operation: String
    ) {
      report(ghostty_render_state_get(self.renderState, data, out), operation)
    }

    func getRowData(
      _ data: GhosttyRenderStateRowData,
      out: UnsafeMutableRawPointer,
      _ operation: String
    ) {
      report(ghostty_render_state_row_get(self.rowIterator, data, out), operation)
    }

    func getCellData(
      _ data: GhosttyRenderStateRowCellsData,
      out: UnsafeMutableRawPointer,
      _ operation: String
    ) {
      report(ghostty_render_state_row_cells_get(self.rowCells, data, out), operation)
    }
  }

  extension RenderedKittyImageFormat {
    init(_ format: GhosttyKittyImageFormat) {
      switch format {
      case GHOSTTY_KITTY_IMAGE_FORMAT_GRAY:
        self = .gray
      case GHOSTTY_KITTY_IMAGE_FORMAT_GRAY_ALPHA:
        self = .grayAlpha
      case GHOSTTY_KITTY_IMAGE_FORMAT_PNG:
        self = .png
      case GHOSTTY_KITTY_IMAGE_FORMAT_RGB:
        self = .rgb
      case GHOSTTY_KITTY_IMAGE_FORMAT_RGBA:
        self = .rgba
      default:
        self = .unknown
      }
    }
  }

  extension RenderedColor {
    init(_ color: GhosttyStyleColor) {
      switch color.tag {
      case GHOSTTY_STYLE_COLOR_PALETTE:
        self = .indexed(color.value.palette)
      case GHOSTTY_STYLE_COLOR_RGB:
        self = .rgb(color.value.rgb.r, color.value.rgb.g, color.value.rgb.b)
      default:
        self = .default
      }
    }
  }

  extension UnderlineStyle {
    init(_ ghosttyUnderline: GhosttySgrUnderline) {
      switch ghosttyUnderline {
      case GHOSTTY_SGR_UNDERLINE_SINGLE:
        self = .single
      case GHOSTTY_SGR_UNDERLINE_DOUBLE:
        self = .double
      case GHOSTTY_SGR_UNDERLINE_CURLY:
        self = .curly
      case GHOSTTY_SGR_UNDERLINE_DOTTED:
        self = .dotted
      case GHOSTTY_SGR_UNDERLINE_DASHED:
        self = .dashed
      case GHOSTTY_SGR_UNDERLINE_NONE:
        self = .none
      default:
        self = .none
      }
    }
  }

  private func emptyGridRef() -> GhosttyGridRef {
    GhosttyGridRef(
      size: MemoryLayout<GhosttyGridRef>.size,
      node: nil,
      x: 0,
      y: 0
    )
  }

  private func check(_ result: GhosttyResult, _ operation: String) throws {
    guard result == GHOSTTY_SUCCESS else {
      throw VirtualTerminalError.ghostty(operation: operation, result: result)
    }
  }

  private func report(_ result: GhosttyResult, _ operation: String) {
    guard result == GHOSTTY_SUCCESS else {
      reportIssue("\(operation) failed with Ghostty result \(result)")
      return
    }
  }

  private func address(_ pointer: OpaquePointer?, _ operation: String) throws -> UInt {
    guard let pointer else {
      throw VirtualTerminalError.ghostty(
        operation: operation,
        result: GHOSTTY_INVALID_VALUE
      )
    }
    return UInt(bitPattern: pointer)
  }

#endif
