import Tessera
import TesseraCore
@_spi(Looks) import TesseraWidgets

// The Chrome page's states, with the sample data of the reference's `chrome` elements module
// and the Chrome previews of its preview catalogue. A section's `main`, `dock`, and `layer`
// nodes are drawn in that order from the top, as the regions of the surface hold them.

extension ChromePage {
  /// The states of the Chrome page's kinds.
  public static var states: [KindState] {
    [
      KindState("status", "default") { statusDefault() },
      KindState("status", "transparent") { statusTransparent() },

      KindState("seg", "tones") { statusItemTones() },

      KindState("toast", "default", rows: 4, coversScreen: true) {
        toast("Saved", tone: .success, ttl: 2_000)
      },
      KindState("toast", "default-step-1", rows: 5, coversScreen: true) {
        toast("Sync stalled", sub: "disk full: /Users/dev/vale", tone: .error)
      },
      KindState("toast", "default-step-2", rows: 4, coversScreen: true) {
        toast("Build passed", tone: .info, ttl: 1_500)
      },
      KindState("toast", "default-step-3", rows: 4, coversScreen: true) {
        toast("Link copied", tone: .accent)
      },
      KindState("toast", "default-step-4", rows: 4, coversScreen: true) {
        toast("Sync queued", sub: "vale-api", tone: .warning)
      },

      KindState("overlay", "center", rows: 15, coversScreen: true) { overlayCenter() },
      KindState("overlay", "size", rows: 15, coversScreen: true) {
        overlaySize(.sm, "Small", "320 px wide")
      },
      KindState("overlay", "size-step-1", rows: 15, coversScreen: true) {
        overlaySize(.md, "Medium", "480 px wide")
      },
      KindState("overlay", "size-step-2", rows: 15, coversScreen: true) {
        overlaySize(.lg, "Large", "600 px wide")
      },
      KindState("overlay", "size-step-3", rows: 15, coversScreen: true) {
        overlaySize(.full, "Full", "a panel covering the layer")
      },
      KindState("overlay", "anchor", rows: 15, coversScreen: true) { overlayAnchorTop() },
      KindState("overlay", "anchor-step-1", rows: 15, coversScreen: true) {
        overlayAnchorBottom()
      },
      KindState("overlay", "anchor-step-2", rows: 15) { overlayAnchorAbove() },
      KindState("overlay", "anchor-step-3", rows: 15) { overlayAnchorBelow() },
      KindState("overlay", "anchor-step-4", rows: 15, coversScreen: true) {
        overlayAnchorCaret()
      },
      KindState("overlay", "sheet", rows: 15, coversScreen: true) { overlaySheetRight() },
      KindState("overlay", "sheet-step-1", rows: 15, coversScreen: true) {
        overlaySheetLeft()
      },
      KindState("overlay", "sheet-step-2", rows: 15, coversScreen: true) {
        overlaySheetBottom()
      },
      KindState("overlay", "sheet-step-3", rows: 15, coversScreen: true) {
        overlaySheetInset()
      },
      KindState("overlay", "sheet-step-4", rows: 15, coversScreen: true) {
        overlaySheetDrawer()
      },
      KindState("overlay", "preview-sheet", rows: 15, coversScreen: true) {
        overlayPreviewSheet()
      },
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
    Text("Deployments: booking-api, billing, search")
    Status {
      StatusItem("main", icon: .branch).layoutPriority(3)
      StatusItem(span("src/server.lua", .path))
        .frame(minWidth: .characters(12))
        .layoutPriority(5)
      StatusItem("ready")
        .tone(.success)
        .frame(minWidth: .fraction(0.3))
        .layoutPriority(2)
      Spacer()
      StatusItem("2", icon: .warning)
        .tone(.error)
        .layoutPriority(4)
      StatusItem("menu")
      StatusItem("12:00").layoutPriority(1)
    }
  }

  /// The section `status transparent`: a strip with no fill and an accessible name.
  @ViewBuilder
  private static func statusTransparent() -> some View {
    Text("The strip shows the view behind it.")
    Status {
      StatusItem("main", icon: .branch).layoutPriority(3)
      Spacer()
      StatusItem("2", icon: .warning)
        .tone(.error)
        .layoutPriority(4)
    }
    .transparent()
    .accessibilityLabel("Build status")
  }

  /// The section `seg tones`: a segment on its own, and one of each tone in a strip.
  @ViewBuilder
  private static func statusItemTones() -> some View {
    StatusItem("outside a status", icon: .info)
      .tone(.muted)
    Status {
      StatusItem("neutral").tone(.neutral)
      StatusItem("accent").tone(.accent)
      StatusItem("info", icon: .info).tone(.info)
      StatusItem("success").tone(.success)
      StatusItem("warning", icon: .warning).tone(.warning)
      StatusItem("error", icon: .warning).tone(.error)
      StatusItem("pending", icon: .clock).tone(.pending)
      StatusItem("muted").tone(.muted)
      StatusItem("user").tone(.user)
    }
  }
}

// MARK: - Toast

extension ChromePage {
  /// The section `toast`, one frame per notice: a message with a tone, and a detail or a
  /// time limit where the frame sets one.
  private static func toast(
    _ text: String,
    sub: String? = nil,
    tone: Tone,
    ttl: Int? = nil
  ) -> some View {
    toasted { toasts in
      if let ttl {
        toasts.show(text, detail: sub, tone: tone, duration: .milliseconds(ttl))
      } else {
        toasts.show(text, detail: sub, tone: tone)
      }
    }
  }

  /// A screen with nothing on it but the toasts that `show` shows. They are shown anew each
  /// time the screen is evaluated, with their whole time, as a picture of them is to stay.
  private static func toasted(_ show: (Toasts) -> Void) -> some View {
    let toasts = Toasts()
    show(toasts)
    return EmptyView().toasts(toasts)
  }
}

// MARK: - Overlay

extension ChromePage {
  /// The end control of an overlay's title row: a quiet small icon button named `Close`.
  private static func closeButton() -> some View {
    Button(icon: .xmark)
      .controlSize(.sm)
      .help("Close")
      .buttonStyle(.plain)
  }

  /// The body text under the sections whose overlay floats over it. `frame` names the
  /// frame's anchors apart from those of the others, which stand with it in `elements`.
  @ViewBuilder
  private static func anchorMain(_ frame: String) -> some View {
    Text("Anchors place the card in turn.")
    Button("Target").id("target")
      .overlayAnchor("main.\(frame).target").buttonStyle(.plain)
  }

  /// The rest of the section `overlay anchor`, with an editor holding the start of a command
  /// as its bottom inset.
  private static func anchorFooter(_ frame: String) -> some View {
    Spacer().safeAreaInset(edge: .bottom, alignment: .leading) {
      Editor(text: "/re").id("draft").overlayAnchor("footer.\(frame).draft")
    }
  }

  /// The section `overlay center`: a modal confirmation dialog with an end control and a
  /// footer of buttons.
  @ViewBuilder
  private static func overlayCenter() -> some View {
    Text("Notes: 3 selected")
    Overlay(
      span("Remove 3 notes?", .strong),
      icon: .trash,
      meta: "in vale-api",
      size: .sm
    ) {
      Text(span("They can't come back.", .muted))
    } end: {
      closeButton()
    } foot: {
      HStack(spacing: .sm) {
        Button("Cancel").keyboardShortcut("esc").buttonStyle(.plain)
        Button("Delete", role: .destructive).keyboardShortcut("enter")
      }
      .justify(.end)
    }
    .anchored(at: .center)
    .onDismiss {}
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
    .modal(false)
    .onDismiss {}
  }

  /// The section `overlay anchor`, first frame: the card near the top of the layer.
  @ViewBuilder
  private static func overlayAnchorTop() -> some View {
    anchorMain("top")
    anchorFooter("top")
    Overlay("Top", size: .sm) {
      Text("24 px from the top")
    }
    .anchored(at: .top)
    .modal(false)
    .onDismiss {}
  }

  /// The section `overlay anchor`, second frame: the card near the bottom of the layer.
  @ViewBuilder
  private static func overlayAnchorBottom() -> some View {
    anchorMain("bottom")
    anchorFooter("bottom")
    Overlay("Bottom") {
      Text("12 px from the bottom")
    }
    .anchored(at: .bottom)
    .modal(false)
    .onDismiss {}
  }

  /// The section `overlay anchor`, third frame: the card above a node.
  @ViewBuilder
  private static func overlayAnchorAbove() -> some View {
    // Rows over the target, without which the card has no room there and opens below it.
    Text(" ")
    Text(" ")
    Text(" ")
    anchorMain("above")
    anchorFooter("above")
    Overlay(size: .sm) {
      Text("above the target")
    }
    .anchored(at: .node("main.above.target", side: .above))
    .modal(false)
    .onDismiss {}
  }

  /// The section `overlay anchor`, fourth frame: the card below a node.
  @ViewBuilder
  private static func overlayAnchorBelow() -> some View {
    anchorMain("below")
    anchorFooter("below")
    Overlay("Below") {
      Text("below the target")
    }
    .anchored(at: .node("main.below.target", side: .below))
    .modal(false)
    .onDismiss {}
  }

  /// The section `overlay anchor`, fifth frame: the card beside the editor's caret, holding
  /// a list of completions.
  @ViewBuilder
  private static func overlayAnchorCaret() -> some View {
    anchorMain("caret")
    anchorFooter("caret")
    Overlay {
      List(selection: "recipe") {
        Item("/recipe").detail("look up a saved recipe").id("recipe")
        Item("/resize").detail("shrink the chosen photo").id("resize")
        Item("/remind").detail("ping the next guest").id("remind")
      }
    }
    .anchored(at: .caret("footer.caret.draft"))
    .modal(false)
    .onDismiss {}
  }

  /// The body text under the sections whose sheet docks over it.
  private static func sheetMain() -> some View {
    Text("Deployments: booking-api, billing, search")
  }

  /// The section `overlay sheet`, first frame: a modal sheet on the right edge with an end
  /// control and a footer of buttons.
  @ViewBuilder
  private static func overlaySheetRight() -> some View {
    sheetMain()
    Overlay("Inspector", side: .trailing, size: .lg) {
      Text("service: booking-api")
      Text("replicas: 3")
    } end: {
      closeButton()
    } foot: {
      HStack(spacing: .sm) {
        Button("Cancel").keyboardShortcut("esc").buttonStyle(.plain)
        Button("Apply", role: .primary).keyboardShortcut("enter")
      }
      .justify(.end)
    }
    .onDismiss {}
    .accessibilityLabel("Service inspector")
  }

  /// The section `overlay sheet`, second frame: an edge sheet on the left that leaves the
  /// view usable.
  @ViewBuilder
  private static func overlaySheetLeft() -> some View {
    sheetMain()
    Overlay("Services", icon: .list, side: .leading, size: .sm) {
      Text(span("booking-api", .strong), span("  4", .number))
      Text("billing  2")
    } end: {
      closeButton()
    }
    .modal(false)
    .onDismiss {}
    .overlayStyle(.edge)
  }

  /// The section `overlay sheet`, third frame: a drawer along the bottom edge for logs.
  @ViewBuilder
  private static func overlaySheetBottom() -> some View {
    sheetMain()
    Overlay(
      "Logs",
      icon: .terminal,
      meta: "booking-api",
      side: .bottom,
      size: .fraction(0.55)
    ) {
      Text(span("GET /health ", .muted), span("200", .success))
      Text(span("GET /search ", .muted), span("503", .error))
    } end: {
      closeButton()
    }
    .modal(false)
    .onDismiss {}
  }

  /// The section `overlay sheet`, fourth frame: a sheet floating off the right edge.
  @ViewBuilder
  private static func overlaySheetInset() -> some View {
    sheetMain()
    Overlay("Inset sheet", side: .trailing, size: .fraction(0.4)) {
      Text("sits 8 px from every edge")
    } foot: {
      HStack(spacing: .sm) {
        Button("Apply", role: .primary)
      }
      .justify(.end)
    }
    .modal(false)
    .onDismiss {}
    .overlayStyle(.inset)
  }

  /// The section `overlay sheet`, fifth frame: a modal drawer floating off the bottom edge.
  @ViewBuilder
  private static func overlaySheetDrawer() -> some View {
    sheetMain()
    Overlay("Restart vale-api?", icon: .repeat, side: .bottom) {
      Text("Running requests end.")
    } foot: {
      HStack(spacing: .sm) {
        Button("Cancel").keyboardShortcut("esc").buttonStyle(.plain)
        Button("Restart", role: .destructive).keyboardShortcut("enter")
      }
      .justify(.end)
    }
    .onDismiss {}
    .overlayStyle(.inset)
  }

  /// The preview `overlay/in-place`: a centered confirmation dialog with an end control and
  /// a footer of buttons, drawn in place.
  @ViewBuilder
  private static func overlayPreviewInPlace() -> some View {
    Overlay(
      "Remove 3 notes?",
      icon: .trash,
      meta: "in vale-api",
      size: .sm
    ) {
      Text("They can't come back.")
    } end: {
      closeButton()
    } foot: {
      HStack(spacing: .sm) {
        Button("Cancel").keyboardShortcut("esc").buttonStyle(.plain)
        Button("Delete", role: .destructive).keyboardShortcut("enter")
      }
      .justify(.end)
    }
    .anchored(at: .center)
    .inPlace()
  }

  /// The preview `overlay/sheet`: a sheet on the right edge with a body of forty lines and
  /// a footer.
  @ViewBuilder
  private static func overlayPreviewSheet() -> some View {
    Overlay("Inspector", side: .trailing, size: .md) {
      ForEach(Array(1...40), id: \.self) { replica in
        Text("replica \(replica): healthy")
      }
    } foot: {
      HStack {
        Button("Apply")
      }
      .justify(.end)
    }
    .modal(false)
    .onDismiss {}
  }
}

// MARK: - Driven overlay

extension ChromePage {
  /// A list of services with a card the program opens over it: a press or `enter` on
  /// `booking-api` asks whether to delete it, and on `billing` opens its details in a sheet
  /// on the right. `Delete`, `Cancel` and `✘` close a card from the program; Escape where
  /// no button shows `esc`, and a press outside, close it as a person's close, which the
  /// program counts. The lines under the list tell what a button last did and that count.
  @MainActor
  package final class DrivenOverlay: Application {
    private var selection = "api"
    private var card: String?
    private var last = "nothing"
    private var closes = 0

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        List(selection: selection) {
          Item("booking-api").id("api")
          Item("billing").id("billing")
        }
        .onSelect { self.selection = $0 }
        .onActivate { self.card = $0 }
        .rowActivates(on: .firstPress)
        Text("last: \(last)")
        Text("closed: \(closes)")
        if card == "api" {
          deleteCard
        } else if card == "billing" {
          detailsSheet
        }
      }
    }

    private var deleteCard: some View {
      Overlay("Delete?", size: .sm) {
        Text("It can't come back.")
      } end: {
        Button("x") { self.finish("dismissed") }.buttonStyle(.plain)
      } foot: {
        HStack(spacing: .sm) {
          Button("Cancel") { self.finish("cancelled") }
            .keyboardShortcut("esc")
            .buttonStyle(.plain)
          Button("Delete", role: .destructive) { self.finish("deleted") }
            .keyboardShortcut("enter")
        }
        .justify(.end)
      }
      .onDismiss { self.closed() }
    }

    private var detailsSheet: some View {
      Overlay("Details", side: .trailing) {
        Text("replicas: 3")
      }
      .onDismiss { self.closed() }
    }

    package init() {}

    package func apply(_ event: InputEvent) {}

    private func finish(_ outcome: String) {
      last = outcome
      card = nil
    }

    private func closed() {
      closes += 1
      card = nil
    }
  }
}

// MARK: - Toast, driven

extension ChromePage {
  /// A page that saves and takes the save back, with a toast for each.
  ///
  /// The first line says what the program holds. `ctrl-s` or a press on `Save` saves.
  /// `ctrl-_` takes the last save back, as do `ctrl-shift-z` and a press on `Undo` while the
  /// save's toast shows. A press beside `Undo` takes the toast down.
  @MainActor
  package final class DrivenToast: Application {
    private let toasts = Toasts()
    private var saved = 0
    private var undone = 0
    private var isUndone = false

    private var canUndo: Bool {
      saved > 0 && !isUndone
    }

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Text("saved: \(saved) undone: \(undone)")
        Button("Save") { self.save() }.keyboardShortcut("ctrl", "s")
      }
      // For a terminal that sends Ctrl-Shift-Z as it sends Ctrl-Z.
      .keyBinding("ctrl", "_", label: "undo", isEnabled: canUndo) {
        self.undo()
      }
      .toasts(toasts)
    }

    package init() {}

    package func apply(_ event: InputEvent) {}

    private func save() {
      saved += 1
      isUndone = false
      toasts.show("Saved", detail: "save \(saved)", id: "save") {
        Button("Undo") { self.undo() }.keyboardShortcut("ctrl", "shift", "z")
      }
    }

    private func undo() {
      undone += 1
      isUndone = true
      toasts.show("Save undone", tone: .info, id: "save")
    }
  }
}
