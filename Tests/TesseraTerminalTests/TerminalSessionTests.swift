import CustomDump
import Foundation
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalTestSupport
import Testing

@testable import TesseraTerminal
@testable import TesseraTerminalIO

@Test(.timeLimit(.minutes(1)))
func `application terminal returns body result and cleans up modes`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)

  let result = try await TerminalSession.withApplicationTerminal(
    configuration: .default,
    io: io,
    environment: [:]
  ) { _ in
    "done"
  }

  let events = await device.events

  expectNoDifference(result, "done")
  #expect(
    terminalSessionEventLog(events) == """
      enterRawMode
      enterAltScreen
      flush: enableBracketedPaste(true)
      flush: enableFocusTracking(true)
      flush: cursorVisible(true)
      flush: deleteKittyGraphicsAll
      flush: enableFocusTracking(false)
      flush: enableBracketedPaste(false)
      exitAltScreen
      exitRawMode
      """
  )
}

@Test(.timeLimit(.minutes(1)))
func `application terminal exposes cursor styling and default style`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let cursorStyle = CursorStyle(shape: .steadyBlock)
  let configuration = TerminalApplicationConfiguration(
    cursorStyling: .enabled(default: cursorStyle)
  )
  var observedPolicy: CursorStylingPolicy?
  var observedStyle: CursorStyle?

  try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: io,
    environment: [:]
  ) { session in
    observedPolicy = session.cursorStyling
    observedStyle = session.effectiveCursorStyle
  }

  let events = await device.events

  expectNoDifference(observedPolicy, .enabled(default: cursorStyle))
  expectNoDifference(observedStyle, cursorStyle)
  #expect(events.contains { $0.flushBytes == cursorShapeSteadyBlockBytes })
}

@Test(.timeLimit(.minutes(1)))
func `set cursor style overrides then restores the default`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let defaultStyle = CursorStyle(shape: .steadyBlock)
  let overrideStyle = CursorStyle(shape: .steadyBar, color: cursorColor)
  let configuration = TerminalApplicationConfiguration(
    cursorStyling: .enabled(default: defaultStyle)
  )
  var effectiveAfterOverride: CursorStyle?
  var effectiveAfterRestore: CursorStyle?

  try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: io,
    environment: [:]
  ) { session in
    try await session.setCursorStyle(overrideStyle)
    effectiveAfterOverride = session.effectiveCursorStyle
    try await session.setCursorStyle(defaultStyle)
    effectiveAfterRestore = session.effectiveCursorStyle
  }

  let flushes = await device.events.filter(\.isFlush).map(\.flushBytes)

  expectNoDifference(effectiveAfterOverride, overrideStyle)
  expectNoDifference(effectiveAfterRestore, defaultStyle)
  expectNoDifference(
    flushes,
    [
      cursorShapeSteadyBlockBytes,
      bracketedPasteEnableBytes,
      focusEnableBytes,
      cursorShapeResetBytes,
      cursorStyleOverrideBytes,
      cursorStyleResetBytes,
      cursorShapeSteadyBlockBytes,
      cursorVisibleBytes,
      kittyGraphicsDeleteAllBytes,
      focusDisableBytes,
      bracketedPasteDisableBytes,
      cursorShapeResetBytes,
    ]
  )
}

@Test(.timeLimit(.minutes(1)))
func `application threads configured Kitty flags into lifecycle and session state`()
  async throws
{
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let flags: KittyKeyboardFlags = [
    .disambiguateEscapeCodes,
    .reportEventTypes,
    .reportAlternateKeys,
    .reportAllKeysAsEscapeCodes,
    .reportAssociatedText,
  ]
  let configuration = TerminalApplicationConfiguration(
    keyboardProtocol: .kittyRequired,
    kittyKeyboardFlags: flags
  )
  var observedFlags = KittyKeyboardFlags()

  try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: io,
    environment: [:]
  ) { session in
    observedFlags = session.kittyKeyboardFlags
  }

  let flushes = await device.events.filter(\.isFlush).map(\.flushBytes)
  expectNoDifference(observedFlags, flags)
  #expect(flushes.contains(Array("\u{1B}[>31u".utf8)))
}

@Test(.timeLimit(.minutes(1)))
func `set cursor style preserves configured application mode requests`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let style = CursorStyle(shape: .steadyBar, color: cursorColor)
  let configuration = TerminalApplicationConfiguration(
    mouseTracking: .anyEvent,
    keyboardProtocol: .kittyRequired,
    cursorStyling: .enabled(default: nil)
  )

  try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: io,
    environment: [:]
  ) { session in
    try await session.setCursorStyle(style)
  }

  let flushes = await device.events.filter(\.isFlush).map(\.flushBytes)

  expectNoDifference(
    flushes,
    [
      bracketedPasteEnableBytes,
      focusEnableBytes,
      mouseEnableBytes(.anyEvent),
      kittyKeyboardPushBytes,
      cursorStyleOverrideBytes,
      cursorVisibleBytes,
      kittyGraphicsDeleteAllBytes,
      kittyKeyboardPopBytes,
      mouseDisableBytes,
      focusDisableBytes,
      bracketedPasteDisableBytes,
      cursorStyleResetBytes,
    ]
  )
}

@Test(.timeLimit(.minutes(1)))
func `runtime application mode setters preserve policy and lifecycle state`()
  async throws
{
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let cursorStyle = CursorStyle(shape: .steadyBlock)
  let configuration = TerminalApplicationConfiguration(
    keyboardProtocol: .legacyOnly,
    cursorStyling: .enabled(default: cursorStyle)
  )
  var reports: [TerminalProtocolModeReport] = []

  try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: io,
    environment: [:]
  ) { session in
    reports.append(session.protocolModeReport)
    try await session.setMouseTracking(.buttonEvents)
    #expect(session.mouseTracking == .buttonEvents)
    reports.append(session.protocolModeReport)
    try await session.setMouseTracking(.anyEvent)
    #expect(session.mouseTracking == .anyEvent)
    try await session.setFocusEvents(false)
    #expect(session.focusEventsEnabled == false)
    try await session.setKeyboardProtocol(.kittyRequired)
    #expect(session.keyboardProtocol == .kittyRequired)
    try await session.setMouseTracking(.disabled)
    try await session.setFocusEvents(true)
    try await session.setKeyboardProtocol(.legacyOnly)
    reports.append(session.protocolModeReport)
    #expect(session.effectiveCursorStyle == cursorStyle)
  }

  expectNoDifference(
    reports,
    [
      TerminalProtocolModeReport(
        requested: [.cursorStyle(cursorStyle), .bracketedPaste, .focusEvents],
        effective: [
          .rawMode, .altScreen, .cursorStyle(cursorStyle), .bracketedPaste, .focusEvents,
        ],
        possiblyActive: []
      ),
      TerminalProtocolModeReport(
        requested: [
          .cursorStyle(cursorStyle), .bracketedPaste, .focusEvents,
          .mouseTracking(.buttonEvents),
        ],
        effective: [
          .rawMode, .altScreen, .cursorStyle(cursorStyle), .bracketedPaste, .focusEvents,
          .mouseTracking(.buttonEvents),
        ],
        possiblyActive: []
      ),
      TerminalProtocolModeReport(
        requested: [.cursorStyle(cursorStyle), .bracketedPaste, .focusEvents],
        effective: [
          .rawMode, .altScreen, .cursorStyle(cursorStyle), .bracketedPaste, .focusEvents,
        ],
        possiblyActive: []
      ),
    ]
  )

  let flushes = await device.events.filter(\.isFlush).map(\.flushBytes)
  expectNoDifference(
    flushes,
    [
      cursorShapeSteadyBlockBytes,
      bracketedPasteEnableBytes,
      focusEnableBytes,
      mouseEnableBytes(.buttonEvents),
      mouseDisableBytes,
      mouseEnableBytes(.anyEvent),
      focusDisableBytes,
      kittyKeyboardPushBytes,
      mouseDisableBytes,
      focusEnableBytes,
      kittyKeyboardPopBytes,
      cursorVisibleBytes,
      kittyGraphicsDeleteAllBytes,
      focusDisableBytes,
      bracketedPasteDisableBytes,
      cursorShapeResetBytes,
    ]
  )
}

@Test(.timeLimit(.minutes(1)))
func `equal runtime application mode assignments emit no bytes`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)

  try await TerminalSession.withApplicationTerminal(
    configuration: .default,
    io: io,
    environment: [:]
  ) { session in
    let before = await device.events
    try await session.setMouseTracking(.disabled)
    try await session.setFocusEvents(true)
    try await session.setKeyboardProtocol(.kittyIfAvailable)
    let after = await device.events
    expectNoDifference(after, before)
  }
}

@Test(.timeLimit(.minutes(1)))
func `disabling focus preserves an event parsed before the transition`() async throws {
  let device = InMemoryTerminalDevice(
    size: TerminalSize(columns: 4, rows: 2),
    inputBytes: Array("\u{1B}[I".utf8)
  )
  let io = PlatformIO(terminalDevice: await device.terminalDevice)

  try await TerminalSession.withApplicationTerminal(
    configuration: .default,
    io: io,
    environment: [:]
  ) { session in
    try await session.setFocusEvents(false)
    let event = try await session.nextEvent()
    expectNoDifference(event, .focusGained)
  }
}

@Test(.timeLimit(.minutes(1)))
func `conditional keyboard setter ignores passive supported metadata`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let lifecycle = ModeLifecycle(io: io)
  let initialModes: Set<ModeLifecycle.Mode> = [.rawMode, .altScreen, .kittyKeyboard]
  try await lifecycle.enter(initialModes)
  let session = TerminalSession(
    io: io,
    capabilities: TerminalCapabilities(kittyKeyboard: .supported),
    enabledProtocolModes: initialModes,
    requestedProtocolModes: [.kittyKeyboard],
    keyboardProtocol: .kittyRequired,
    modeLifecycle: lifecycle
  )

  try await session.setKeyboardProtocol(.kittyIfAvailable)

  #expect(await session.keyboardProtocol == .kittyIfAvailable)
  #expect(await session.enabledProtocolModes.contains(.kittyKeyboard) == false)
  #expect(await session.protocolModeReport.requested.contains(.kittyKeyboard) == false)
  try await lifecycle.exit()
}

@Test(.timeLimit(.minutes(1)))
func `conditional keyboard setter consumes cached supported probe evidence`()
  async throws
{
  let device = KeyboardProbeResponseTerminalDevice(
    size: TerminalSize(columns: 4, rows: 2),
    keyboardSupported: true
  )
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let lifecycle = ModeLifecycle(io: io)
  let fixedModes: Set<ModeLifecycle.Mode> = [.rawMode, .altScreen]
  try await lifecycle.enter(fixedModes)
  let session = TerminalSession(
    io: io,
    enabledProtocolModes: fixedModes,
    keyboardProtocol: .legacyOnly,
    modeLifecycle: lifecycle
  )
  await session.startInputPump()
  _ = try await session.queryActiveCapabilities()

  try await session.setKeyboardProtocol(.kittyIfAvailable)

  #expect(await session.keyboardProtocol == .kittyIfAvailable)
  #expect(await session.enabledProtocolModes.contains(.kittyKeyboard))
  #expect(await session.protocolModeReport.requested.contains(.kittyKeyboard))
  try await session.setKeyboardProtocol(.legacyOnly)
  #expect(await session.enabledProtocolModes.contains(.kittyKeyboard) == false)
  try await lifecycle.exit()
}

@Test(.timeLimit(.minutes(1)))
func `queued runtime mode setters preserve unrelated requests`() async throws {
  let device = RuntimeModeTerminalDevice()
  let io = PlatformIO(terminalDevice: await device.terminalDevice)

  try await TerminalSession.withApplicationTerminal(
    configuration: .default,
    io: io,
    environment: [:]
  ) { session in
    await device.suspendNextWrite(matching: mouseEnableBytes(.buttonEvents))
    let mouseTask = Task {
      try await session.setMouseTracking(.buttonEvents)
    }
    await device.waitForSuspension()
    let focusTask = Task {
      try await session.setFocusEvents(false)
    }
    await waitUntil("the focus setter is queued behind the mouse setter") {
      await session.queuedModeSetterCount == 1
    }
    let queuedSetters = await session.queuedModeSetterCount
    expectNoDifference(queuedSetters, 1)
    await device.resumeSuspendedWrite()

    try await mouseTask.value
    try await focusTask.value

    let report = session.protocolModeReport
    #expect(report.requested.contains(.mouseTracking(.buttonEvents)))
    #expect(report.effective.contains(.mouseTracking(.buttonEvents)))
    #expect(report.requested.contains(.focusEvents) == false)
    #expect(report.effective.contains(.focusEvents) == false)
    #expect(report.possiblyActive.isEmpty)
  }
}

@Test(.timeLimit(.minutes(1)))
func `cancelled queued runtime setter does not mutate requested policy`() async throws {
  let device = RuntimeModeTerminalDevice()
  let io = PlatformIO(terminalDevice: await device.terminalDevice)

  try await TerminalSession.withApplicationTerminal(
    configuration: .default,
    io: io,
    environment: [:]
  ) { session in
    await device.suspendNextWrite(matching: mouseEnableBytes(.buttonEvents))
    let mouseTask = Task {
      try await session.setMouseTracking(.buttonEvents)
    }
    await device.waitForSuspension()
    let focusTask = Task {
      try await session.setFocusEvents(false)
    }
    await waitUntil("the focus setter is queued behind the mouse setter") {
      await session.queuedModeSetterCount == 1
    }
    let queuedSetters = await session.queuedModeSetterCount
    expectNoDifference(queuedSetters, 1)
    focusTask.cancel()
    await device.resumeSuspendedWrite()

    try await mouseTask.value
    await #expect(throws: CancellationError.self) {
      try await focusTask.value
    }
    let focusEventsEnabled = session.focusEventsEnabled
    let report = session.protocolModeReport
    #expect(focusEventsEnabled)
    #expect(report.effective.contains(.focusEvents))
  }
}

@Test(.timeLimit(.minutes(1)))
func `failed runtime mode transition publishes ambiguity and retries`() async throws {
  let device = RuntimeModeTerminalDevice()
  let io = PlatformIO(terminalDevice: await device.terminalDevice)

  try await TerminalSession.withApplicationTerminal(
    configuration: .default,
    io: io,
    environment: [:]
  ) { session in
    await device.failPartwayThroughNextWrite(matching: mouseEnableBytes(.buttonEvents))

    await #expect(throws: PlatformIOError.writeFailed(errno: .ioError)) {
      try await session.setMouseTracking(.buttonEvents)
    }
    var report = session.protocolModeReport
    #expect(report.requested.contains(.mouseTracking(.buttonEvents)) == false)
    #expect(report.effective.contains(.mouseTracking(.buttonEvents)) == false)
    #expect(report.possiblyActive.contains(.mouseTracking(.buttonEvents)))

    try await session.setMouseTracking(.buttonEvents)
    report = session.protocolModeReport
    #expect(report.requested.contains(.mouseTracking(.buttonEvents)))
    #expect(report.effective.contains(.mouseTracking(.buttonEvents)))
    #expect(report.possiblyActive.isEmpty)
  }
}

@Test(.timeLimit(.minutes(1)))
func `session exposes nil cell pixel size`() async {
  let device = InMemoryTerminalDevice(
    size: TerminalSize(columns: 4, rows: 2),
    cellPixelSize: nil
  )
  let session = await makeSession(device)

  let pixelSize = await session.cellPixelSize

  expectNoDifference(pixelSize, nil)
}

@Test(.timeLimit(.minutes(1)))
func `session exposes terminal device cell pixel size`() async {
  let device = InMemoryTerminalDevice(
    size: TerminalSize(columns: 4, rows: 2),
    cellPixelSize: CellPixelSize(height: 18, width: 9)
  )
  let session = await makeSession(device)

  let pixelSize = await session.cellPixelSize

  expectNoDifference(pixelSize, CellPixelSize(height: 18, width: 9))
}

@Test(.timeLimit(.minutes(1)))
func `transmit image writes exact kitty graphics bytes and flushes`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let session = await makeSession(device)

  try await session.transmitImage(
    KittyGraphicsTransmission(
      id: KittyImageID(rawValue: 7),
      format: .png,
      data: [0x48, 0x69]
    )
  )

  let events = await device.events

  expectNoDifference(events, [.flush(kittyGraphicsTransmitBytes)])
}

@Test(.timeLimit(.minutes(1)))
func `an image sent again is placed again by the next frame alone`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let session = await makeSession(device)
  let id = KittyImageID(rawValue: 7)
  func framePlacesImage() async throws -> Bool {
    let bytesBefore = await device.events.count
    try await session.draw { frame in
      frame.withRenderRegion(in: Rect(column: 0, row: 0, columns: 4, rows: 2)) { region in
        region.placeImage(
          id, width: 4, height: 4, in: Rect(column: 0, row: 0, columns: 4, rows: 2))
      }
    }
    let events = await device.events.dropFirst(bytesBefore)
    return events.contains { event in
      guard case .flush(let bytes) = event else {
        return false
      }
      return String(bytes: bytes, encoding: .utf8)?.contains("a=p,i=7,p=1,c=4,r=2")
        == true
    }
  }

  let first = try await framePlacesImage()
  let unchanged = try await framePlacesImage()
  try await session.transmitImage(
    KittyGraphicsTransmission(id: id, format: .png, data: [0x48, 0x69]))
  let sentAgain = try await framePlacesImage()
  let unchangedAgain = try await framePlacesImage()

  expectNoDifference(
    [first, unchanged, sentAgain, unchangedAgain], [true, false, true, false])
}

@Test(.timeLimit(.minutes(1)))
func `a picture the program deleted with every image is sent again by the next frame`()
  async throws
{
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let session = await makeSession(device)
  func framePicture() async throws -> Bool {
    let bytesBefore = await device.events.count
    try await session.draw { frame in
      let rect = Rect(column: 0, row: 0, columns: 4, rows: 2)
      frame.withRenderRegion(in: rect) { region in
        region.placeImage(
          KittyImageID(rawValue: 1), width: 1, height: 1,
          transmission: KittyGraphicsTransmission(
            id: KittyImageID(rawValue: 1), format: .png, data: [0x48, 0x69]),
          in: rect)
      }
    }
    return await device.events.dropFirst(bytesBefore).contains { event in
      guard case .flush(let bytes) = event else {
        return false
      }
      return String(bytes: bytes, encoding: .utf8)?.contains("a=t") == true
    }
  }

  let first = try await framePicture()
  let unchanged = try await framePicture()
  try await session.deleteImages(.all)
  let afterDelete = try await framePicture()

  expectNoDifference([first, unchanged, afterDelete], [true, false, true])
}

@Test(.timeLimit(.minutes(1)))
func `delete images writes exact kitty graphics bytes and flushes`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let session = await makeSession(device)

  try await session.deleteImages(
    .placement(KittyImageID(rawValue: 7), KittyPlacementID(rawValue: 9))
  )

  let events = await device.events

  expectNoDifference(events, [.flush(kittyGraphicsDeletePlacementBytes)])
}

@Test(.timeLimit(.minutes(1)))
func `graphics query runs one serialized active probe generation`() async throws {
  let device = KeyboardProbeResponseTerminalDevice(
    size: TerminalSize(columns: 4, rows: 2))
  let session = await makeSession(device)

  let result = try await session.queryKittyGraphicsSupport(id: KittyImageID(rawValue: 17))

  let events = await device.events

  expectNoDifference(result, .resolved)
  expectNoDifference(events, serializedActiveProbeEvents)
}

@Test(.timeLimit(.minutes(1)))
func `keyboard query runs one serialized active probe generation`() async throws {
  let device = KeyboardProbeResponseTerminalDevice(
    size: TerminalSize(columns: 4, rows: 2))
  let session = await makeSession(device)

  let result = try await session.queryKittyKeyboardSupport()

  let events = await device.events

  expectNoDifference(result, .resolved)
  expectNoDifference(events, serializedActiveProbeEvents)
}

@Test(.timeLimit(.minutes(1)))
func `private mode query runs one serialized active probe generation`() async throws {
  let device = KeyboardProbeResponseTerminalDevice(
    size: TerminalSize(columns: 4, rows: 2))
  let session = await makeSession(device)

  let result = try await session.queryPrivateModeStatuses()

  let events = await device.events

  expectNoDifference(result, .resolved)
  expectNoDifference(events, serializedActiveProbeEvents)
}

@Test(.timeLimit(.minutes(1)))
func `active capability query serializes rounds and caches the generation`() async throws
{
  let device = KeyboardProbeResponseTerminalDevice(
    size: TerminalSize(columns: 4, rows: 2))
  let session = await makeSession(device)

  let first = try await session.queryActiveCapabilities()
  let second = try await session.queryActiveCapabilities()

  let events = await device.events

  expectNoDifference(first, .resolved)
  expectNoDifference(second, .alreadyResolved)
  expectNoDifference(events, serializedActiveProbeEvents)
}

@Test(.timeLimit(.minutes(1)))
func `default configuration denies clipboard writes without flushing`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let resolution = TerminalApplicationConfiguration.default.resolve(environment: [:])
  let session = TerminalSession(
    io: PlatformIO(terminalDevice: await device.terminalDevice),
    synchronizedOutput: resolution.synchronizedOutput,
    capabilities: resolution.capabilities,
    enabledProtocolModes: resolution.enabledProtocolModes,
    hyperlinkRendering: resolution.hyperlinkRendering,
    clipboardWriting: resolution.clipboardWriting
  )

  let result = try await session.copyToClipboard("denied", intent: .userInitiated)

  let events = await device.events

  let hasFlush = events.contains(where: \.isFlush)

  expectNoDifference(result, .denied(.disabledByConfiguration))
  #expect(!hasFlush)
}

@Test(.timeLimit(.minutes(1)))
func `enabled user-initiated clipboard write emits OSC 52 bytes once`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let write = ClipboardWrite(selection: .clipboard, text: "Layer 2")
  let expectedBytes = ControlSequence.copyToClipboard(write).bytes
  let session = await makeSession(
    device,
    clipboardWriting: .enabled(.default)
  )

  let result = try await session.copyToClipboard(
    "Layer 2",
    selection: .clipboard,
    intent: .userInitiated
  )

  let events = await device.events

  expectNoDifference(result, .sent(bytesWritten: expectedBytes.count))
  expectNoDifference(events, [.flush(expectedBytes)])
}

@Test(.timeLimit(.minutes(1)))
func `package clipboard seam denies writes without explicit user intent`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let write = ClipboardWrite(text: "requires intent")
  let session = await makeSession(
    device,
    clipboardWriting: .enabled(.default)
  )

  let result = try await session.clipboardWrite(write, intent: nil)

  let events = await device.events

  let hasFlush = events.contains(where: \.isFlush)

  expectNoDifference(result, .denied(.missingUserIntent))
  #expect(!hasFlush)
}

@Test(.timeLimit(.minutes(1)))
func `clipboard policy rejects disallowed primary selection`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let policy = ClipboardWritePolicy(allowedTargets: [.clipboard])
  let session = await makeSession(
    device,
    clipboardWriting: .enabled(policy)
  )

  let result = try await session.copyToClipboard(
    "primary",
    selection: .primary,
    intent: .userInitiated
  )

  let events = await device.events

  let hasFlush = events.contains(where: \.isFlush)

  expectNoDifference(result, .denied(.selectionNotAllowed(.primary)))
  #expect(!hasFlush)
}

@Test(.timeLimit(.minutes(1)))
func `clipboard payload at limit sends and one byte over limit is denied`() async throws {
  let allowedDevice = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let deniedDevice = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let policy = ClipboardWritePolicy(maximumPayloadBytes: 3)
  let allowedWrite = ClipboardWrite(bytes: [0x41, 0x42, 0x43])
  let expectedBytes = ControlSequence.copyToClipboard(allowedWrite).bytes
  let allowedSession = await makeSession(
    allowedDevice,
    clipboardWriting: .enabled(policy)
  )
  let deniedSession = await makeSession(
    deniedDevice,
    clipboardWriting: .enabled(policy)
  )

  let allowedResult = try await allowedSession.copyToClipboard(
    [0x41, 0x42, 0x43],
    intent: .userInitiated
  )
  let deniedResult = try await deniedSession.copyToClipboard(
    [0x41, 0x42, 0x43, 0x44],
    intent: .userInitiated
  )

  let allowedEvents = await allowedDevice.events
  let deniedEvents = await deniedDevice.events

  let deniedHasFlush = deniedEvents.contains(where: \.isFlush)

  expectNoDifference(allowedResult, .sent(bytesWritten: expectedBytes.count))
  expectNoDifference(allowedEvents, [.flush(expectedBytes)])
  expectNoDifference(
    deniedResult,
    .denied(.payloadTooLarge(actualBytes: 4, maximumBytes: 3))
  )
  #expect(!deniedHasFlush)
}

@Test(.timeLimit(.minutes(1)))
func `clipboard write limit is the policy's, and none where it denies every write`()
  async throws
{
  let modes: [ClipboardWriteMode] = [
    .disabled,
    .enabled(ClipboardWritePolicy(maximumPayloadBytes: 3)),
    .enabled(ClipboardWritePolicy(maximumPayloadBytes: 3, allowedTargets: [.primary])),
    .enabled(
      ClipboardWritePolicy(maximumPayloadBytes: 3, allowsNestedTerminalPassthrough: true)),
  ]
  func limits(in environment: [String: String]) async throws -> [Int?] {
    var limits: [Int?] = []
    for mode in modes {
      let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
      let limit = try await TerminalSession.withApplicationTerminal(
        configuration: TerminalApplicationConfiguration(clipboardWriting: mode),
        io: PlatformIO(terminalDevice: await device.terminalDevice),
        environment: environment
      ) { $0.clipboardWriteLimit }
      limits.append(limit)
    }
    return limits
  }

  let plain = try await limits(in: [:])
  let nested = try await limits(in: ["TMUX": "/private/tmp/tmux-501/default,123,0"])

  expectNoDifference(plain, [nil, 3, nil, 3])
  expectNoDifference(nested, [nil, nil, nil, 3])
}

@Test(.timeLimit(.minutes(1)), arguments: clipboardNestedTerminalCases)
private func `nested clipboard writes require explicit passthrough`(
  _ testCase: ClipboardNestedTerminalCase
) async throws {
  let write = ClipboardWrite(text: "nested")
  let expectedBytes = ControlSequence.copyToClipboard(write).bytes
  let deniedDevice = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let deniedIO = PlatformIO(terminalDevice: await deniedDevice.terminalDevice)
  let deniedConfiguration = TerminalApplicationConfiguration(
    clipboardWriting: .enabled(.default)
  )

  let deniedResult = try await TerminalSession.withApplicationTerminal(
    configuration: deniedConfiguration,
    io: deniedIO,
    environment: testCase.environment
  ) { session in
    try await session.copyToClipboard("nested", intent: .userInitiated)
  }

  let deniedEvents = await deniedDevice.events
  let deniedWroteExpectedBytes = deniedEvents.contains { $0.flushBytes == expectedBytes }

  expectNoDifference(
    deniedResult,
    .denied(.nestedTerminalRequiresExplicitPassthrough(testCase.identity))
  )
  #expect(!deniedWroteExpectedBytes)

  let allowedDevice = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let allowedIO = PlatformIO(terminalDevice: await allowedDevice.terminalDevice)
  let allowedPolicy = ClipboardWritePolicy(allowsNestedTerminalPassthrough: true)
  let allowedConfiguration = TerminalApplicationConfiguration(
    clipboardWriting: .enabled(allowedPolicy)
  )

  let allowedResult = try await TerminalSession.withApplicationTerminal(
    configuration: allowedConfiguration,
    io: allowedIO,
    environment: testCase.environment
  ) { session in
    try await session.copyToClipboard("nested", intent: .userInitiated)
  }

  let allowedEvents = await allowedDevice.events
  expectNoDifference(allowedResult, .sent(bytesWritten: expectedBytes.count))
  #expect(allowedEvents.filter { $0.flushBytes == expectedBytes }.count == 1)
}

@Test(.timeLimit(.minutes(1)), arguments: clipboardNestedCapabilityCases)
private func `nested clipboard capability hints require explicit passthrough`(
  _ testCase: ClipboardNestedCapabilityCase
) async throws {
  let write = ClipboardWrite(text: "nested")
  let expectedBytes = ControlSequence.copyToClipboard(write).bytes
  let deniedDevice = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let allowedDevice = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let deniedSession = await makeSession(
    deniedDevice,
    capabilities: testCase.capabilities,
    clipboardWriting: .enabled(.default)
  )
  let allowedPolicy = ClipboardWritePolicy(allowsNestedTerminalPassthrough: true)
  let allowedSession = await makeSession(
    allowedDevice,
    capabilities: testCase.capabilities,
    clipboardWriting: .enabled(allowedPolicy)
  )

  let deniedResult = try await deniedSession.copyToClipboard(
    "nested",
    intent: .userInitiated
  )
  let allowedResult = try await allowedSession.copyToClipboard(
    "nested",
    intent: .userInitiated
  )

  let deniedEvents = await deniedDevice.events
  let allowedEvents = await allowedDevice.events

  let deniedHasFlush = deniedEvents.contains(where: \.isFlush)

  expectNoDifference(
    deniedResult,
    .denied(.nestedTerminalRequiresExplicitPassthrough(testCase.capabilities.identity))
  )
  #expect(!deniedHasFlush)
  expectNoDifference(allowedResult, .sent(bytesWritten: expectedBytes.count))
  expectNoDifference(allowedEvents, [.flush(expectedBytes)])
}

@Test(.timeLimit(.minutes(1)))
func `SSH-only environment allows clipboard writes`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let write = ClipboardWrite(text: "ssh")
  let expectedBytes = ControlSequence.copyToClipboard(write).bytes
  let configuration = TerminalApplicationConfiguration(
    clipboardWriting: .enabled(.default)
  )

  let result = try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: io,
    environment: [
      "SSH_CONNECTION": "192.0.2.1 50000 192.0.2.2 22",
      "SSH_TTY": "/dev/ttys001",
    ]
  ) { session in
    try await session.copyToClipboard("ssh", intent: .userInitiated)
  }

  let events = await device.events

  expectNoDifference(result, .sent(bytesWritten: expectedBytes.count))
  #expect(events.filter { $0.flushBytes == expectedBytes }.count == 1)
}

@Test(.timeLimit(.minutes(1)))
func `clipboard write does not invalidate rendered frame cache`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let write = ClipboardWrite(text: "copy")
  let expectedClipboardBytes = ControlSequence.copyToClipboard(write).bytes
  let session = await makeSession(
    device,
    synchronizedOutput: .disabled,
    clipboardWriting: .enabled(.default)
  )

  try await session.draw { frame in
    frame.write("x", at: TerminalPosition(column: 0, row: 0))
  }
  let result = try await session.copyToClipboard("copy", intent: .userInitiated)
  try await session.draw { frame in
    frame.write("x", at: TerminalPosition(column: 0, row: 0))
  }

  let flushes = await device.events.filter(\.isFlush).map(\.flushBytes)
  let clipboardFlush = try #require(flushes.dropFirst().first)
  let secondDrawFlush = try #require(flushes.last)

  expectNoDifference(result, .sent(bytesWritten: expectedClipboardBytes.count))
  #expect(flushes.count == 3)
  #expect(clipboardFlush == expectedClipboardBytes)
  #expect(secondDrawFlush == Array("\u{1B}[0m\u{1B}[?25l".utf8))
}

@Test(.timeLimit(.minutes(1)))
func `application configuration stores synchronized output policy`() {
  let configuration = TerminalApplicationConfiguration(
    modes: [.rawMode],
    synchronizedOutput: .disabled
  )

  expectNoDifference(configuration.modes, [.rawMode])
  expectNoDifference(configuration.synchronizedOutput, .disabled)
}

@Test(.timeLimit(.minutes(1)))
func `app terminal enables kitty keyboard when requested`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let configuration = TerminalApplicationConfiguration(
    modes: applicationModes(including: [.mouseTracking(.anyEvent), .kittyKeyboard])
  )

  try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: io
  ) { _ in }

  let events = await device.events
  #expect(
    terminalSessionEventLog(events) == """
      enterRawMode
      enterAltScreen
      flush: enableBracketedPaste(true)
      flush: enableFocusTracking(true)
      flush: enableMouseTracking(anyEvent)
      flush: pushKittyKeyboard
      flush: cursorVisible(true)
      flush: deleteKittyGraphicsAll
      flush: popKittyKeyboard
      flush: disableMouseTracking
      flush: enableFocusTracking(false)
      flush: enableBracketedPaste(false)
      exitAltScreen
      exitRawMode
      """
  )
}

@Test(.timeLimit(.minutes(1)))
func `application terminal rethrows body error after cleanup`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)

  await #expect(throws: TerminalSessionTestError.bodyFailed) {
    try await TerminalSession.withApplicationTerminal(
      configuration: .default,
      io: io,
      environment: [:]
    ) { _ in
      throw TerminalSessionTestError.bodyFailed
    }
  }

  let events = await device.events
  #expect(
    terminalSessionEventLog(events) == """
      enterRawMode
      enterAltScreen
      flush: enableBracketedPaste(true)
      flush: enableFocusTracking(true)
      flush: cursorVisible(true)
      flush: deleteKittyGraphicsAll
      flush: enableFocusTracking(false)
      flush: enableBracketedPaste(false)
      exitAltScreen
      exitRawMode
      """
  )
}

@Test(.timeLimit(.minutes(1)))
func `probe failure exits before application body`() async throws {
  let device = LifecycleFailureTerminalDevice(failures: [.probe])
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let configuration = TerminalApplicationConfiguration(capabilityDetection: .active)
  var bodyRan = false

  await #expect(throws: LifecycleFailureTerminalDevice.Failure.probe) {
    try await TerminalSession.withApplicationTerminal(
      configuration: configuration,
      io: io,
      environment: [:]
    ) { _ in
      bodyRan = true
    }
  }

  let events = await device.events

  #expect(!bodyRan)
  expectNoDifference(
    Array(events.prefix(4)),
    [
      .enterRawMode, .enterAltScreen, .flush(colorSchemeNotificationsEnableBytes),
      .flush(privateModeStatusProbeBytes),
    ]
  )
  #expect(events.contains(.exitAltScreen))
  #expect(events.contains(.exitRawMode))
  #expect(!events.contains(.flush(bracketedPasteEnableBytes)))
}

@Test(.timeLimit(.minutes(1)))
func `initial application mode failure exits before application body`() async throws {
  let device = LifecycleFailureTerminalDevice(failures: [.applicationMode])
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  var bodyRan = false

  await #expect(throws: LifecycleFailureTerminalDevice.Failure.applicationMode) {
    try await TerminalSession.withApplicationTerminal(
      configuration: .default,
      io: io,
      environment: [:]
    ) { _ in
      bodyRan = true
    }
  }

  let events = await device.events

  #expect(!bodyRan)
  expectNoDifference(
    Array(events.prefix(3)),
    [.enterRawMode, .enterAltScreen, .flush(bracketedPasteEnableBytes)]
  )
  #expect(events.contains(.exitAltScreen))
  #expect(events.contains(.exitRawMode))
}

@Test(.timeLimit(.minutes(1)))
func `body error remains primary when cursor restoration and exit fail`() async throws {
  let device = LifecycleFailureTerminalDevice(failures: [.cursorRestore, .exitRawMode])
  let io = PlatformIO(terminalDevice: await device.terminalDevice)

  await #expect(throws: TerminalSessionTestError.bodyFailed) {
    try await TerminalSession.withApplicationTerminal(
      configuration: .default,
      io: io,
      environment: [:]
    ) { _ in
      throw TerminalSessionTestError.bodyFailed
    }
  }

  let events = await device.events

  #expect(events.contains(.flush(cursorVisibleBytes)))
  #expect(events.contains(.exitRawMode))
}

@Test(.timeLimit(.minutes(1)))
func `cursor restoration error remains primary after exit failure`() async throws {
  let device = LifecycleFailureTerminalDevice(failures: [.cursorRestore, .exitRawMode])
  let io = PlatformIO(terminalDevice: await device.terminalDevice)

  await #expect(throws: LifecycleFailureTerminalDevice.Failure.cursorRestore) {
    try await TerminalSession.withApplicationTerminal(
      configuration: .default,
      io: io,
      environment: [:]
    ) { _ in }
  }

  let events = await device.events

  #expect(events.contains(.exitRawMode))
}

@Test(.timeLimit(.minutes(1)))
func `cancelled body still exits raw mode and the alternate screen`() async throws {
  let device = LifecycleFailureTerminalDevice(failures: [])
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let bodyGate = AsyncEventBuffer<Int>()
  let application = Task {
    try await TerminalSession.withApplicationTerminal(
      configuration: .default,
      io: io,
      environment: [:]
    ) { _ in
      _ = try await bodyGate.next()
    }
  }

  await waitUntil("the body is suspended on its gate") {
    await bodyGate.waiterCount == 1
  }
  application.cancel()
  await #expect(throws: CancellationError.self) {
    try await application.value
  }

  let events = await device.events
  #expect(events.contains(.flush(cursorVisibleBytes)))
  #expect(events.contains(.exitAltScreen))
  #expect(events.contains(.exitRawMode))
}

@Test(.timeLimit(.minutes(1)))
func `body that returns after its task is cancelled still exits terminal modes`()
  async throws
{
  let device = LifecycleFailureTerminalDevice(failures: [])
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let application = Task {
    try await TerminalSession.withApplicationTerminal(
      configuration: .default,
      io: io,
      environment: [:]
    ) { _ in
      withUnsafeCurrentTask { $0?.cancel() }
      return "done"
    }
  }

  let result = try await application.value

  let events = await device.events
  expectNoDifference(result, "done")
  #expect(events.contains(.flush(cursorVisibleBytes)))
  #expect(events.contains(.exitAltScreen))
  #expect(events.contains(.exitRawMode))
}

@Test(.timeLimit(.minutes(1)))
func `session calls after the scoped teardown throw without writing`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let configuration = TerminalApplicationConfiguration(
    clipboardWriting: .enabled(.default),
    cursorStyling: .enabled(default: nil)
  )
  let session = try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: io,
    environment: [:]
  ) { session in
    session
  }
  let eventsAfterTeardown = await device.events

  await #expect(throws: TerminalSessionError.closed) {
    try await session.setMouseTracking(.anyEvent)
  }
  await #expect(throws: TerminalSessionError.closed) {
    try await session.draw { frame in
      frame.write("x", at: TerminalPosition(column: 0, row: 0))
    }
  }
  await #expect(throws: TerminalSessionError.closed) {
    try await session.transmitImage(
      KittyGraphicsTransmission(
        id: KittyImageID(rawValue: 7),
        format: .rgb(width: 1, height: 1),
        data: [0xFF, 0x00, 0x00]
      )
    )
  }
  await #expect(throws: TerminalSessionError.closed) {
    try await session.deleteImages(
      .placement(KittyImageID(rawValue: 7), KittyPlacementID(rawValue: 9))
    )
  }
  await #expect(throws: TerminalSessionError.closed) {
    try await session.copyToClipboard("late", intent: .userInitiated)
  }
  await #expect(throws: TerminalSessionError.closed) {
    try await session.setCursorStyle(CursorStyle(shape: .steadyBar))
  }
  await #expect(throws: TerminalSessionError.closed) {
    try await session.setFocusEvents(false)
  }
  await #expect(throws: TerminalSessionError.closed) {
    try await session.setKeyboardProtocol(.kittyRequired)
  }

  let events = await device.events
  expectNoDifference(events, eventsAfterTeardown)
}

@Test(.timeLimit(.minutes(1)))
func `app terminal keeps Kitty off for passive Ghostty`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let configuration = TerminalApplicationConfiguration(
    capabilityDetection: .passive,
    enableBracketedPaste: true,
    enableFocusEvents: true,
    mouseTracking: .disabled,
    keyboardProtocol: .kittyIfAvailable,
    hyperlinkRendering: .enabled,
    synchronizedOutput: .enabled
  )

  let observed = try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: io,
    environment: [
      "TERM_PROGRAM": "Ghostty",
      "TERM_PROGRAM_VERSION": "1.3.2",
    ]
  ) { session in
    (session.capabilities, session.enabledProtocolModes)
  }

  expectNoDifference(
    observed.0,
    TerminalCapabilities(
      bracketedPaste: .unknown,
      focusEvents: .unknown,
      mouseTracking: .unknown,
      kittyGraphics: .unknown,
      kittyKeyboard: .unknown,
      osc8Hyperlinks: .notDetectable,
      synchronizedOutput: .unknown,
      color: .unknown,
      identity: TerminalIdentity(
        kind: .ghostty,
        source: .termProgram("Ghostty"),
        version: "1.3.2"
      ),
      isNested: false
    )
  )
  expectNoDifference(observed.1, applicationModes())
}

@Test(.timeLimit(.minutes(1)))
func `app terminal accepts dumb hints without kitty keyboard`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let configuration = TerminalApplicationConfiguration(
    capabilityDetection: .passive,
    enableBracketedPaste: true,
    enableFocusEvents: true,
    mouseTracking: .disabled,
    keyboardProtocol: .kittyIfAvailable,
    hyperlinkRendering: .enabled,
    synchronizedOutput: .enabled
  )

  let result = try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: io,
    environment: ["TERM": "dumb"]
  ) { _ in
    "started"
  }

  let events = await device.events

  expectNoDifference(result, "started")
  #expect(
    terminalSessionEventLog(events) == """
      enterRawMode
      enterAltScreen
      flush: enableBracketedPaste(true)
      flush: enableFocusTracking(true)
      flush: cursorVisible(true)
      flush: deleteKittyGraphicsAll
      flush: enableFocusTracking(false)
      flush: enableBracketedPaste(false)
      exitAltScreen
      exitRawMode
      """
  )
}

@Test(.timeLimit(.minutes(1)))
func `active app terminal probes without enabling Kitty keyboard`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let configuration = TerminalApplicationConfiguration(
    activeProbeTimeout: .zero,
    capabilityDetection: .active,
    enableBracketedPaste: true,
    enableFocusEvents: true,
    mouseTracking: .disabled,
    keyboardProtocol: .kittyIfAvailable,
    hyperlinkRendering: .enabled,
    synchronizedOutput: .enabled
  )

  let observed = try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: io,
    environment: [
      "TERM_PROGRAM": "Ghostty",
      "TERM_PROGRAM_VERSION": "1.3.2",
    ]
  ) { session in
    (session.capabilities, session.enabledProtocolModes)
  }

  let events = await device.events

  expectNoDifference(
    observed.0,
    TerminalCapabilities(
      bracketedPaste: .unknown,
      focusEvents: .unknown,
      mouseTracking: .unknown,
      kittyGraphics: .unknown,
      kittyKeyboard: .unknown,
      osc8Hyperlinks: .notDetectable,
      synchronizedOutput: .unknown,
      color: .unknown,
      identity: TerminalIdentity(
        kind: .ghostty,
        source: .termProgram("Ghostty"),
        version: "1.3.2"
      ),
      isNested: false
    )
  )
  expectNoDifference(
    observed.1,
    applicationModes(including: [.colorSchemeNotifications])
  )
  #expect(
    terminalSessionEventLog(events) == """
      enterRawMode
      enterAltScreen
      flush: enableColorSchemeNotifications(true)
      flush: privateModeStatusProbes
      flush: colorRoundProbe
      flush: enableBracketedPaste(true)
      flush: enableFocusTracking(true)
      flush: cursorVisible(true)
      flush: deleteKittyGraphicsAll
      flush: enableFocusTracking(false)
      flush: enableBracketedPaste(false)
      flush: enableColorSchemeNotifications(false)
      exitAltScreen
      exitRawMode
      """
  )
}

@Test(.timeLimit(.minutes(1)))
func `app terminal resolves intent any-event mouse and enables tracking`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let configuration = TerminalApplicationConfiguration(
    capabilityDetection: .disabled,
    mouseTracking: .anyEvent,
    keyboardProtocol: .legacyOnly
  )

  let enabledModes = try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: io
  ) { session in
    session.enabledProtocolModes
  }

  let events = await device.events

  expectNoDifference(
    enabledModes,
    applicationModes(including: [.mouseTracking(.anyEvent)])
  )
  #expect(
    terminalSessionEventLog(events) == """
      enterRawMode
      enterAltScreen
      flush: enableBracketedPaste(true)
      flush: enableFocusTracking(true)
      flush: enableMouseTracking(anyEvent)
      flush: cursorVisible(true)
      flush: deleteKittyGraphicsAll
      flush: disableMouseTracking
      flush: enableFocusTracking(false)
      flush: enableBracketedPaste(false)
      exitAltScreen
      exitRawMode
      """
  )
}

@Test(.timeLimit(.minutes(1)))
func `app terminal enables button-event mouse when requested`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let configuration = TerminalApplicationConfiguration(
    modes: applicationModes(including: [.mouseTracking(.buttonEvents)])
  )

  try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: io
  ) { _ in }

  let events = await device.events
  #expect(
    terminalSessionEventLog(events) == """
      enterRawMode
      enterAltScreen
      flush: enableBracketedPaste(true)
      flush: enableFocusTracking(true)
      flush: enableMouseTracking(buttonEvents)
      flush: cursorVisible(true)
      flush: deleteKittyGraphicsAll
      flush: disableMouseTracking
      flush: enableFocusTracking(false)
      flush: enableBracketedPaste(false)
      exitAltScreen
      exitRawMode
      """
  )
}

@Test(.timeLimit(.minutes(1)))
func `app terminal enables any-event mouse when requested`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let configuration = TerminalApplicationConfiguration(
    modes: applicationModes(including: [.mouseTracking(.anyEvent)])
  )

  try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: io
  ) { _ in }

  let events = await device.events
  #expect(
    terminalSessionEventLog(events) == """
      enterRawMode
      enterAltScreen
      flush: enableBracketedPaste(true)
      flush: enableFocusTracking(true)
      flush: enableMouseTracking(anyEvent)
      flush: cursorVisible(true)
      flush: deleteKittyGraphicsAll
      flush: disableMouseTracking
      flush: enableFocusTracking(false)
      flush: enableBracketedPaste(false)
      exitAltScreen
      exitRawMode
      """
  )
}

@Test(.timeLimit(.minutes(1)))
func `app terminal normalizes mouse granularities to any-event`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let configuration = TerminalApplicationConfiguration(
    modes: applicationModes(
      including: [.mouseTracking(.buttonEvents), .mouseTracking(.anyEvent)]
    )
  )

  try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: io
  ) { _ in }

  let events = await device.events
  #expect(
    terminalSessionEventLog(events) == """
      enterRawMode
      enterAltScreen
      flush: enableBracketedPaste(true)
      flush: enableFocusTracking(true)
      flush: enableMouseTracking(anyEvent)
      flush: cursorVisible(true)
      flush: deleteKittyGraphicsAll
      flush: disableMouseTracking
      flush: enableFocusTracking(false)
      flush: enableBracketedPaste(false)
      exitAltScreen
      exitRawMode
      """
  )
}

@Test(.timeLimit(.minutes(1)))
func `draw writes rendered frame and flushes once`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let session = await makeSession(device)

  let result = try await session.draw { frame in
    frame.write("Hi", at: TerminalPosition(column: 0, row: 0))
    return 42
  }

  let bytes = await device.bytes
  let events = await device.events

  expectNoDifference(result, 42)
  #expect(!bytes.isEmpty)
  expectNoDifference(events.filter(\.isFlush).count, 1)
}

@Test(.timeLimit(.minutes(1)))
func `overlapping draws diff against the frame the terminal received`() async throws {
  let size = TerminalSize(columns: 2, rows: 1)
  let device = SuspendingWriteTerminalDevice(size: size)
  let session = TerminalSession(
    io: PlatformIO(terminalDevice: await device.terminalDevice),
    synchronizedOutput: .disabled
  )
  try await session.draw { _ in }

  await device.suspendNextWrite()
  let firstDraw = Task {
    try await session.draw { frame in
      frame.write("A", at: TerminalPosition(column: 0, row: 0))
    }
  }
  await device.waitForSuspension()
  let secondDraw = Task {
    try await session.draw { _ in }
  }
  await waitUntil("the second draw is queued behind the suspended flush") {
    await session.queuedDrawCount == 1
  }
  await device.resumeSuspendedWrite()
  try await firstDraw.value
  try await secondDraw.value

  let referenceDevice = InMemoryTerminalDevice(size: size)
  let referenceSession = TerminalSession(
    io: PlatformIO(terminalDevice: await referenceDevice.terminalDevice),
    synchronizedOutput: .disabled
  )
  try await referenceSession.draw { _ in }
  try await referenceSession.draw { frame in
    frame.write("A", at: TerminalPosition(column: 0, row: 0))
  }
  try await referenceSession.draw { _ in }

  let output = await device.bytes
  let expectedOutput = await referenceDevice.bytes
  expectNoDifference(output, expectedOutput)
}

@Test(.timeLimit(.minutes(1)))
func `draw uses session no-color capability for rendered output`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let session = TerminalSession(
    io: PlatformIO(terminalDevice: await device.terminalDevice),
    synchronizedOutput: .disabled,
    capabilities: TerminalCapabilities(color: .noColor)
  )

  try await session.draw { frame in
    frame.write(
      "R",
      at: TerminalPosition(column: 0, row: 0),
      style: Style(foreground: .rgb(255, 0, 0))
    )
  }

  let bytes = await device.bytes

  let expected = Array(
    "\u{1B}[2J\u{1B}[1;1H\u{1B}[0mR\u{1B}[0m\u{1B}[?25l".utf8
  )
  #expect(bytes == expected)
}

@Test(.timeLimit(.minutes(1)))
func `session threads explicit baseline underline rendering to drawing`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 1))
  let session = TerminalSession(
    io: PlatformIO(terminalDevice: await device.terminalDevice),
    synchronizedOutput: .disabled,
    underlineRendering: .baseline
  )

  let underlineRendering = await session.underlineRendering
  expectNoDifference(underlineRendering, .baseline)

  try await session.draw { frame in
    frame.write(
      "D",
      at: TerminalPosition(column: 0, row: 0),
      style: Style(underlineStyle: .double, underlineColor: .indexed(196))
    )
    frame.write(
      "C",
      at: TerminalPosition(column: 1, row: 0),
      style: Style(underlineStyle: .curly, underlineColor: .indexed(196))
    )
    frame.write(
      "O",
      at: TerminalPosition(column: 2, row: 0),
      style: Style(underlineStyle: .dotted, underlineColor: .indexed(196))
    )
    frame.write(
      "H",
      at: TerminalPosition(column: 3, row: 0),
      style: Style(underlineStyle: .dashed, underlineColor: .indexed(196))
    )
  }

  let bytes = await device.bytes
  let expected = Array(
    "\u{1B}[2J\u{1B}[1;1H\u{1B}[0m\u{1B}[4mDCOH\u{1B}[0m\u{1B}[?25l".utf8
  )

  #expect(bytes == expected)
}

@Test(.timeLimit(.minutes(1)))
func `session defaults to extended underline rendering and exact bytes`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let session = TerminalSession(
    io: PlatformIO(terminalDevice: await device.terminalDevice),
    synchronizedOutput: .disabled,
    capabilities: TerminalCapabilities(color: .indexed256)
  )

  let underlineRendering = await session.underlineRendering
  expectNoDifference(underlineRendering, .extended)

  try await session.draw { frame in
    frame.write(
      "C",
      at: TerminalPosition(column: 0, row: 0),
      style: Style(underlineStyle: .curly, underlineColor: .indexed(196))
    )
  }

  let bytes = await device.bytes
  let expected = Array(
    "\u{1B}[2J\u{1B}[1;1H\u{1B}[0m\u{1B}[58:5:196m\u{1B}[4:3mC\u{1B}[0m\u{1B}[?25l".utf8
  )

  #expect(bytes == expected)
}

@Test(.timeLimit(.minutes(1)))
func `application terminal threads custom underline rendering to session`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let underlineRendering = UnderlineRenderingPolicy(style: .singleOnly, color: .emit)
  let configuration = TerminalApplicationConfiguration(
    underlineRendering: underlineRendering)

  let observed = try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: PlatformIO(terminalDevice: await device.terminalDevice),
    environment: ["TERM_PROGRAM": "Apple_Terminal"]
  ) { session in
    session.underlineRendering
  }

  expectNoDifference(observed, underlineRendering)
}

@Test(.timeLimit(.minutes(1)))
func `runtime underline change repaints unchanged frame exactly`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let session = TerminalSession(
    io: PlatformIO(terminalDevice: await device.terminalDevice),
    synchronizedOutput: .disabled,
    capabilities: TerminalCapabilities(color: .indexed256)
  )

  try await session.draw { frame in
    frame.write(
      "C",
      at: TerminalPosition(column: 0, row: 0),
      style: Style(underlineStyle: .curly, underlineColor: .indexed(196))
    )
  }
  await session.setUnderlineRendering(.baseline)
  try await session.draw { frame in
    frame.write(
      "C",
      at: TerminalPosition(column: 0, row: 0),
      style: Style(underlineStyle: .curly, underlineColor: .indexed(196))
    )
  }

  let policy = await session.underlineRendering
  let flushes = await device.events.filter(\.isFlush).map(\.flushBytes)
  let extended = Array(
    "\u{1B}[2J\u{1B}[1;1H\u{1B}[0m\u{1B}[58:5:196m\u{1B}[4:3mC\u{1B}[0m\u{1B}[?25l".utf8
  )
  let baseline = Array(
    "\u{1B}[2J\u{1B}[1;1H\u{1B}[0m\u{1B}[4mC\u{1B}[0m\u{1B}[?25l".utf8
  )

  expectNoDifference(policy, .baseline)
  expectNoDifference(flushes, [extended, baseline])
}

@Test(.timeLimit(.minutes(1)))
func `runtime underline axes emit exact mixed bytes`() async throws {
  let styleDevice = InMemoryTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let colorDevice = InMemoryTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let styleSession = TerminalSession(
    io: PlatformIO(terminalDevice: await styleDevice.terminalDevice),
    synchronizedOutput: .disabled,
    capabilities: TerminalCapabilities(color: .indexed256)
  )
  let colorSession = TerminalSession(
    io: PlatformIO(terminalDevice: await colorDevice.terminalDevice),
    synchronizedOutput: .disabled,
    capabilities: TerminalCapabilities(color: .indexed256)
  )
  let styleOnly = UnderlineRenderingPolicy(style: .singleOnly, color: .emit)
  let colorOnly = UnderlineRenderingPolicy(style: .preserveVariants, color: .omit)

  await styleSession.setUnderlineRendering(styleOnly)
  await colorSession.setUnderlineRendering(colorOnly)
  try await styleSession.draw { frame in
    frame.write(
      "C",
      at: TerminalPosition(column: 0, row: 0),
      style: Style(underlineStyle: .curly, underlineColor: .indexed(196))
    )
  }
  try await colorSession.draw { frame in
    frame.write(
      "C",
      at: TerminalPosition(column: 0, row: 0),
      style: Style(underlineStyle: .curly, underlineColor: .indexed(196))
    )
  }

  let stylePolicy = await styleSession.underlineRendering
  let colorPolicy = await colorSession.underlineRendering
  let styleFlushes = await styleDevice.events.filter(\.isFlush).map(\.flushBytes)
  let colorFlushes = await colorDevice.events.filter(\.isFlush).map(\.flushBytes)
  let expectedStyleOnly = Array(
    "\u{1B}[2J\u{1B}[1;1H\u{1B}[0m\u{1B}[58:5:196m\u{1B}[4mC\u{1B}[0m\u{1B}[?25l".utf8
  )
  let expectedColorOnly = Array(
    "\u{1B}[2J\u{1B}[1;1H\u{1B}[0m\u{1B}[4:3mC\u{1B}[0m\u{1B}[?25l".utf8
  )

  expectNoDifference(stylePolicy, styleOnly)
  expectNoDifference(colorPolicy, colorOnly)
  expectNoDifference(styleFlushes, [expectedStyleOnly])
  expectNoDifference(colorFlushes, [expectedColorOnly])
}

@Test(.timeLimit(.minutes(1)))
func `equal runtime underline policy does not repaint`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let session = TerminalSession(
    io: PlatformIO(terminalDevice: await device.terminalDevice),
    synchronizedOutput: .disabled,
    capabilities: TerminalCapabilities(color: .indexed256)
  )

  try await session.draw { frame in
    frame.write(
      "C",
      at: TerminalPosition(column: 0, row: 0),
      style: Style(underlineStyle: .curly, underlineColor: .indexed(196))
    )
  }
  await session.setUnderlineRendering(.extended)
  try await session.draw { frame in
    frame.write(
      "C",
      at: TerminalPosition(column: 0, row: 0),
      style: Style(underlineStyle: .curly, underlineColor: .indexed(196))
    )
  }

  let flushes = await device.events.filter(\.isFlush).map(\.flushBytes)
  let initialFrame = Array(
    "\u{1B}[2J\u{1B}[1;1H\u{1B}[0m\u{1B}[58:5:196m\u{1B}[4:3mC\u{1B}[0m\u{1B}[?25l".utf8
  )
  let unchangedFrame = Array("\u{1B}[0m\u{1B}[?25l".utf8)

  expectNoDifference(flushes, [initialFrame, unchangedFrame])
}

@Test(.timeLimit(.minutes(1)))
func `NO_COLOR pins output without overwriting color evidence`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let configuration = TerminalApplicationConfiguration(
    capabilityDetection: .passive,
    colorCapability: .force(.truecolor)
  )

  let observed = try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: io,
    environment: ["COLORTERM": "truecolor", "NO_COLOR": "1"]
  ) { session in
    try await session.draw { frame in
      frame.write(
        "R",
        at: TerminalPosition(column: 0, row: 0),
        style: Style(foreground: .rgb(255, 0, 0))
      )
    }
    return (
      session.capabilities.color,
      session.effectiveColorCapability,
      session.hasNoColorEnvironment,
      session.hasDumbTerminal
    )
  }

  let bytes = await device.bytes
  let truecolorPrefix = Array("\u{1B}[38;2;".utf8)

  expectNoDifference(observed.0, .truecolor)
  expectNoDifference(observed.1, .noColor)
  expectNoDifference(observed.2, true)
  expectNoDifference(observed.3, false)
  #expect(containsBytes(truecolorPrefix, in: bytes) == false)
}

@Test(.timeLimit(.minutes(1)))
func `runtime color changes repaint unchanged frames but equal policies do not`()
  async throws
{
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let session = TerminalSession(
    io: PlatformIO(terminalDevice: await device.terminalDevice),
    synchronizedOutput: .disabled,
    capabilities: TerminalCapabilities(color: .truecolor)
  )

  try await session.draw { frame in
    frame.write(
      "R",
      at: TerminalPosition(column: 0, row: 0),
      style: Style(foreground: .rgb(255, 0, 0))
    )
  }
  await session.setColorCapability(.force(.ansi16))
  try await session.draw { frame in
    frame.write(
      "R",
      at: TerminalPosition(column: 0, row: 0),
      style: Style(foreground: .rgb(255, 0, 0))
    )
  }
  await session.setColorCapability(.force(.ansi16))
  try await session.draw { frame in
    frame.write(
      "R",
      at: TerminalPosition(column: 0, row: 0),
      style: Style(foreground: .rgb(255, 0, 0))
    )
  }

  let flushes = await device.events.filter(\.isFlush).map(\.flushBytes)
  let effectiveColorCapability = await session.effectiveColorCapability
  let evidence = await session.capabilities.color

  expectNoDifference(effectiveColorCapability, .ansi16)
  expectNoDifference(evidence, .truecolor)
  #expect(containsBytes(Array("\u{1B}[2J".utf8), in: flushes[1]))
  #expect(containsBytes(Array("\u{1B}[38;2;".utf8), in: flushes[1]) == false)
  expectNoDifference(flushes[2], Array("\u{1B}[0m\u{1B}[?25l".utf8))
}

@Test(.timeLimit(.minutes(1)))
func `color policy pinned by NO_COLOR does not repaint unchanged frames`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let session = TerminalSession(
    io: PlatformIO(terminalDevice: await device.terminalDevice),
    synchronizedOutput: .disabled,
    capabilities: TerminalCapabilities(color: .truecolor),
    hasNoColorEnvironment: true
  )

  try await session.draw { frame in
    frame.write(
      "R",
      at: TerminalPosition(column: 0, row: 0),
      style: Style(foreground: .rgb(255, 0, 0))
    )
  }
  await session.setColorCapability(.force(.ansi16))
  try await session.draw { frame in
    frame.write(
      "R",
      at: TerminalPosition(column: 0, row: 0),
      style: Style(foreground: .rgb(255, 0, 0))
    )
  }

  let flushes = await device.events.filter(\.isFlush).map(\.flushBytes)
  let policy = await session.colorCapability
  let effectiveColorCapability = await session.effectiveColorCapability

  expectNoDifference(policy, .force(.ansi16))
  expectNoDifference(effectiveColorCapability, .noColor)
  expectNoDifference(flushes[1], Array("\u{1B}[0m\u{1B}[?25l".utf8))
}

@Test(.timeLimit(.minutes(1)))
func
  `runtime hyperlink rendering repaints unchanged cells and equal assignment does not`()
  async throws
{
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let session = TerminalSession(
    io: PlatformIO(terminalDevice: await device.terminalDevice),
    synchronizedOutput: .disabled
  )
  let hyperlink = try Hyperlink(uri: "https://example.com")

  try await session.draw { frame in
    frame.write(
      "L", at: TerminalPosition(column: 0, row: 0), style: Style(hyperlink: hyperlink))
  }
  await session.setHyperlinkRendering(.disabled)
  try await session.draw { frame in
    frame.write(
      "L", at: TerminalPosition(column: 0, row: 0), style: Style(hyperlink: hyperlink))
  }
  await session.setHyperlinkRendering(.disabled)
  try await session.draw { frame in
    frame.write(
      "L", at: TerminalPosition(column: 0, row: 0), style: Style(hyperlink: hyperlink))
  }

  let flushes = await device.events.filter(\.isFlush).map(\.flushBytes)
  let disabledHyperlinks = await session.hyperlinkRendering
  let osc8Open = Array("\u{1B}]8;;https://example.com\u{1B}\\".utf8)

  expectNoDifference(disabledHyperlinks, .disabled)
  #expect(containsBytes(Array("\u{1B}[2J".utf8), in: flushes[1]))
  #expect(containsBytes(osc8Open, in: flushes[1]) == false)
  expectNoDifference(flushes[2], Array("\u{1B}[0m\u{1B}[?25l".utf8))
}

@Test(.timeLimit(.minutes(1)))
func `draw commits runtime policies after delayed size resolution`() async throws {
  let device = DelayedSizeTerminalDevice()
  let session = TerminalSession(
    io: PlatformIO(terminalDevice: await device.terminalDevice),
    capabilities: TerminalCapabilities(color: .truecolor)
  )
  let hyperlink = try Hyperlink(uri: "https://example.com")
  let drawing = Task {
    try await session.draw { frame in
      frame.write(
        "R",
        at: TerminalPosition(column: 0, row: 0),
        style: Style(foreground: .rgb(255, 0, 0), hyperlink: hyperlink)
      )
    }
  }

  await device.waitForSizeRequest()
  await session.setColorCapability(.force(.ansi16))
  await session.setHyperlinkRendering(.disabled)
  await session.setSynchronizedOutput(.disabled)
  await device.resolveSize(TerminalSize(columns: 1, rows: 1))
  try await drawing.value

  let bytes = await device.bytes

  #expect(containsBytes(Array("\u{1B}[38;2;".utf8), in: bytes) == false)
  #expect(
    containsBytes(
      Array("\u{1B}]8;;https://example.com\u{1B}\\".utf8),
      in: bytes
    ) == false
  )
  #expect(bytes.starts(with: Array("\u{1B}[?2026h".utf8)) == false)
}

@Test(.timeLimit(.minutes(1)))
func `failed frame replays hyperlink close and synchronized exit first`() async throws {
  let device = PartialFailureTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let session = TerminalSession(
    io: PlatformIO(terminalDevice: await device.terminalDevice))
  let hyperlink = try Hyperlink(uri: "https://example.com")

  await #expect(throws: PlatformIOError.writeFailed(errno: .ioError)) {
    try await session.draw { frame in
      frame.write(
        "L", at: TerminalPosition(column: 0, row: 0), style: Style(hyperlink: hyperlink))
    }
  }
  await session.setSynchronizedOutput(.disabled)
  try await session.draw { frame in
    frame.write("Y", at: TerminalPosition(column: 0, row: 0))
  }

  let bytes = await device.bytes
  let hyperlinkClose = Array("\u{1B}]8;;\u{1B}\\".utf8)
  let syncExit = Array("\u{1B}[?2026l".utf8)
  let yIndex = try #require(bytes.firstIndex(of: 89))
  let hyperlinkCloseRange = try #require(firstByteRange(hyperlinkClose, in: bytes))
  let syncExitRange = try #require(firstByteRange(syncExit, in: bytes))

  #expect(hyperlinkCloseRange.lowerBound < yIndex)
  #expect(syncExitRange.lowerBound < yIndex)
}

@Test(.timeLimit(.minutes(1)))
func `every partial hyperlink frame offset replays close and synchronized exit first`()
  async throws
{
  let hyperlink = try Hyperlink(uri: "https://example.com")
  let referenceDevice = InMemoryTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let referenceSession = TerminalSession(
    io: PlatformIO(terminalDevice: await referenceDevice.terminalDevice)
  )
  try await referenceSession.draw { frame in
    frame.write(
      "L", at: TerminalPosition(column: 0, row: 0), style: Style(hyperlink: hyperlink))
  }
  let expectedFirstFrame = try #require(
    await referenceDevice.events.first(where: \.isFlush)?.flushBytes
  )
  let hyperlinkClose = Array("\u{1B}]8;;\u{1B}\\".utf8)
  let syncExit = Array("\u{1B}[?2026l".utf8)

  for failureOffset in expectedFirstFrame.indices {
    let device = OffsetFailureTerminalDevice(
      failureOffset: failureOffset,
      size: TerminalSize(columns: 1, rows: 1)
    )
    let session = TerminalSession(
      io: PlatformIO(terminalDevice: await device.terminalDevice))

    await #expect(throws: PlatformIOError.writeFailed(errno: .ioError)) {
      try await session.draw { frame in
        frame.write(
          "L",
          at: TerminalPosition(column: 0, row: 0),
          style: Style(hyperlink: hyperlink)
        )
      }
    }
    await session.setSynchronizedOutput(.disabled)
    try await session.draw { frame in
      frame.write("Y", at: TerminalPosition(column: 0, row: 0))
    }

    let bytes = await device.bytes
    let yIndex = try #require(bytes.firstIndex(of: 89))
    let hyperlinkCloseRange = try #require(firstByteRange(hyperlinkClose, in: bytes))
    let syncExitRange = try #require(firstByteRange(syncExit, in: bytes))
    #expect(bytes.starts(with: expectedFirstFrame))
    #expect(hyperlinkCloseRange.lowerBound < yIndex)
    #expect(syncExitRange.lowerBound < yIndex)
  }
}

@Test(.timeLimit(.minutes(1)))
func `next event returns first parsed input event`() async throws {
  let device = InMemoryTerminalDevice(inputBytes: [0x61])
  let session = await makeSession(device)

  let event = try await session.nextEvent()

  #expect(event == .key(Key(code: .character("a"))))
}

@Test(.timeLimit(.minutes(1)))
func `next event can be called repeatedly on one input stream`() async throws {
  let device = InMemoryTerminalDevice(inputBytes: [0x61, 0x62])
  let session = await makeSession(device)

  let first = try await session.nextEvent()
  let second = try await session.nextEvent()

  #expect(first == .key(Key(code: .character("a"))))
  #expect(second == .key(Key(code: .character("b"))))
}

@Test(.timeLimit(.minutes(1)))
func `events stream exposes parsed input events`() async throws {
  let device = InMemoryTerminalDevice(inputBytes: Array("\u{1B}[A".utf8))
  let session = await makeSession(device)
  var iterator = session.events.makeAsyncIterator()

  let event = await iterator.next()

  #expect(event == .key(Key(code: .up)))
}

@Test(.timeLimit(.minutes(1)))
func `events stream and next event share one input queue`() async throws {
  let device = InMemoryTerminalDevice(inputBytes: [0x61, 0x62])
  let session = await makeSession(device)
  var iterator = session.events.makeAsyncIterator()

  let streamed = await iterator.next()
  let next = try await session.nextEvent()

  expectNoDifference(streamed, .key(Key(code: .character("a"))))
  expectNoDifference(next, .key(Key(code: .character("b"))))
}

@Test(.timeLimit(.minutes(1)))
func `next event returns resize events from semantic stream`() async throws {
  let size = TerminalSize(columns: 80, rows: 24)
  let session = TerminalSession(
    io: PlatformIO(
      terminalDevice: TerminalDevice(
        bytes: { AsyncStream { _ in } },
        size: { TerminalSize(columns: 1, rows: 1) },
        sizeChanges: {
          AsyncStream { continuation in
            continuation.yield(size)
            continuation.finish()
          }
        },
        write: { $0.count }
      )
    )
  )
  await session.startInputPump()

  let event = try await session.nextEvent()

  #expect(event == .resize(size))
}

@Test(.timeLimit(.minutes(1)))
func `running input pump does not keep a released session alive`() async {
  let (bytes, continuation) = AsyncStream.makeStream(of: [UInt8].self)
  weak var releasedSession: TerminalSession?
  do {
    let session = TerminalSession(
      io: PlatformIO(
        terminalDevice: TerminalDevice(
          bytes: { bytes },
          size: { TerminalSize(columns: 1, rows: 1) },
          write: { $0.count }
        )
      )
    )
    await session.startInputPump()
    releasedSession = session
  }

  #expect(releasedSession == nil)
  continuation.finish()
}

@Test(.timeLimit(.minutes(1)))
func `pending event read cancellation preserves the next input`() async throws {
  let (bytes, continuation) = AsyncStream.makeStream(of: [UInt8].self)
  let session = TerminalSession(
    io: PlatformIO(
      terminalDevice: TerminalDevice(
        bytes: { bytes },
        size: { TerminalSize(columns: 1, rows: 1) },
        write: { $0.count }
      )
    )
  )
  await session.startInputPump()
  let pendingEvent = Task {
    try await session.nextEvent()
  }

  await waitUntil("the first read is waiting for input") {
    await session.pendingEventReadCount == 1
  }
  let pendingReads = await session.pendingEventReadCount
  expectNoDifference(pendingReads, 1)
  pendingEvent.cancel()
  await #expect(throws: CancellationError.self) {
    try await pendingEvent.value
  }

  continuation.yield([0x61])
  let event = try await session.nextEvent()

  #expect(event == .key(Key(code: .character("a"))))
}

@Test(.timeLimit(.minutes(1)))
func `event buffer cancellation preserves later values`() async throws {
  let buffer = AsyncEventBuffer<Int>()
  let pendingValue = Task {
    try await buffer.next()
  }

  await waitUntil("the read is waiting") {
    await buffer.waiterCount == 1
  }

  pendingValue.cancel()
  await #expect(throws: CancellationError.self) {
    try await pendingValue.value
  }

  await buffer.yield(42)
  let value = try await buffer.next()

  expectNoDifference(value, 42)
}

@Test(.timeLimit(.minutes(1)))
func `event buffer reads a waiting value before a deadline that has passed`() async throws
{
  let start = ContinuousClock.now
  let clock = TerminalSessionClock(
    now: { start },
    sleep: { _ in Issue.record("a deadline that has passed needs no sleep") })
  let buffer = AsyncEventBuffer<Int>()
  await buffer.yield(1)

  let first = try await buffer.next(until: start, on: clock)
  let second = try await buffer.next(until: start, on: clock)
  await buffer.finish()
  let third = try await buffer.next(until: start, on: clock)

  expectNoDifference([first, second, third], [.element(1), .timedOut, .finished])
}

@Test(.timeLimit(.minutes(1)))
func `event buffer wakes the read that waits, or the next one, once`() async throws {
  let clock = TerminalSessionClock(
    now: { ContinuousClock.now },
    sleep: { _ in Issue.record("a read without a deadline needs no sleep") })
  let buffer = AsyncEventBuffer<Int>()
  let waiting = Task { try await buffer.next(until: nil, on: clock) }
  await waitUntil("the read is waiting") {
    await buffer.waiterCount == 1
  }

  await buffer.wake()
  let first = try await waiting.value
  await buffer.wake()
  await buffer.wake()
  await buffer.yield(1)
  let second = try await buffer.next(until: nil, on: clock)
  let third = try await buffer.next(until: nil, on: clock)
  await buffer.yield(2)
  let fourth = try await buffer.next(until: nil, on: clock)
  await buffer.finish()
  await buffer.wake()
  let last = try await buffer.next(until: nil, on: clock)

  expectNoDifference(
    [first, second, third, fourth, last],
    [.woken, .element(1), .woken, .element(2), .finished])
}

@Test(.timeLimit(.minutes(1)))
func `event buffer hands a read that takes only values no wake`() async throws {
  let buffer = AsyncEventBuffer<Int>()
  let waiting = Task { try await buffer.next() }
  await waitUntil("the read is waiting") {
    await buffer.waiterCount == 1
  }

  await buffer.wake()
  await buffer.yield(1)

  let value = try await waiting.value
  expectNoDifference(value, 1)
}

/// Each round ends a read by its deadline while a value arrives from another task: the
/// value is that read's or the next one's.
@Test(.timeLimit(.minutes(1)))
func `event buffer keeps a value that arrives as the deadline passes`() async throws {
  let start = ContinuousClock.now
  let clock = TerminalSessionClock(now: { start }, sleep: { _ in await Task.yield() })
  let buffer = AsyncEventBuffer<Int>()
  var values: [Int] = []

  for value in 0..<1_000 {
    async let arrival: Void = buffer.yield(value)
    let read = try await buffer.next(until: start + .seconds(1), on: clock)
    await arrival
    if case .element(let value) = read {
      values.append(value)
    } else {
      values += await buffer.takeBuffered()
    }
  }

  expectNoDifference(values, Array(0..<1_000))
}

@Test(.timeLimit(.minutes(1)))
func `event buffer delivers buffered values before waiting`() async throws {
  let buffer = AsyncEventBuffer<Int>()

  await buffer.yield(1)
  await buffer.yield(2)

  let first = try await buffer.next()
  let second = try await buffer.next()

  expectNoDifference(first, 1)
  expectNoDifference(second, 2)
}

@Test(.timeLimit(.minutes(1)))
func `event buffer hands over every buffered value at once, oldest first`() async throws {
  let buffer = AsyncEventBuffer<Int>()

  await buffer.yield(1)
  await buffer.yield(2)
  await buffer.yield(3)

  let first = try await buffer.next()
  let rest = await buffer.takeBuffered()
  let none = await buffer.takeBuffered()
  await buffer.yield(4)
  let later = try await buffer.next()

  expectNoDifference(first, 1)
  expectNoDifference(rest, [2, 3])
  expectNoDifference(none, [])
  expectNoDifference(later, 4)
}

@Test(.timeLimit(.minutes(1)))
func `event buffer delivers values fifo to multiple waiters`() async throws {
  let buffer = AsyncEventBuffer<Int>()
  let first = Task { try await buffer.next() }
  await waitUntil("the first read is waiting") {
    await buffer.waiterCount == 1
  }
  let second = Task { try await buffer.next() }
  await waitUntil("both reads are waiting") {
    await buffer.waiterCount == 2
  }

  await buffer.yield(1)
  await buffer.yield(2)

  let firstValue = try await first.value
  let secondValue = try await second.value

  expectNoDifference(firstValue, 1)
  expectNoDifference(secondValue, 2)
}

@Test(.timeLimit(.minutes(1)))
func `event buffer finish wakes waiters and is idempotent`() async throws {
  let buffer = AsyncEventBuffer<Int>()
  let pending = Task { try await buffer.next() }

  await waitUntil("the read is waiting") {
    await buffer.waiterCount == 1
  }

  await buffer.finish()
  await buffer.finish()

  let pendingValue = try await pending.value
  let nextValue = try await buffer.next()

  expectNoDifference(pendingValue, nil)
  expectNoDifference(nextValue, nil)
}

@Test(.timeLimit(.minutes(1)))
func `event buffer ignores yielded values after finish`() async throws {
  let buffer = AsyncEventBuffer<Int>()

  await buffer.finish()
  await buffer.yield(1)

  let value = try await buffer.next()

  expectNoDifference(value, nil)
}

@Test(.timeLimit(.minutes(1)))
func `event buffer cancellation before waiter append throws cancellation`() async throws {
  let buffer = AsyncEventBuffer<Int>()
  let pending = Task {
    try await buffer.next()
  }

  pending.cancel()

  await #expect(throws: CancellationError.self) {
    try await pending.value
  }
  let waiterCount = await buffer.waiterCount
  expectNoDifference(waiterCount, 0)
}

@Test(.timeLimit(.minutes(1)))
func `event buffer ignores a late cancel for a waiter that already received a value`()
  async throws
{
  let buffer = AsyncEventBuffer<Int>()
  let pending = Task {
    try await buffer.next()
  }
  await waitUntil("the read is waiting") {
    await buffer.waiterCount == 1
  }
  await buffer.yield(1)
  let value = try await pending.value

  // The first waiter's ID is 0. Its cancellation handler can run after `next()` returned.
  await buffer.cancelWaiter(id: 0)

  let cancelledWaiters = await buffer.cancelledWaiterCount
  expectNoDifference(value, 1)
  expectNoDifference(cancelledWaiters, 0)
}

@Test(.timeLimit(.minutes(1)))
func `input event buffer coalesces buffered moves to the latest position`() async throws {
  let buffer = AsyncEventBuffer<InputEvent>(coalescing: shouldCoalesceInputEvents)
  let first = mouseInputEvent(.move, column: 1, row: 1)
  let second = mouseInputEvent(.move, column: 2, row: 1)
  let latest = mouseInputEvent(.move, column: 3, row: 1)

  await buffer.yield(first)
  await buffer.yield(second)
  await buffer.yield(latest)
  await buffer.finish()

  let event = try await buffer.next()
  let end = try await buffer.next()

  expectNoDifference(event, latest)
  expectNoDifference(end, nil)
}

@Test(.timeLimit(.minutes(1)))
func `event buffer keeps press between buffered moves`() async throws {
  let buffer = AsyncEventBuffer<InputEvent>(coalescing: shouldCoalesceInputEvents)
  let firstMove = mouseInputEvent(.move, column: 1, row: 1)
  let press = mouseInputEvent(.press(.left), column: 2, row: 1)
  let secondMove = mouseInputEvent(.move, column: 3, row: 1)

  await buffer.yield(firstMove)
  await buffer.yield(press)
  await buffer.yield(secondMove)

  let first = try await buffer.next()
  let second = try await buffer.next()
  let third = try await buffer.next()

  expectNoDifference(first, firstMove)
  expectNoDifference(second, press)
  expectNoDifference(third, secondMove)
}

@Test(.timeLimit(.minutes(1)))
func `event buffer coalesces same-button drags only`() async throws {
  let buffer = AsyncEventBuffer<InputEvent>(coalescing: shouldCoalesceInputEvents)
  let firstLeft = mouseInputEvent(.drag(.left), column: 1, row: 1)
  let latestLeft = mouseInputEvent(.drag(.left), column: 2, row: 1)
  let right = mouseInputEvent(.drag(.right), column: 3, row: 1)

  await buffer.yield(firstLeft)
  await buffer.yield(latestLeft)
  await buffer.yield(right)

  let first = try await buffer.next()
  let second = try await buffer.next()

  expectNoDifference(first, latestLeft)
  expectNoDifference(second, right)
}

@Test(.timeLimit(.minutes(1)))
func `input event buffer preserves moves whose modifiers differ`() async throws {
  let buffer = AsyncEventBuffer<InputEvent>(coalescing: shouldCoalesceInputEvents)
  let unmodified = mouseInputEvent(.move, column: 1, row: 1)
  let shifted = mouseInputEvent(.move, column: 2, row: 1, modifiers: .shift)

  await buffer.yield(unmodified)
  await buffer.yield(shifted)

  let first = try await buffer.next()
  let second = try await buffer.next()

  expectNoDifference(first, unmodified)
  expectNoDifference(second, shifted)
}

@Test(.timeLimit(.minutes(1)))
func `event buffer delivers waiting consumers every mouse move`() async throws {
  let buffer = AsyncEventBuffer<InputEvent>(coalescing: shouldCoalesceInputEvents)
  let firstMove = mouseInputEvent(.move, column: 1, row: 1)
  let secondMove = mouseInputEvent(.move, column: 2, row: 1)

  let firstPending = Task { try await buffer.next() }
  await waitUntil("the first read is waiting") {
    await buffer.waiterCount == 1
  }
  await buffer.yield(firstMove)
  let first = try await firstPending.value

  let secondPending = Task { try await buffer.next() }
  await waitUntil("the second read is waiting") {
    await buffer.waiterCount == 1
  }
  await buffer.yield(secondMove)
  let second = try await secondPending.value

  expectNoDifference(first, firstMove)
  expectNoDifference(second, secondMove)
}

@Test(.timeLimit(.minutes(1)))
func `next event throws input closed when input finishes without event`() async throws {
  let device = InMemoryTerminalDevice(inputBytes: [])
  let session = await makeSession(device)

  await #expect(throws: PlatformIOError.inputClosed) {
    try await session.nextEvent()
  }
}

@Test(.timeLimit(.minutes(1)))
func `next event returns control key events`() async throws {
  let device = InMemoryTerminalDevice(inputBytes: [0x01, 0x02])
  let session = await makeSession(device)

  let first = try await session.nextEvent()
  let second = try await session.nextEvent()

  expectNoDifference(first, .key(Key(code: .character("a"), modifiers: .control)))
  expectNoDifference(second, .key(Key(code: .character("b"), modifiers: .control)))
}

@Test(.timeLimit(.minutes(1)))
func `draw owns complete synchronized output wrapper around renderer and cursor bytes`()
  async throws
{
  let enabledDevice = InMemoryTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let enabledSession = await makeSession(enabledDevice, synchronizedOutput: .enabled)
  let disabledDevice = InMemoryTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let disabledSession = await makeSession(disabledDevice, synchronizedOutput: .disabled)

  try await enabledSession.draw { frame in
    frame.setCursorPosition(TerminalPosition(column: 0, row: 0))
  }
  try await disabledSession.draw { _ in }

  let enabledBytes = await enabledDevice.bytes
  let disabledBytes = await disabledDevice.bytes
  let syncEnter = Array("\u{1B}[?2026h".utf8)
  let syncExit = Array("\u{1B}[?2026l".utf8)
  let expectedEnabled = Array(
    ("\u{1B}[?2026h\u{1B}[2J\u{1B}[1;1H\u{1B}[0m "
      + "\u{1B}[0m\u{1B}[?25h\u{1B}[1;1H\u{1B}[?2026l").utf8
  )

  expectNoDifference(enabledBytes, expectedEnabled)
  #expect(disabledBytes.starts(with: syncEnter) == false)
  #expect(containsBytes(syncExit, in: disabledBytes) == false)
}

@Test(
  .timeLimit(.minutes(1)),
  arguments: [
    (PrivateModeState?.none, true),
    (.notRecognized, true),
    (.permanentlyReset, true),
    (.reset, true),
    (.set, false),
    (.permanentlySet, false),
  ]
)
func
  `a frame repositions the cursor after a multi-code-point grapheme only when the terminal may not cluster`(
    state: PrivateModeState?,
    repositions: Bool
  ) async throws
{
  var capabilities = TerminalCapabilities.conservativeDefault
  if let state {
    capabilities.recordPrivateModeStatus(PrivateModeStatus(mode: 2_027, state: state))
  }
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 1))
  let session = await makeSession(
    device, synchronizedOutput: .disabled, capabilities: capabilities)

  try await session.draw { frame in
    frame.write("\u{1F469}\u{200D}\u{1F4BB}X", at: TerminalPosition(column: 0, row: 0))
  }

  let bytes = String(validating: await device.bytes, as: UTF8.self) ?? ""
  let afterGrapheme = try #require(
    bytes.range(of: "\u{1F469}\u{200D}\u{1F4BB}")
  ).upperBound
  let rest = bytes[afterGrapheme...]
  #expect(rest.hasPrefix("\u{1B}[1;3H") == repositions)
}

struct GraphemeClusteringCase: Sendable, CustomTestStringConvertible {
  var name: String
  var identity: TerminalIdentityKind
  var isNested = false
  var state: PrivateModeState?
  var clusters: Bool

  var testDescription: String { name }
}

let graphemeClusteringCases = [
  GraphemeClusteringCase(
    name: "passive Ghostty, no report", identity: .ghostty, state: nil, clusters: true),
  GraphemeClusteringCase(
    name: "passive iTerm2, no report", identity: .iTerm2, state: nil, clusters: true),
  GraphemeClusteringCase(
    name: "passive WezTerm, no report", identity: .wezTerm, state: nil, clusters: true),
  GraphemeClusteringCase(
    name: "passive kitty, no report", identity: .kitty, state: nil, clusters: false),
  GraphemeClusteringCase(
    name: "passive Apple Terminal, no report", identity: .appleTerminal, state: nil,
    clusters: false),
  GraphemeClusteringCase(
    name: "passive unknown, no report", identity: .unknown, state: nil, clusters: false),
  GraphemeClusteringCase(
    name: "passive Ghostty inside tmux", identity: .ghostty, isNested: true, state: nil,
    clusters: false),
  GraphemeClusteringCase(
    name: "Ghostty that answers not recognised", identity: .ghostty,
    state: .notRecognized,
    clusters: true),
  GraphemeClusteringCase(
    name: "unknown that answers not recognised", identity: .unknown,
    state: .notRecognized,
    clusters: false),
  GraphemeClusteringCase(
    name: "Ghostty that reports the mode permanently off", identity: .ghostty,
    state: .permanentlyReset, clusters: false),
  GraphemeClusteringCase(
    name: "unknown that reports the mode on", identity: .unknown, state: .set,
    clusters: true),
]

@Test(.timeLimit(.minutes(1)), arguments: graphemeClusteringCases)
func
  `an emoji at the last two columns is drawn only when the terminal is taken to cluster`(
    _ testCase: GraphemeClusteringCase
  ) async throws
{
  let emoji = "\u{1F469}\u{200D}\u{1F4BB}"
  let position = TerminalPosition(column: 2, row: 0)
  let size = TerminalSize(columns: 4, rows: 1)
  var capabilities = TerminalCapabilities.conservativeDefault
  capabilities.identity = TerminalIdentity(kind: testCase.identity)
  capabilities.isNested = testCase.isNested
  if let state = testCase.state {
    capabilities.recordPrivateModeStatus(PrivateModeStatus(mode: 2_027, state: state))
  }
  let device = InMemoryTerminalDevice(size: size)
  let session = await makeSession(
    device, synchronizedOutput: .disabled, capabilities: capabilities)

  try await session.draw { frame in
    frame.write(emoji, at: position)
  }

  let bytes = String(validating: await device.bytes, as: UTF8.self) ?? ""
  #expect(bytes.contains(emoji) == testCase.clusters)
}

@Test(.timeLimit(.minutes(1)))
func `passive detection of a clustering terminal draws what a mode 2027 report would`()
  async throws
{
  let emoji = "\u{1F469}\u{200D}\u{1F4BB}"
  let size = TerminalSize(columns: 4, rows: 1)
  var passive = TerminalCapabilities.conservativeDefault
  passive.identity = TerminalIdentity(kind: .ghostty)
  var reported = TerminalCapabilities.conservativeDefault
  reported.recordPrivateModeStatus(PrivateModeStatus(mode: 2_027, state: .set))
  var drawn: [[UInt8]] = []
  for capabilities in [passive, reported] {
    let device = InMemoryTerminalDevice(size: size)
    let session = await makeSession(
      device, synchronizedOutput: .disabled, capabilities: capabilities)
    try await session.draw { frame in
      frame.write(emoji, at: TerminalPosition(column: 2, row: 0))
    }
    drawn.append(await device.bytes)
  }

  expectNoDifference(drawn[0], drawn[1])
}

@Test(.timeLimit(.minutes(1)))
func `runtime synchronized output changes frame boundaries without repainting cells`()
  async throws
{
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let session = await makeSession(device, synchronizedOutput: .disabled)

  try await session.draw { frame in
    frame.write("S", at: TerminalPosition(column: 0, row: 0))
  }
  await session.setSynchronizedOutput(.enabled)
  try await session.draw { frame in
    frame.write("S", at: TerminalPosition(column: 0, row: 0))
  }
  await session.setSynchronizedOutput(.enabled)
  try await session.draw { frame in
    frame.write("S", at: TerminalPosition(column: 0, row: 0))
  }

  let flushes = await device.events.filter(\.isFlush).map(\.flushBytes)
  let policy = await session.synchronizedOutput
  let syncEnter = Array("\u{1B}[?2026h".utf8)
  let syncExit = Array("\u{1B}[?2026l".utf8)
  let unchangedFrame = syncEnter + Array("\u{1B}[0m\u{1B}[?25l".utf8) + syncExit

  expectNoDifference(policy, .enabled)
  expectNoDifference(flushes[1], unchangedFrame)
  expectNoDifference(flushes[2], unchangedFrame)
}

@Test(.timeLimit(.minutes(1)))
func `draw hides cursor when frame does not request a cursor position`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let session = await makeSession(device, synchronizedOutput: .disabled)

  try await session.draw { _ in }

  let bytes = await device.bytes
  #expect(bytes.suffix(6) == Array("\u{1B}[?25l".utf8)[...])
}

@Test(.timeLimit(.minutes(1)))
func `draw shows and moves cursor when frame requests a cursor position`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 3, rows: 2))
  let session = await makeSession(device, synchronizedOutput: .disabled)

  try await session.draw { frame in
    frame.setCursorPosition(TerminalPosition(column: 2, row: 1))
  }

  let bytes = await device.bytes
  expectNoDifference(bytes.suffix(12), Array("\u{1B}[?25h\u{1B}[2;3H".utf8)[...])
}

@Test(.timeLimit(.minutes(1)))
func `draw second frame emits only damage bytes`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 3, rows: 1))
  let session = await makeSession(device, synchronizedOutput: .disabled)

  try await session.draw { frame in
    frame.write("abc", at: TerminalPosition(column: 0, row: 0))
  }
  try await session.draw { frame in
    frame.write("axc", at: TerminalPosition(column: 0, row: 0))
  }

  let events = await device.events
  let flushes = events.filter(\.isFlush).map(\.flushBytes)
  #expect(flushes.count == 2)
  #expect(flushes[1] == Array("\u{1B}[1;2Hx\u{1B}[0m\u{1B}[?25l".utf8))
}

@Test(.timeLimit(.minutes(1)))
func `draw does not write when body throws`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let session = await makeSession(device)

  await #expect(throws: TerminalSessionTestError.bodyFailed) {
    try await session.draw { _ in
      throw TerminalSessionTestError.bodyFailed
    }
  }

  let events = await device.events
  #expect(events.isEmpty)
}

@Test(.timeLimit(.minutes(1)))
func `invalidate renderer causes next draw to repaint`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let session = await makeSession(device, synchronizedOutput: .disabled)

  try await session.draw { frame in
    frame.write("x", at: TerminalPosition(column: 0, row: 0))
  }
  await session.invalidateRenderer()
  try await session.draw { frame in
    frame.write("x", at: TerminalPosition(column: 0, row: 0))
  }

  let events = await device.events
  let flushes = events.filter(\.isFlush).map(\.flushBytes)
  #expect(flushes.count == 2)
  #expect(flushes[1] == Array("\u{1B}[2J\u{1B}[1;1H\u{1B}[0mx\u{1B}[0m\u{1B}[?25l".utf8))
}

@Test(.timeLimit(.minutes(1)))
func `draw invalidates renderer after flush failure`() async throws {
  let device = FailOnceTerminalDevice(size: TerminalSize(columns: 1, rows: 1))
  let session = TerminalSession(
    io: PlatformIO(terminalDevice: await device.terminalDevice)
  )

  await #expect(throws: PlatformIOError.writeFailed(errno: .ioError)) {
    try await session.draw { frame in
      frame.write("x", at: TerminalPosition(column: 0, row: 0))
    }
  }
  try await session.draw { frame in
    frame.write("y", at: TerminalPosition(column: 0, row: 0))
  }

  let bytes = await device.bytes
  let eraseDisplayAll = Array("\u{1B}[2J".utf8)
  #expect(containsBytes(eraseDisplayAll, in: bytes))
  let bytesAfterFirstErase = Array(bytes.dropFirst(eraseDisplayAll.count))
  #expect(containsBytes(eraseDisplayAll, in: bytesAfterFirstErase))
}

@Test(.timeLimit(.minutes(1)))
func `draw propagates size errors`() async throws {
  let session = TerminalSession(
    io: PlatformIO(
      terminalDevice: TerminalDevice(
        size: { throw PlatformIOError.terminalSizeUnavailable(errno: .ioError) },
        write: { $0.count }
      )
    )
  )

  await #expect(throws: PlatformIOError.terminalSizeUnavailable(errno: .ioError)) {
    try await session.draw { _ in }
  }
}

@Test(.timeLimit(.minutes(1)))
func `draw propagates flush errors`() async throws {
  let session = TerminalSession(
    io: PlatformIO(
      terminalDevice: TerminalDevice(
        size: { TerminalSize(columns: 1, rows: 1) },
        write: { _ in throw PlatformIOError.writeFailed(errno: .ioError) }
      )
    )
  )

  await #expect(throws: PlatformIOError.writeFailed(errno: .ioError)) {
    try await session.draw { frame in
      frame.write("x", at: TerminalPosition(column: 0, row: 0))
    }
  }
}

@Test(.timeLimit(.minutes(1)))
func `last drawn frame holds the buffer, cursor, and count of each flushed frame`()
  async throws
{
  let size = TerminalSize(columns: 3, rows: 1)
  let device = InMemoryTerminalDevice(size: size)
  let session = await makeSession(device, synchronizedOutput: .disabled)
  #expect(await session.lastDrawn == nil)

  try await session.draw { frame in
    frame.write("abc", at: TerminalPosition(column: 0, row: 0))
    frame.setCursorPosition(TerminalPosition(column: 2, row: 0))
  }
  var firstBuffer = Buffer(size: size)
  firstBuffer.write("abc", at: TerminalPosition(column: 0, row: 0))
  #expect(
    await session.lastDrawn
      == DrawnFrame(
        buffer: firstBuffer,
        cursor: TerminalPosition(column: 2, row: 0),
        sequence: 1
      )
  )

  try await session.draw { frame in
    frame.write("axc", at: TerminalPosition(column: 0, row: 0))
  }
  await session.invalidateRenderer()
  var secondBuffer = Buffer(size: size)
  secondBuffer.write("axc", at: TerminalPosition(column: 0, row: 0))
  #expect(
    await session.lastDrawn == DrawnFrame(buffer: secondBuffer, cursor: nil, sequence: 2)
  )
}

@Test(.timeLimit(.minutes(1)))
func `a failed flush leaves the last drawn frame unchanged`() async throws {
  let size = TerminalSize(columns: 1, rows: 1)
  let device = FailOnceTerminalDevice(size: size)
  let session = TerminalSession(
    io: PlatformIO(terminalDevice: await device.terminalDevice))

  await #expect(throws: PlatformIOError.writeFailed(errno: .ioError)) {
    try await session.draw { frame in
      frame.write("x", at: TerminalPosition(column: 0, row: 0))
    }
  }
  #expect(await session.lastDrawn == nil)

  try await session.draw { frame in
    frame.write("y", at: TerminalPosition(column: 0, row: 0))
  }
  var buffer = Buffer(size: size)
  buffer.write("y", at: TerminalPosition(column: 0, row: 0))
  #expect(
    await session.lastDrawn == DrawnFrame(buffer: buffer, cursor: nil, sequence: 1)
  )
}

@Test(.timeLimit(.minutes(1)))
func `bytes drawn adds the byte count of each flushed frame`() async throws {
  let size = TerminalSize(columns: 3, rows: 1)
  let device = InMemoryTerminalDevice(size: size)
  let session = await makeSession(device, synchronizedOutput: .disabled)
  #expect(await session.bytesDrawn == 0)

  try await session.draw { frame in
    frame.write("abc", at: TerminalPosition(column: 0, row: 0))
  }
  let afterFirst = await session.bytesDrawn
  #expect(afterFirst > 0)
  #expect(afterFirst == (await device.bytes).count)

  try await session.draw { frame in
    frame.write("axc", at: TerminalPosition(column: 0, row: 0))
  }
  #expect(await session.bytesDrawn > afterFirst)
  #expect(await session.bytesDrawn == (await device.bytes).count)
}

@Test(.timeLimit(.minutes(1)))
func `a failed flush does not count its bytes as drawn`() async throws {
  let size = TerminalSize(columns: 1, rows: 1)
  let device = FailOnceTerminalDevice(size: size)
  let session = TerminalSession(
    io: PlatformIO(terminalDevice: await device.terminalDevice))

  await #expect(throws: PlatformIOError.writeFailed(errno: .ioError)) {
    try await session.draw { frame in
      frame.write("x", at: TerminalPosition(column: 0, row: 0))
    }
  }
  #expect(await session.bytesDrawn == 0)

  try await session.draw { frame in
    frame.write("y", at: TerminalPosition(column: 0, row: 0))
  }
  #expect(await session.bytesDrawn > 0)
}

@Test(.timeLimit(.minutes(1)))
func `output tap receives each draw's bytes until it is cleared`() async throws {
  let session = InMemoryTerminalSession(size: TerminalSize(columns: 3, rows: 1))
  let (tapped, tap) = AsyncStream.makeStream(of: [UInt8].self)

  let flushedWhileTapped = try await session.withApplicationTerminal { terminal in
    terminal.outputTap = { tap.yield($0) }
    try await terminal.draw { frame in
      frame.write("abc", at: TerminalPosition(column: 0, row: 0))
    }
    try await terminal.draw { frame in
      frame.write("axc", at: TerminalPosition(column: 0, row: 0))
    }
    let flushed = await session.events.filter(\.isFlush).map(\.flushBytes)

    terminal.outputTap = nil
    try await terminal.draw { frame in
      frame.write("xyz", at: TerminalPosition(column: 0, row: 0))
    }
    return flushed
  }
  tap.finish()
  var tappedBytes: [[UInt8]] = []
  for await bytes in tapped {
    tappedBytes.append(bytes)
  }

  #expect(flushedWhileTapped.count == 2)
  expectNoDifference(tappedBytes, flushedWhileTapped)
}

@Test(.timeLimit(.minutes(1)))
func `session size reads the terminal's current size`() async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 4, rows: 2))
  let session = await makeSession(device)
  #expect(try await session.size == TerminalSize(columns: 4, rows: 2))

  await device.resize(to: TerminalSize(columns: 6, rows: 3))

  #expect(try await session.size == TerminalSize(columns: 6, rows: 3))
}

@Test(.timeLimit(.minutes(1))) @MainActor
func `a main-actor caller draws with a body that stays on the main actor`() async throws {
  let size = TerminalSize(columns: 3, rows: 1)
  let device = InMemoryTerminalDevice(size: size)
  let session = await makeSession(device, synchronizedOutput: .disabled)
  let host = MainActorFrameHost(text: "abc")

  let result = try await host.draw(to: session)

  var expectedBuffer = Buffer(size: size)
  expectedBuffer.write("abc", at: TerminalPosition(column: 0, row: 0))
  #expect(result == 1)
  #expect(host.drawCount == 1)
  #expect(await session.lastDrawn?.buffer == expectedBuffer)
  #expect(await device.events.filter(\.isFlush).count == 1)
}

/// A host whose state is non-`Sendable` and lives on the main actor, standing in for a
/// view graph: its draw body runs on the main actor and needs no `Sendable` capture.
@MainActor
private final class MainActorFrameHost {
  let text: String
  private(set) var drawCount = 0

  init(text: String) {
    self.text = text
  }

  func draw(to session: TerminalSession) async throws -> Int {
    try await session.draw { frame in
      MainActor.assertIsolated()
      drawCount += 1
      frame.write(text, at: TerminalPosition(column: 0, row: 0))
      return drawCount
    }
  }
}

@Test(.timeLimit(.minutes(1))) @MainActor
func `a draw in flight across the scope's close throws closed and writes no frame`()
  async throws
{
  let device = DelayedSizeTerminalDevice()
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let configuration = TerminalApplicationConfiguration(
    modes: [],
    synchronizedOutput: .disabled,
    colorCapability: .force(.noColor)
  )
  let host = MainActorFrameHost(text: "abc")

  // The device holds the draw's size read, so the draw is in flight when the scope exits.
  let drawing = try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: io,
    environment: [:]
  ) { terminal in
    let drawing = Task { @MainActor in
      try await host.draw(to: terminal)
    }
    await device.waitForSizeRequest()
    return drawing
  }
  await device.resolveSize(TerminalSize(columns: 3, rows: 1))

  await #expect(throws: TerminalSessionError.closed) {
    try await drawing.value
  }
  // Only the scope's teardown reached the device (cursor restore, then the lifecycle's
  // graphics cleanup): no frame followed it.
  let teardownBytes = Array("\u{1B}[?25h".utf8) + kittyGraphicsDeleteAllBytes
  #expect(await device.bytes == teardownBytes)
}

@Test(.timeLimit(.minutes(1)))
func `a body isolated to the session draws in the session's own isolation`() async throws
{
  let size = TerminalSize(columns: 3, rows: 1)
  let session = InMemoryTerminalSession(size: size)

  let observed = try await session.withApplicationTerminal { terminal in
    var bodyRuns = 0
    let columns = try await terminal.draw { frame in
      bodyRuns += 1
      frame.write("abc", at: TerminalPosition(column: 0, row: 0))
      return frame.size.columns
    }
    return (columns, bodyRuns, terminal.lastDrawn)
  }
  let (columns, bodyRuns, lastDrawn) = observed

  var expectedBuffer = Buffer(size: size)
  expectedBuffer.write("abc", at: TerminalPosition(column: 0, row: 0))
  #expect(columns == 3)
  #expect(bodyRuns == 1)
  #expect(lastDrawn == DrawnFrame(buffer: expectedBuffer, cursor: nil, sequence: 1))
}

@Test(.timeLimit(.minutes(1)))
func `resize delivered mid-session produces a second draw at the new size`() async throws
{
  let initialSize = TerminalSize(columns: 4, rows: 2)
  let resizedSize = TerminalSize(columns: 6, rows: 3)
  let device = InMemoryTerminalDevice(
    size: initialSize,
    cellPixelSize: nil,
    inputBytes: [],
    keepsInputOpen: true
  )
  let session = InMemoryTerminalSession(device: device)

  let (drawnSizes, event, sizeChange, lastDrawn) =
    try await session.withApplicationTerminal { terminal in
      var sizeChanges = terminal.sizeChanges.makeAsyncIterator()
      let first = try await terminal.draw { frame in
        frame.write("a", at: TerminalPosition(column: 0, row: 0))
        return frame.size
      }

      await device.deliverResize(to: resizedSize)
      let event = try await terminal.nextEvent()
      let sizeChange = await sizeChanges.next()

      let second = try await terminal.draw { frame in
        frame.write("b", at: TerminalPosition(column: 5, row: 2))
        return frame.size
      }
      let lastDrawn = terminal.lastDrawn
      await device.closeInput()
      return ([first, second], event, sizeChange, lastDrawn)
    }

  #expect(drawnSizes == [initialSize, resizedSize])
  #expect(event == .resize(resizedSize))
  #expect(sizeChange == resizedSize)
  #expect(lastDrawn?.buffer.size == resizedSize)
  #expect(lastDrawn?.sequence == 2)
  #expect(await device.events.filter(\.isFlush).count >= 2)
}

@Test(.timeLimit(.minutes(1)))
func `closed input ends the event stream of an open device`() async throws {
  let device = InMemoryTerminalDevice(
    size: TerminalSize(columns: 4, rows: 2),
    cellPixelSize: nil,
    inputBytes: [],
    keepsInputOpen: true
  )
  let session = InMemoryTerminalSession(device: device)

  await #expect(throws: PlatformIOError.inputClosed) {
    try await session.withApplicationTerminal { terminal in
      await device.closeInput()
      _ = try await terminal.nextEvent()
    }
  }
}

@Test(.timeLimit(.minutes(1)))
func `an open device keeps its input bytes ahead of later input and resizes`()
  async throws
{
  let device = InMemoryTerminalDevice(
    size: TerminalSize(columns: 4, rows: 2),
    cellPixelSize: nil,
    inputBytes: Array("x".utf8),
    keepsInputOpen: true
  )
  let session = InMemoryTerminalSession(device: device)
  let resizedSize = TerminalSize(columns: 5, rows: 3)

  let events = try await session.withApplicationTerminal { terminal in
    let first = try await terminal.nextEvent()
    await device.deliverResize(to: resizedSize)
    let second = try await terminal.nextEvent()
    await device.closeInput()
    return [first, second]
  }

  #expect(events == [.key(Key(code: .character("x"))), .resize(resizedSize)])
}

@Test(.timeLimit(.minutes(1)))
func `injected probe image ID reaches the active Kitty graphics query`() async throws {
  let device = KeyboardProbeResponseTerminalDevice(
    size: TerminalSize(columns: 4, rows: 2))
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let configuration = TerminalApplicationConfiguration(capabilityDetection: .active)

  try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: io,
    environment: [:],
    probeImageID: KittyImageID(rawValue: 4_242),
    probeSleep: probeSleepThatNeverElapses
  ) { _ in }

  let flushes = await device.events.map(\.flushBytes)
  let query = Array("\u{1B}_Gi=4242,s=1,v=1,a=q,t=d,f=24;AAAA\u{1B}\\\u{1B}[c".utf8)
  #expect(flushes.contains(query))
}

@Test(.timeLimit(.minutes(1)))
func `injected probe sleep stands in for the probe timeout`() async throws {
  let device = InMemoryTerminalDevice(
    size: TerminalSize(columns: 4, rows: 2),
    cellPixelSize: nil,
    inputBytes: [],
    keepsInputOpen: true
  )
  let io = PlatformIO(terminalDevice: await device.terminalDevice)
  let configuration = TerminalApplicationConfiguration(
    activeProbeTimeout: .seconds(3_600),
    capabilityDetection: .active
  )
  let sleeps = ProbeSleepRecorder()
  let recordingSleep: ActiveCapabilityProbeCoordinator.Sleep = { duration in
    await sleeps.record(duration)
  }

  try await TerminalSession.withApplicationTerminal(
    configuration: configuration,
    io: io,
    environment: [:],
    probeSleep: recordingSleep
  ) { _ in }

  // The open device answers nothing, so the private-mode round and the color round each
  // wait on the timeout; an unanswered private-mode round skips the keyboard and graphics
  // rounds, but the color round still runs. A closed device would end every round at once,
  // without reading the sleep.
  let durations = await sleeps.durations
  expectNoDifference(durations, [.seconds(3_600), .seconds(3_600)])
  await device.closeInput()
}

/// Stands in for a probe sleep that never elapses: a round ends only by a reply, so a test
/// never waits on a clock.
private func probeSleepThatNeverElapses(_ duration: Duration) async throws {
  let (stream, continuation) = AsyncStream<Void>.makeStream()
  for await _ in stream {}
  continuation.finish()
  try Task.checkCancellation()
}

private actor ProbeSleepRecorder {
  private(set) var durations: [Duration] = []

  func record(_ duration: Duration) {
    durations.append(duration)
  }
}

private func applicationModes(
  including additionalModes: Set<ModeLifecycle.Mode> = []
) -> Set<ModeLifecycle.Mode> {
  Set([.rawMode, .altScreen, .bracketedPaste, .focusEvents]).union(additionalModes)
}

private func mouseInputEvent(
  _ kind: MouseEventKind,
  column: Int,
  row: Int,
  modifiers: Modifiers = []
) -> InputEvent {
  .mouse(
    MouseEvent(
      kind: kind,
      position: TerminalPosition(column: column, row: row),
      modifiers: modifiers
    )
  )
}

private func makeSession(
  _ device: InMemoryTerminalDevice,
  synchronizedOutput: SynchronizedOutputPolicy = .enabled,
  capabilities: TerminalCapabilities = .conservativeDefault,
  clipboardWriting: ClipboardWriteMode = .disabled
) async -> TerminalSession {
  let session = TerminalSession(
    io: PlatformIO(terminalDevice: await device.terminalDevice),
    synchronizedOutput: synchronizedOutput,
    capabilities: capabilities,
    clipboardWriting: clipboardWriting,
    probeImageID: KittyImageID(rawValue: 17)
  )
  await session.startInputPump()
  return session
}

private func makeSession(_ device: KeyboardProbeResponseTerminalDevice) async
  -> TerminalSession
{
  let session = TerminalSession(
    io: PlatformIO(terminalDevice: await device.terminalDevice),
    probeImageID: KittyImageID(rawValue: 17)
  )
  await session.startInputPump()
  return session
}

private let clipboardNestedTerminalCases = [
  ClipboardNestedTerminalCase(
    name: "tmux",
    environment: [
      "TERM": "tmux-256color",
      "TMUX": "/private/tmp/tmux-501/default,123,0",
    ],
    identity: TerminalIdentity(kind: .tmux, source: .term("tmux-256color"))
  ),
  ClipboardNestedTerminalCase(
    name: "screen",
    environment: [
      "STY": "1234.pts-0.host",
      "TERM": "screen-256color",
    ],
    identity: TerminalIdentity(kind: .screen, source: .term("screen-256color"))
  ),
]

private let clipboardNestedCapabilityCases = [
  ClipboardNestedCapabilityCase(
    name: "nested flag",
    capabilities: TerminalCapabilities(
      identity: TerminalIdentity(kind: .unknown, source: .none),
      isNested: true
    )
  ),
  ClipboardNestedCapabilityCase(
    name: "screen identity",
    capabilities: TerminalCapabilities(
      identity: TerminalIdentity(kind: .screen, source: .term("screen-256color")),
      isNested: false
    )
  ),
  ClipboardNestedCapabilityCase(
    name: "tmux identity",
    capabilities: TerminalCapabilities(
      identity: TerminalIdentity(kind: .tmux, source: .term("tmux-256color")),
      isNested: false
    )
  ),
]

private struct ClipboardNestedCapabilityCase: CustomStringConvertible, Sendable {
  let name: String
  let capabilities: TerminalCapabilities

  var description: String {
    name
  }
}

private struct ClipboardNestedTerminalCase: CustomStringConvertible, Sendable {
  let name: String
  let environment: [String: String]
  let identity: TerminalIdentity

  var description: String {
    name
  }
}

private enum TerminalSessionTestError: Error, Equatable {
  case bodyFailed
}

private func terminalSessionEventLog(_ events: [InMemoryTerminalDeviceEvent]) -> String {
  events.map { event in
    switch event {
    case .enterAltScreen:
      "enterAltScreen"

    case .enterRawMode:
      "enterRawMode"

    case .exitAltScreen:
      "exitAltScreen"

    case .exitRawMode:
      "exitRawMode"

    case .flush(let bytes):
      "flush: \(terminalFlushName(bytes))"
    }
  }
  .joined(separator: "\n")
}

private func terminalFlushName(_ bytes: [UInt8]) -> String {
  if bytes == Array("\u{1B}[?25h".utf8) {
    return "cursorVisible(true)"
  }
  if bytes == colorSchemeNotificationsEnableBytes {
    return "enableColorSchemeNotifications(true)"
  }
  if bytes == colorSchemeNotificationsDisableBytes {
    return "enableColorSchemeNotifications(false)"
  }
  if bytes == colorRoundProbeBytes {
    return "colorRoundProbe"
  }
  if bytes == Array("\u{1B}[?1004h".utf8) {
    return "enableFocusTracking(true)"
  }
  if bytes == Array("\u{1B}[?1004l".utf8) {
    return "enableFocusTracking(false)"
  }
  if bytes == Array("\u{1B}[?2004h".utf8) {
    return "enableBracketedPaste(true)"
  }
  if bytes == Array("\u{1B}[?2004l".utf8) {
    return "enableBracketedPaste(false)"
  }
  if bytes == mouseEnableBytes(.buttonEvents) {
    return "enableMouseTracking(buttonEvents)"
  }
  if bytes == mouseEnableBytes(.anyEvent) {
    return "enableMouseTracking(anyEvent)"
  }
  if bytes == mouseDisableBytes {
    return "disableMouseTracking"
  }
  if bytes == kittyKeyboardProbeBytes {
    return "kittyKeyboardProbe"
  }
  if bytes == privateModeStatusProbeBytes {
    return "privateModeStatusProbes"
  }
  if containsBytes(Array(",a=q,".utf8), in: bytes)
    && bytes.suffix(3) == [0x1B, 0x5B, 0x63]
  {
    return "kittyGraphicsQueryProbe"
  }
  if bytes == kittyKeyboardPushBytes {
    return "pushKittyKeyboard"
  }
  if bytes == kittyKeyboardPopBytes {
    return "popKittyKeyboard"
  }
  if bytes == kittyGraphicsDeleteAllBytes {
    return "deleteKittyGraphicsAll"
  }

  return String(describing: bytes)
}

private let mouseDisableBytes =
  Array("\u{1B}[?1003l\u{1B}[?1002l\u{1B}[?1006l".utf8)
private let bracketedPasteEnableBytes = Array("\u{1B}[?2004h".utf8)
private let bracketedPasteDisableBytes = Array("\u{1B}[?2004l".utf8)
private let focusEnableBytes = Array("\u{1B}[?1004h".utf8)
private let focusDisableBytes = Array("\u{1B}[?1004l".utf8)
private let cursorVisibleBytes = Array("\u{1B}[?25h".utf8)
private let cursorColor = CursorColor(red: 0x12, green: 0xAB, blue: 0xF0)
private let cursorShapeSteadyBlockBytes =
  ControlSequence.setCursorShape(.steadyBlock).bytes
private let cursorShapeResetBytes = ControlSequence.setCursorShape(.defaultUserShape)
  .bytes
private let cursorColorSetBytes = ControlSequence.setCursorColor(cursorColor).bytes
private let cursorColorResetBytes = ControlSequence.resetCursorColor.bytes
private let cursorStyleOverrideBytes =
  ControlSequence.setCursorShape(.steadyBar).bytes + cursorColorSetBytes
private let cursorStyleResetBytes = cursorShapeResetBytes + cursorColorResetBytes
private let kittyKeyboardProbeBytes = Array("\u{1B}[?u\u{1B}[c".utf8)
private let kittyKeyboardPushBytes = Array("\u{1B}[>7u".utf8)
private let kittyKeyboardPopBytes = Array("\u{1B}[<u".utf8)
private let kittyGraphicsDeleteAllBytes = Array("\u{1B}_Ga=d,d=A\u{1B}\\".utf8)
private let kittyGraphicsDeletePlacementBytes =
  Array("\u{1B}_Ga=d,d=i,i=7,p=9\u{1B}\\".utf8)
private let kittyGraphicsTransmitBytes =
  Array("\u{1B}_Ga=t,i=7,f=100,t=d,q=1,m=0;SGk=\u{1B}\\".utf8)
private let kittyGraphicsQueryProbeBytes =
  Array("\u{1B}_Gi=17,s=1,v=1,a=q,t=d,f=24;AAAA\u{1B}\\\u{1B}[c".utf8)
private let privateModeProbeModes = TerminalSession.privateModeProbeModes
private let privateModeStatusProbeBytes =
  privateModeProbeModes.flatMap { mode in
    Array("\u{1B}[?\(mode)$p".utf8)
  } + Array("\u{1B}[c".utf8)
private let colorSchemeNotificationsEnableBytes = Array("\u{1B}[?2031h".utf8)
private let colorSchemeNotificationsDisableBytes = Array("\u{1B}[?2031l".utf8)
private let colorRoundProbeBytes = Array(
  ("\u{1B}]10;?\u{1B}\\" + "\u{1B}]11;?\u{1B}\\"
    + (0...15).map { "\u{1B}]4;\($0);?\u{1B}\\" }.joined() + "\u{1B}[c").utf8
)
private let serializedActiveProbeEvents: [InMemoryTerminalDeviceEvent] = [
  .flush(privateModeStatusProbeBytes),
  .flush(kittyKeyboardProbeBytes),
  .flush(kittyGraphicsQueryProbeBytes),
  .flush(colorRoundProbeBytes),
]

private func mouseEnableBytes(_ granularity: MouseTracking) -> [UInt8] {
  switch granularity {
  case .anyEvent:
    Array("\u{1B}[?1003h\u{1B}[?1006h".utf8)
  case .buttonEvents:
    Array("\u{1B}[?1002h\u{1B}[?1006h".utf8)
  }
}

private func containsBytes(_ needle: [UInt8], in haystack: [UInt8]) -> Bool {
  guard needle.isEmpty == false, haystack.count >= needle.count else {
    return false
  }

  return haystack.indices.contains { index in
    let endIndex = index + needle.count
    guard endIndex <= haystack.endIndex else {
      return false
    }
    return Array(haystack[index..<endIndex]) == needle
  }
}

private func firstByteRange(_ needle: [UInt8], in haystack: [UInt8]) -> Range<Int>? {
  guard needle.isEmpty == false, haystack.count >= needle.count else {
    return nil
  }

  return haystack.indices.lazy.compactMap { index in
    let endIndex = index + needle.count
    guard endIndex <= haystack.endIndex, Array(haystack[index..<endIndex]) == needle
    else {
      return nil
    }
    return index..<endIndex
  }.first
}

private actor KeyboardProbeResponseTerminalDevice {
  private let inputContinuation: AsyncStream<[UInt8]>.Continuation
  private let inputStream: AsyncStream<[UInt8]>
  private var recordedEvents: [InMemoryTerminalDeviceEvent] = []
  private let keyboardSupported: Bool
  private let storedSize: TerminalSize

  var events: [InMemoryTerminalDeviceEvent] {
    recordedEvents
  }

  var terminalDevice: TerminalDevice {
    let inputStream = inputStream
    return TerminalDevice(
      bytes: { inputStream },
      size: { self.storedSize },
      write: { try await self.write($0) }
    )
  }
  init(size: TerminalSize, keyboardSupported: Bool = false) {
    let stream = AsyncStream<[UInt8]>.makeStream()
    self.inputContinuation = stream.continuation
    self.inputStream = stream.stream
    self.keyboardSupported = keyboardSupported
    self.storedSize = size
  }

  private func write(_ byteSlice: ArraySlice<UInt8>) throws -> Int {
    let bytes = Array(byteSlice)
    recordedEvents.append(.flush(bytes))
    if bytes == privateModeStatusProbeBytes {
      var response = Array("x".utf8)
      for mode in privateModeProbeModes {
        response.append(contentsOf: "\u{1B}[?\(mode);0$y".utf8)
      }
      response.append(contentsOf: "\u{1B}[?1;2c".utf8)
      inputContinuation.yield(response)
    } else if bytes == kittyKeyboardProbeBytes {
      let response =
        keyboardSupported ? "\u{1B}[?7u\u{1B}[?1;2c" : "\u{1B}[?1;2c"
      inputContinuation.yield(Array(response.utf8))
    } else if containsBytes(Array(",a=q,".utf8), in: bytes) {
      inputContinuation.yield(Array("\u{1B}[?1;2c".utf8))
    } else if bytes == colorRoundProbeBytes {
      inputContinuation.yield(Array("\u{1B}[?1;2c".utf8))
    }
    return bytes.count
  }
}

private actor DelayedSizeTerminalDevice {
  private var recordedBytes: [UInt8] = []
  private var sizeContinuation: CheckedContinuation<TerminalSize, Never>?
  private var sizeRequestWaiters: [CheckedContinuation<Void, Never>] = []
  private var sizeRequested = false

  var bytes: [UInt8] {
    recordedBytes
  }

  var terminalDevice: TerminalDevice {
    TerminalDevice(
      size: { await self.size() },
      write: { await self.write($0) }
    )
  }

  func waitForSizeRequest() async {
    guard !sizeRequested else {
      return
    }

    await withCheckedContinuation { continuation in
      sizeRequestWaiters.append(continuation)
    }
  }

  func resolveSize(_ size: TerminalSize) {
    sizeContinuation?.resume(returning: size)
    sizeContinuation = nil
  }

  private func size() async -> TerminalSize {
    sizeRequested = true
    let waiters = sizeRequestWaiters
    sizeRequestWaiters.removeAll()
    for waiter in waiters {
      waiter.resume()
    }

    return await withCheckedContinuation { continuation in
      sizeContinuation = continuation
    }
  }

  private func write(_ byteSlice: ArraySlice<UInt8>) -> Int {
    let bytes = Array(byteSlice)
    recordedBytes.append(contentsOf: bytes)
    return bytes.count
  }
}

private actor PartialFailureTerminalDevice {
  private var attempts = 0
  private var recordedBytes: [UInt8] = []
  private let storedSize: TerminalSize

  var bytes: [UInt8] {
    recordedBytes
  }

  var terminalDevice: TerminalDevice {
    TerminalDevice(
      size: { self.storedSize },
      write: { try await self.write($0) }
    )
  }

  init(size: TerminalSize) {
    self.storedSize = size
  }

  private func write(_ byteSlice: ArraySlice<UInt8>) throws -> Int {
    defer { attempts += 1 }
    switch attempts {
    case 0:
      let firstByte = byteSlice.prefix(1)
      recordedBytes.append(contentsOf: firstByte)
      return firstByte.count
    case 1:
      throw PlatformIOError.writeFailed(errno: .ioError)
    default:
      recordedBytes.append(contentsOf: byteSlice)
      return byteSlice.count
    }
  }
}

private actor OffsetFailureTerminalDevice {
  private var didFail = false
  private var recordedBytes: [UInt8] = []
  private var remainingBytesBeforeFailure: Int
  private let storedSize: TerminalSize

  var bytes: [UInt8] {
    recordedBytes
  }

  var terminalDevice: TerminalDevice {
    TerminalDevice(
      size: { self.storedSize },
      write: { try await self.write($0) }
    )
  }

  init(failureOffset: Int, size: TerminalSize) {
    self.remainingBytesBeforeFailure = failureOffset
    self.storedSize = size
  }

  private func write(_ byteSlice: ArraySlice<UInt8>) throws -> Int {
    if didFail {
      recordedBytes.append(contentsOf: byteSlice)
      return byteSlice.count
    }
    guard remainingBytesBeforeFailure > 0 else {
      didFail = true
      throw PlatformIOError.writeFailed(errno: .ioError)
    }

    let writeCount = min(remainingBytesBeforeFailure, byteSlice.count)
    recordedBytes.append(contentsOf: byteSlice.prefix(writeCount))
    remainingBytesBeforeFailure -= writeCount
    return writeCount
  }
}

private actor FailOnceTerminalDevice {
  private var shouldFail = true
  private var storedBytes: [UInt8] = []
  private let storedSize: TerminalSize

  var bytes: [UInt8] {
    storedBytes
  }

  var terminalDevice: TerminalDevice {
    TerminalDevice(
      size: { self.storedSize },
      write: { try await self.write($0) }
    )
  }

  init(size: TerminalSize) {
    self.storedSize = size
  }

  private func write(_ bytes: ArraySlice<UInt8>) throws -> Int {
    if shouldFail {
      shouldFail = false
      throw PlatformIOError.writeFailed(errno: .ioError)
    }

    storedBytes.append(contentsOf: bytes)
    return bytes.count
  }
}

private actor LifecycleFailureTerminalDevice {
  enum Event: Equatable, Sendable {
    case enterAltScreen
    case enterRawMode
    case exitAltScreen
    case exitRawMode
    case flush([UInt8])
  }

  enum Failure: Error, Equatable, Hashable, Sendable {
    case applicationMode
    case cursorRestore
    case exitRawMode
    case probe
  }

  private var remainingFailures: Set<Failure>
  private var recordedEvents: [Event] = []

  var events: [Event] {
    recordedEvents
  }

  var terminalDevice: TerminalDevice {
    TerminalDevice(
      enterAltScreen: { await self.enterAltScreen() },
      enterRawMode: { await self.enterRawMode() },
      exitAltScreen: { await self.exitAltScreen() },
      exitRawMode: { try await self.exitRawMode() },
      size: { TerminalSize(columns: 4, rows: 2) },
      write: { try await self.write($0) }
    )
  }

  init(failures: Set<Failure>) {
    self.remainingFailures = failures
  }

  private func enterAltScreen() {
    recordedEvents.append(.enterAltScreen)
  }

  private func enterRawMode() {
    recordedEvents.append(.enterRawMode)
  }

  private func exitAltScreen() {
    recordedEvents.append(.exitAltScreen)
  }

  private func exitRawMode() throws {
    recordedEvents.append(.exitRawMode)
    if consume(.exitRawMode) {
      throw Failure.exitRawMode
    }
  }

  private func write(_ byteSlice: ArraySlice<UInt8>) throws -> Int {
    let bytes = Array(byteSlice)
    recordedEvents.append(.flush(bytes))

    if bytes == privateModeStatusProbeBytes, consume(.probe) {
      throw Failure.probe
    }
    if bytes == bracketedPasteEnableBytes, consume(.applicationMode) {
      throw Failure.applicationMode
    }
    if bytes == cursorVisibleBytes, consume(.cursorRestore) {
      throw Failure.cursorRestore
    }

    return bytes.count
  }

  private func consume(_ failure: Failure) -> Bool {
    remainingFailures.remove(failure) != nil
  }
}

private actor RuntimeModeTerminalDevice {
  private var bytesToFailPartwayThrough: [UInt8] = []
  private var bytesToSuspend: [UInt8] = []
  private var failsNextWrite = false
  private var isWriteSuspended = false
  private var suspensionWaiters: [CheckedContinuation<Void, Never>] = []
  private var writeContinuation: CheckedContinuation<Void, Never>?

  var terminalDevice: TerminalDevice {
    TerminalDevice(
      enterAltScreen: {},
      enterRawMode: {},
      exitAltScreen: {},
      exitRawMode: {},
      size: { TerminalSize(columns: 4, rows: 2) },
      write: { try await self.write($0) }
    )
  }

  func failPartwayThroughNextWrite(matching bytes: [UInt8]) {
    bytesToFailPartwayThrough = bytes
  }

  func suspendNextWrite(matching bytes: [UInt8]) {
    bytesToSuspend = bytes
  }

  func waitForSuspension() async {
    guard !isWriteSuspended else {
      return
    }
    await withCheckedContinuation { continuation in
      suspensionWaiters.append(continuation)
    }
  }

  func resumeSuspendedWrite() {
    writeContinuation?.resume()
    writeContinuation = nil
    isWriteSuspended = false
  }

  private func write(_ byteSlice: ArraySlice<UInt8>) async throws -> Int {
    if failsNextWrite {
      failsNextWrite = false
      throw PlatformIOError.writeFailed(errno: .ioError)
    }

    let bytes = Array(byteSlice)
    if !bytesToFailPartwayThrough.isEmpty,
      bytes == bytesToFailPartwayThrough,
      bytes.count > 1
    {
      bytesToFailPartwayThrough.removeAll()
      failsNextWrite = true
      return 1
    }

    if !bytesToSuspend.isEmpty, bytes == bytesToSuspend {
      bytesToSuspend.removeAll()
      await withCheckedContinuation { continuation in
        writeContinuation = continuation
        isWriteSuspended = true
        let waiters = suspensionWaiters
        suspensionWaiters.removeAll()
        for waiter in waiters {
          waiter.resume()
        }
      }
    }
    return byteSlice.count
  }
}

private actor SuspendingWriteTerminalDevice {
  private var isWriteSuspended = false
  private var recordedBytes: [UInt8] = []
  private let storedSize: TerminalSize
  private var suspendsNextWrite = false
  private var suspensionWaiters: [CheckedContinuation<Void, Never>] = []
  private var writeContinuation: CheckedContinuation<Void, Never>?

  var bytes: [UInt8] {
    recordedBytes
  }

  var terminalDevice: TerminalDevice {
    TerminalDevice(
      size: { self.storedSize },
      write: { await self.write($0) }
    )
  }

  init(size: TerminalSize) {
    self.storedSize = size
  }

  func suspendNextWrite() {
    suspendsNextWrite = true
  }

  func waitForSuspension() async {
    guard !isWriteSuspended else {
      return
    }
    await withCheckedContinuation { continuation in
      suspensionWaiters.append(continuation)
    }
  }

  func resumeSuspendedWrite() {
    writeContinuation?.resume()
    writeContinuation = nil
    isWriteSuspended = false
  }

  private func write(_ bytes: ArraySlice<UInt8>) async -> Int {
    if suspendsNextWrite {
      suspendsNextWrite = false
      await withCheckedContinuation { continuation in
        writeContinuation = continuation
        isWriteSuspended = true
        let waiters = suspensionWaiters
        suspensionWaiters.removeAll()
        for waiter in waiters {
          waiter.resume()
        }
      }
    }
    recordedBytes.append(contentsOf: bytes)
    return bytes.count
  }
}

extension InMemoryTerminalDeviceEvent {
  fileprivate var flushBytes: [UInt8] {
    if case .flush(let bytes) = self {
      return bytes
    }
    return []
  }

  fileprivate var isFlush: Bool {
    if case .flush = self {
      return true
    }
    return false
  }
}
