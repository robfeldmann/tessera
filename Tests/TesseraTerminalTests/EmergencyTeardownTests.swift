import CustomDump
import Foundation
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInMemory
import TesseraTerminalSnapshotSupport
import Testing

@testable import TesseraTerminal
@testable import TesseraTerminalIO

/// A signal can land between the parts of a split frame write, so the emergency teardown
/// bytes follow a frame cut anywhere. Leaving the alternate screen restores the pen saved
/// on entry, which hides a leaked style, so a screen without it is checked too.
@Test(
  .timeLimit(.minutes(1)),
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."
  ),
  arguments: [true, false]
)
func `emergency teardown ends everything a frame cut at any offset leaves on`(
  usesAlternateScreen: Bool
) async throws {
  let device = InMemoryTerminalDevice(size: TerminalSize(columns: 8, rows: 3))
  var terminalDevice = await device.terminalDevice
  terminalDevice.cleanupState = recordableCleanupState()
  let registry = TeardownRecorder()
  let io = PlatformIO(terminalDevice: terminalDevice, cleanupRegistry: registry.client)
  let lifecycle = ModeLifecycle(io: io)
  try await lifecycle.enter(usesAlternateScreen ? [.rawMode, .altScreen] : [.rawMode])
  let teardown = await registry.teardown
  #expect(!teardown.isEmpty)
  let entry = await device.bytes

  let session = TerminalSession(io: io, colorCapability: .force(.truecolor))
  let link = try Hyperlink(uri: "https://example.com", id: "docs")
  try await session.draw { frame in
    frame.write(
      "é界",
      at: TerminalPosition(column: 0, row: 0),
      style: Style(
        foreground: .rgb(200, 100, 50),
        background: .indexed(4),
        attributes: [.bold, .italic, .reverse, .strikethrough],
        underlineStyle: .curly,
        underlineColor: .rgb(1, 2, 3),
        hyperlink: link
      )
    )
    frame.write(
      "ok", at: TerminalPosition(column: 0, row: 1), style: Style(attributes: [.dim]))
  }
  let frameBytes = await device.bytes.dropFirst(entry.count)
  #expect(frameBytes.starts(with: ControlSequence.enterSynchronizedOutput.bytes))
  #expect(
    String(bytes: frameBytes, encoding: .utf8)?.contains("https://example.com") == true)
  var offsetsWithModes: [Int] = []
  var offsetsWithHyperlink: [Int] = []
  var offsetsWithStyle: [Int] = []
  for offset in 0...frameBytes.count {
    let stream = entry + frameBytes.prefix(offset) + teardown

    let held = HeldState(after: stream)
    if !held.privateModes.isEmpty || !held.isCursorVisible {
      offsetsWithModes.append(offset)
    }
    if !held.hyperlink.isEmpty {
      offsetsWithHyperlink.append(offset)
    }

    let terminal = VirtualTerminal.ghostty(cols: 8, rows: 3)
    terminal.feed(stream)
    terminal.feed("\u{1B}[3;1Hz")
    if terminal.cell(row: 2, column: 0) != unstyledProbe {
      offsetsWithStyle.append(offset)
    }
  }

  expectNoDifference(offsetsWithModes, [])
  expectNoDifference(offsetsWithHyperlink, [])
  expectNoDifference(offsetsWithStyle, [])
}

private let unstyledProbe = RenderedCell(
  character: "z",
  foreground: .default,
  background: .default,
  bold: false,
  dim: false,
  italic: false,
  reverse: false,
  strikethrough: false
)

private actor TeardownRecorder {
  private(set) var teardown: [UInt8] = []

  nonisolated var client: CleanupRegistryClient {
    CleanupRegistryClient(
      installHandlers: {},
      install: { registration in await self.record(registration.teardownBytes) },
      clear: {}
    )
  }

  private func record(_ bytes: [UInt8]) {
    teardown = bytes
  }
}

/// The private modes, cursor visibility and OSC 8 link a terminal holds after a byte
/// stream, none of which the virtual terminal reports.
///
/// A string that a new escape cuts short still takes effect, as in a terminal that acts
/// on a string when it leaves it, so half an OSC 8 opens a link.
private struct HeldState {
  private(set) var privateModes: Set<Int> = []
  private(set) var isCursorVisible = true
  private(set) var hyperlink = ""

  init(after bytes: [UInt8]) {
    let escape: UInt8 = 0x1B
    var index = 0
    while index + 1 < bytes.count {
      guard bytes[index] == escape else {
        index += 1
        continue
      }
      let body = index + 2
      switch bytes[index + 1] {
      case UInt8(ascii: "["):
        let end = bytes[body...].firstIndex { $0 == escape || (0x40...0x7E).contains($0) }
        guard let end else {
          return
        }
        if bytes[end] == escape {
          index = end
        } else {
          apply(parameters: bytes[body..<end], final: bytes[end])
          index = end + 1
        }

      case UInt8(ascii: "]"), UInt8(ascii: "_"), UInt8(ascii: "P"):
        guard let end = bytes[body...].firstIndex(where: { $0 == escape || $0 == 0x07 })
        else {
          return
        }
        if bytes[index + 1] == UInt8(ascii: "]") {
          apply(operatingSystemCommand: bytes[body..<end])
        }
        index = bytes[end] == escape ? end : end + 1

      case escape:
        index += 1

      default:
        index += 2
      }
    }
  }

  private mutating func apply(parameters: ArraySlice<UInt8>, final: UInt8) {
    let isSet = final == UInt8(ascii: "h")
    guard parameters.first == UInt8(ascii: "?"), isSet || final == UInt8(ascii: "l")
    else {
      return
    }
    for parameter in parameters.dropFirst().split(separator: UInt8(ascii: ";")) {
      guard let mode = String(bytes: parameter, encoding: .utf8).flatMap(Int.init) else {
        continue
      }
      if mode == 25 {
        isCursorVisible = isSet
      } else if isSet {
        privateModes.insert(mode)
      } else {
        privateModes.remove(mode)
      }
    }
  }

  private mutating func apply(operatingSystemCommand command: ArraySlice<UInt8>) {
    let fields = command.split(
      separator: UInt8(ascii: ";"),
      maxSplits: 2,
      omittingEmptySubsequences: false
    )
    guard fields.count == 3, fields[0].elementsEqual("8".utf8) else {
      return
    }
    hyperlink = String(bytes: fields[2], encoding: .utf8) ?? "?"
  }
}
