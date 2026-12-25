@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalSnapshotSupport
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

// MARK: - The layers

private func span(_ text: String, _ tokens: SpanToken...) -> TextSpan {
  TextSpan(text, tokens: tokens)
}

private func close() -> some View {
  Button(icon: .x).controlSize(.sm).help("Close").buttonStyle(.plain)
}

private func answers(_ answer: String) -> some View {
  Row(spacing: .sm) {
    Button("Cancel").keyboardShortcut("esc").buttonStyle(.plain)
    Button(answer, role: .danger).keyboardShortcut("enter")
  }
  .justify(.end)
}

private func removal<End: View>(
  inPlace: Bool = false, @ViewBuilder end: () -> End
) -> some View {
  Overlay(
    span("Remove 3 notes?", .strong), icon: .trash, meta: "in vale-api", size: .sm
  ) {
    TesseraWidgets.Text(span("They can't come back.", .muted))
  } end: {
    end()
  } foot: {
    answers("Delete")
  }
  .modal()
  .inPlace(inPlace)
}

private func sized(_ size: OverlaySize, _ head: String, _ body: String) -> some View {
  Overlay(head, size: size) {
    Text(body)
  }
}

private func completions() -> some View {
  Overlay(anchor: .caret("draft")) {
    List(selection: "recipe") {
      Item("/recipe").detail("look up a saved recipe").id("recipe")
      Item("/resize").detail("shrink the chosen photo").id("resize")
      Item("/remind").detail("ping the next guest").id("remind")
    }
  }
}

private func apply(_ role: ButtonRole) -> some View {
  Row(spacing: .sm) {
    Button("Cancel").keyboardShortcut("esc").buttonStyle(.plain)
    Button("Apply", role: role).keyboardShortcut("enter")
  }
  .justify(.end)
}

private func inspector() -> some View {
  Overlay("Inspector", side: .right, size: .lg) {
    TesseraWidgets.Text(span("service", .muted), span("   booking-api"))
    TesseraWidgets.Text(span("replicas", .muted), span("  3"))
  } end: {
    close()
  } foot: {
    apply(.primary)
  }
  .modal()
}

private func services() -> some View {
  Overlay("Services", icon: .list, side: .left, size: .sm) {
    TesseraWidgets.Text(span("booking-api", .strong), span("  4", .muted))
    TesseraWidgets.Text(span("billing      2"))
  } end: {
    close()
  }.overlayStyle(.edge)
}

private func logs() -> some View {
  Overlay(
    "Logs", meta: "booking-api", side: .bottom, size: .fraction(0.55)
  ) {
    TesseraWidgets.Text(span("GET /health  ", .muted), span("200", .success))
    TesseraWidgets.Text(span("GET /search  ", .muted), span("503", .error))
  } end: {
    close()
  }
}

private func floating(_ body: String) -> some View {
  Overlay("Inset sheet", side: .right, size: .fraction(0.4)) {
    Text(body)
  } foot: {
    Row(spacing: .sm) {
      Button("Apply", role: .primary)
    }
    .justify(.end)
  }.overlayStyle(.inset)
}

private func restart() -> some View {
  Overlay("Restart vale-api?", icon: .repeat, side: .bottom) {
    Text("Running requests end.")
  } foot: {
    answers("Restart")
  }
  .modal()
  .overlayStyle(.inset)
}

private func replicas() -> some View {
  Overlay("Inspector", side: .right, size: .md) {
    ForEach(Array(1...40), id: \.self) { replica in
      Text("replica \(replica): healthy")
    }
  } foot: {
    Row(spacing: .sm) {
      Button("Apply")
    }
    .justify(.end)
  }
}

private func edit() -> some View {
  Overlay("Edit service") {
    Text("        Name   booking-api")
    Text(" ")
    Text("      Region   eu-west-1")
    Text(" ")
    Text(" ")
    Text(" ")
    Text(" ")
    Overlay("Discard changes?", size: .sm) {
      Text("2 fields changed.")
    } foot: {
      Row(spacing: .sm) {
        Button("Keep").keyboardShortcut("esc").buttonStyle(.plain)
        Button("Discard", role: .danger).keyboardShortcut("enter")
      }
      .justify(.end)
    }
    .modal()
  } end: {
    close()
  } foot: {
    apply(.primary)
  }
  .modal()
}

/// ``pinWireframe(_:profile:keys:_:)`` of `layer` over the settings form.
@MainActor
private func over<Layer: View>(
  _ fence: Wireframe, rows: Int = 15, isDocked: Bool = false,
  profile: TerminalProfile = probeTerminal, keys: [Key] = [], _ layer: Layer
) async throws {
  try await pinWireframe(
    fence, profile: profile, keys: keys,
    SettingsForm(
      rows: rows, isDocked: isDocked,
      saveKeys: [profile == asciiTerminal ? "ctrl-s" : "⌃s"], layer: layer))
}

/// The wireframes of the page of `Overlay`: each state is the kind open over the settings
/// form the page draws.
@MainActor
@Suite
struct `Overlay in the wireframes of its page` {
  @Test
  func `a centered dialog`() async throws {
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "center-80"),
      removal { close() })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "center-40"),
      removal { close() })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "center-34"),
      removal { close() })
  }

  @Test
  func `each size`() async throws {
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "size-small-80"),
      rows: 11, sized(.sm, "Small", "320 px wide"))
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "size-medium-80"),
      rows: 11, sized(.md, "Medium", "480 px wide"))
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "size-large-80"),
      rows: 11, sized(.lg, "Large", "600 px wide"))
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "size-full-80"),
      rows: 11, sized(.full, "Full", "a panel covering the layer"))
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "size-medium-40"),
      rows: 11, sized(.md, "Medium", "480 px wide"))
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "size-full-40"),
      rows: 11, sized(.full, "Full", "a panel covering the layer"))
  }

  @Test
  func `the top and bottom of the screen`() async throws {
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-top-80"),
      isDocked: true,
      Overlay("Top", anchor: .top, size: .sm) { Text("24 px from the top") })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-bottom-80"),
      isDocked: true,
      Overlay("Bottom", anchor: .bottom) { Text("12 px from the bottom") })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-top-40"),
      isDocked: true,
      Overlay("Top", anchor: .top, size: .sm) { Text("24 px from the top") })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-bottom-40"),
      isDocked: true,
      Overlay("Bottom", anchor: .bottom) { Text("12 px from the bottom") })
  }

  @Test
  func `beside a node and at a caret`() async throws {
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-above-80"),
      isDocked: true,
      Overlay(anchor: .node("Timeout", side: .above), size: .sm) {
        Text("above the target")
      })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-below-80"),
      isDocked: true,
      Overlay("Below", anchor: .node("Timeout", side: .below)) {
        Text("below the target")
      })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-caret-80"),
      isDocked: true, completions())
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-above-40"),
      isDocked: true,
      Overlay(anchor: .node("Timeout", side: .above), size: .sm) {
        Text("above the target")
      })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-below-40"),
      isDocked: true,
      Overlay("Below", anchor: .node("Timeout", side: .below)) {
        Text("below the target")
      })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-caret-40"),
      isDocked: true, completions())
  }

  @Test
  func `a sheet on each side`() async throws {
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-right-80"),
      inspector())
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-left-80"),
      services())
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-bottom-80"),
      logs())
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-right-40"),
      inspector())
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-left-40"),
      services())
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-bottom-40"),
      logs())
  }

  @Test
  func `an inset sheet and drawer`() async throws {
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-inset-80"),
      floating("sits 8 px from every edge"))
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-inset-40"),
      floating("hangs clear of edges"))
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-drawer-80"),
      restart())
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-drawer-40"),
      restart())
  }

  @Test
  func `a body that scrolls`() async throws {
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "preview-sheet-80"),
      replicas())
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "preview-sheet-40"),
      keys: [Key(code: .end)], replicas())
  }

  @Test
  func `drawn in place`() async throws {
    try await pinWireframe(
      Wireframe.fence("docs/design/kinds/overlay.md", "preview-in-place-40"),
      removal(inPlace: true) { close() })
  }

  @Test
  func `a layer over a layer`() async throws {
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "nested-80"),
      edit())
  }

  // `Button(icon: .x)` has no ASCII form of its own, so the close button is written here.
  @Test
  func `ASCII glyphs`() async throws {
    let button = Button("x").controlSize(.sm).buttonStyle(.plain)
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "ascii-80"),
      profile: asciiTerminal, removal { button })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "ascii-40"),
      profile: asciiTerminal, removal { button })
  }

  @Test
  func `no color`() async throws {
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "mono-80"),
      profile: noColourTerminal, removal { close() })
  }
}
