import Tessera
@_spi(Kinds) import TesseraWidgets

// The Chrome page's states, with the sample data of the reference's `chrome` elements module
// and the Chrome previews of its preview catalogue. A section's `main`, `dock`, and `layer`
// nodes are drawn in that order from the top, as the regions of the surface hold them.

extension ChromePage {
  /// The states of the Chrome page's kinds.
  public static var states: [KindState] {
    [
      KindState("status", "default") { statusDefault() },
      KindState("status", "transparent") { statusTransparent() },

      KindState("seg", "tones") { segTones() },

      KindState("toast", "default") {
        toast("Saved", tone: .success, ttl: 2_000)
      },
      KindState("toast", "default-step-1") {
        toast("Sync stalled", sub: "disk full: /Users/dev/acme", tone: .error)
      },
      KindState("toast", "default-step-2") {
        toast("Build passed", tone: .info, ttl: 1_500)
      },
      KindState("toast", "default-step-3") {
        toast("Link copied", tone: .accent)
      },
      KindState("toast", "default-step-4") {
        toast("Sync queued", sub: "acme-api", tone: .warning)
      },

      KindState("overlay", "center") { overlayCenter() },
      KindState("overlay", "size") { overlaySize(.sm, "Small", "320 px wide") },
      KindState("overlay", "size-step-1") { overlaySize(.md, "Medium", "480 px wide") },
      KindState("overlay", "size-step-2") { overlaySize(.lg, "Large", "600 px wide") },
      KindState("overlay", "size-step-3") {
        overlaySize(.full, "Full", "a panel covering the layer")
      },
      KindState("overlay", "anchor") { overlayAnchorTop() },
      KindState("overlay", "anchor-step-1") { overlayAnchorBottom() },
      KindState("overlay", "anchor-step-2") { overlayAnchorAbove() },
      KindState("overlay", "anchor-step-3") { overlayAnchorBelow() },
      KindState("overlay", "anchor-step-4") { overlayAnchorCaret() },
      KindState("overlay", "sheet") { overlaySheetRight() },
      KindState("overlay", "sheet-step-1") { overlaySheetLeft() },
      KindState("overlay", "sheet-step-2") { overlaySheetBottom() },
      KindState("overlay", "sheet-step-3") { overlaySheetInset() },
      KindState("overlay", "sheet-step-4") { overlaySheetDrawer() },
      KindState("overlay", "preview-sheet") { overlayPreviewSheet() },
      KindState("overlay", "preview-in-place") { overlayPreviewInPlace() },
    ]
  }

  /// The Chrome states the kinds cannot show yet.
  public static var gaps: [KindGap] {
    [
      KindGap(
        "overlay", "preview-dialog",
        lacks: "a layer to place the dialog in: a state draws every node in place"
      )
    ]
  }
}

// MARK: - Status and seg

extension ChromePage {
  /// The section `status`: a strip of segments in the dock, in both groups, with priorities
  /// that say which drop first when the strip is narrow.
  @ViewBuilder
  private static func statusDefault() -> some View {
    Text("Deployments: api-gateway, billing, search")
    Status {
      Seg("main", icon: .branch, priority: 3)
      Seg(span("src/server.lua", .path), priority: 5)
        .frame(minWidth: .characters(12))
      Seg("ready", priority: 2)
        .tone(.success)
        .frame(minWidth: .fraction(0.3))
      Seg("2", icon: .warn, side: .right, priority: 4)
        .tone(.error)
      Seg("menu", side: .right, priority: 0)
      Seg("12:00", side: .right, priority: 1)
    }
  }

  /// The section `status transparent`: a strip with no fill and an accessible name.
  @ViewBuilder
  private static func statusTransparent() -> some View {
    Text("The strip shows the view behind it.")
    Status {
      Seg("main", icon: .branch, priority: 3)
      Seg("2", icon: .warn, side: .right, priority: 4)
        .tone(.error)
    }
    .transparent()
    .accessibilityLabel("Build status")
  }

  /// The section `seg tones`: a segment on its own, and one of each tone in a strip.
  @ViewBuilder
  private static func segTones() -> some View {
    Seg("outside a status", icon: .info)
      .tone(.muted)
    Status {
      Seg("neutral").tone(.neutral)
      Seg("accent").tone(.accent)
      Seg("info", icon: .info).tone(.info)
      Seg("success").tone(.success)
      Seg("warning", icon: .warn).tone(.warning)
      Seg("error", icon: .warn).tone(.error)
      Seg("pending", icon: .clock).tone(.pending)
      Seg("muted").tone(.muted)
      Seg("user").tone(.user)
    }
  }
}

// MARK: - Toast

extension ChromePage {
  /// The section `toast`, one frame per notice: a message with a tone, and a detail or a
  /// time limit where the frame sets one.
  @ViewBuilder
  private static func toast(
    _ text: String,
    sub: String? = nil,
    tone: Tone,
    ttl: Int? = nil
  ) -> some View {
    Toast(text, sub: sub)
      .ttl(ttl)
      .tone(tone)
  }
}

// MARK: - Overlay

extension ChromePage {
  /// The end control of an overlay's title row: a quiet small icon button named `Close`.
  private static func closeButton() -> some View {
    Button(icon: .x)
      .variant(.quiet)
      .controlSize(.sm)
      .help("Close")
  }

  /// The body text under the sections whose overlay floats over it.
  @ViewBuilder
  private static func anchorMain() -> some View {
    Text("Anchors place the card in turn.")
    Button("Target").variant(.quiet).id("target")
  }

  /// The dock of the section `overlay anchor`: an editor holding the start of a command.
  private static func anchorDock() -> some View {
    Editor("/re").id("draft")
  }

  /// The section `overlay center`: a modal confirmation dialog with an end control and a
  /// footer of buttons.
  @ViewBuilder
  private static func overlayCenter() -> some View {
    Text("Notes: 3 selected")
    Overlay(
      span("Remove 3 notes?", .strong),
      icon: .trash,
      meta: "in acme-api",
      anchor: .center,
      size: .sm
    ) {
      TesseraWidgets.Text(span("This can't be undone.", .muted))
    } end: {
      closeButton()
    } foot: {
      Row(spacing: .sm) {
        Button("Cancel").variant(.quiet).keyboardShortcut("esc")
        Button("Delete").variant(.danger).keyboardShortcut("enter")
      }
      .justify(.end)
    }
    .modal()
    .accessibilityLabel("Delete notes")
  }

  /// The section `overlay size`, one frame per size.
  @ViewBuilder
  private static func overlaySize(
    _ size: OverlaySize,
    _ head: String,
    _ body: String
  ) -> some View {
    Text("The overlay size changes in turn.")
    Overlay(head, size: size) {
      Text(body)
    }
  }

  /// The section `overlay anchor`, first frame: the card near the top of the layer.
  @ViewBuilder
  private static func overlayAnchorTop() -> some View {
    anchorMain()
    anchorDock()
    Overlay("Top", anchor: .top, size: .sm) {
      Text("24 px from the top")
    }
  }

  /// The section `overlay anchor`, second frame: the card near the bottom of the layer.
  @ViewBuilder
  private static func overlayAnchorBottom() -> some View {
    anchorMain()
    anchorDock()
    Overlay("Bottom", anchor: .bottom) {
      Text("12 px from the bottom")
    }
  }

  /// The section `overlay anchor`, third frame: the card above a node.
  @ViewBuilder
  private static func overlayAnchorAbove() -> some View {
    anchorMain()
    anchorDock()
    Overlay(anchor: .node("main.overlay-anchor.target", side: .above), size: .sm) {
      Text("above the target")
    }
  }

  /// The section `overlay anchor`, fourth frame: the card below a node.
  @ViewBuilder
  private static func overlayAnchorBelow() -> some View {
    anchorMain()
    anchorDock()
    Overlay("Below", anchor: .node("main.overlay-anchor.target", side: .below)) {
      Text("below the target")
    }
  }

  /// The section `overlay anchor`, fifth frame: the card beside the editor's caret, holding
  /// a list of completions.
  @ViewBuilder
  private static func overlayAnchorCaret() -> some View {
    anchorMain()
    anchorDock()
    Overlay(anchor: .caret("dock.draft")) {
      List(selection: "review") {
        Item("/review").detail("check the working tree").id("review")
        Item("/revert").detail("discard the last change").id("revert")
        Item("/rename").detail("retitle the session").id("rename")
      }
    }
  }

  /// The body text under the sections whose sheet docks over it.
  private static func sheetMain() -> some View {
    Text("Deployments: api-gateway, billing, search")
  }

  /// The section `overlay sheet`, first frame: a modal sheet on the right edge with an end
  /// control and a footer of buttons.
  @ViewBuilder
  private static func overlaySheetRight() -> some View {
    sheetMain()
    Overlay("Inspector", side: .right, size: .lg) {
      Text("service: api-gateway")
      Text("replicas: 3")
    } end: {
      closeButton()
    } foot: {
      Row(spacing: .sm) {
        Button("Cancel").variant(.quiet).keyboardShortcut("esc")
        Button("Apply").variant(.primary).keyboardShortcut("enter")
      }
      .justify(.end)
    }
    .modal()
    .accessibilityLabel("Service inspector")
  }

  /// The section `overlay sheet`, second frame: an edge sheet on the left that leaves the
  /// view usable.
  @ViewBuilder
  private static func overlaySheetLeft() -> some View {
    sheetMain()
    Overlay("Services", icon: .list, side: .left, variant: .edge, size: .sm) {
      TesseraWidgets.Text(span("api-gateway", .strong), span("  4", .num))
      Text("billing  2")
    } end: {
      closeButton()
    }
    .modal(false)
  }

  /// The section `overlay sheet`, third frame: a drawer along the bottom edge for logs.
  @ViewBuilder
  private static func overlaySheetBottom() -> some View {
    sheetMain()
    Overlay(
      "Logs",
      icon: .terminal,
      meta: "api-gateway",
      side: .bottom,
      size: .fraction(0.55)
    ) {
      TesseraWidgets.Text(span("GET /health ", .muted), span("200", .success))
      TesseraWidgets.Text(span("GET /search ", .muted), span("503", .error))
    } end: {
      closeButton()
    }
    .modal(false)
  }

  /// The section `overlay sheet`, fourth frame: a sheet floating off the right edge.
  @ViewBuilder
  private static func overlaySheetInset() -> some View {
    sheetMain()
    Overlay("Inset sheet", side: .right, variant: .inset, size: .fraction(0.4)) {
      Text("floats 8 px off the edges")
    } foot: {
      Row(spacing: .sm) {
        Button("Apply").variant(.primary)
      }
      .justify(.end)
    }
  }

  /// The section `overlay sheet`, fifth frame: a modal drawer floating off the bottom edge.
  @ViewBuilder
  private static func overlaySheetDrawer() -> some View {
    sheetMain()
    Overlay("Restart acme-api?", icon: .repeat, side: .bottom, variant: .inset) {
      Text("Running requests end.")
    } foot: {
      Row(spacing: .sm) {
        Button("Cancel").variant(.quiet).keyboardShortcut("esc")
        Button("Restart").variant(.danger).keyboardShortcut("enter")
      }
      .justify(.end)
    }
    .modal()
  }

  /// The preview `overlay/in-place`: a centered confirmation dialog with an end control and
  /// a footer of buttons, drawn in place.
  @ViewBuilder
  private static func overlayPreviewInPlace() -> some View {
    Overlay(
      "Remove 3 notes?",
      icon: .trash,
      meta: "in acme-api",
      anchor: .center,
      size: .sm
    ) {
      Text("This can't be undone.")
    } end: {
      closeButton()
    } foot: {
      Row(spacing: .sm) {
        Button("Cancel").variant(.quiet).keyboardShortcut("esc")
        Button("Delete").variant(.danger).keyboardShortcut("enter")
      }
      .justify(.end)
    }
    .modal()
  }

  /// The preview `overlay/sheet`: a sheet on the right edge with a body of forty lines and
  /// a footer.
  @ViewBuilder
  private static func overlayPreviewSheet() -> some View {
    Overlay("Inspector", side: .right, size: .md) {
      ForEach(Array(1...40), id: \.self) { replica in
        Text("replica \(replica): healthy")
      }
    } foot: {
      Row {
        Button("Apply")
      }
      .justify(.end)
    }
  }
}
