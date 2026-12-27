import TesseraTerminalANSI
import TesseraTerminalIO

/// Controls whether terminal capabilities are detected before startup.
public enum CapabilityDetectionMode: Equatable, Sendable {
  /// Inspect local hints and send bounded protocol-native probes after startup.
  case active

  /// Do not inspect local capability hints.
  case disabled

  /// Inspect local process-environment hints only.
  case passive
}

/// Controls OSC 52 clipboard write emission.
public enum ClipboardWriteMode: Equatable, Sendable {
  /// Do not emit OSC 52 clipboard writes.
  case disabled

  /// Emit OSC 52 clipboard writes that satisfy the supplied policy.
  case enabled(ClipboardWritePolicy)
}

/// Policy gates for OSC 52 clipboard writes.
public struct ClipboardWritePolicy: Equatable, Sendable {
  /// Conservative enabled preset: 64 KiB raw cap, clipboard-only, no nested passthrough.
  public static let `default` = Self()

  /// Maximum raw payload size before base64 encoding.
  public var maximumPayloadBytes: Int

  /// Clipboard selections the application may write.
  public var allowedTargets: Set<ClipboardTarget>

  /// Whether writes may pass through nested terminal multiplexers.
  public var allowsNestedTerminalPassthrough: Bool

  /// Creates OSC 52 clipboard write policy gates.
  public init(
    maximumPayloadBytes: Int = 64 * 1_024,
    allowedTargets: Set<ClipboardTarget> = [.clipboard],
    allowsNestedTerminalPassthrough: Bool = false
  ) {
    self.maximumPayloadBytes = maximumPayloadBytes
    self.allowedTargets = allowedTargets
    self.allowsNestedTerminalPassthrough = allowsNestedTerminalPassthrough
  }
}

/// Controls the effective color capability used by renderer SGR emission.
public enum ColorCapabilityOverride: Equatable, Sendable {
  /// Use the color capability detected from local terminal hints.
  case detect

  /// Use an application-selected color capability unless user environment disables color.
  case force(ColorCapability)
}

/// Controls session-owned cursor shape and color styling.
public enum CursorStylingPolicy: Equatable, Sendable {
  /// Tessera emits no DECSCUSR/OSC 12/OSC 112 bytes and ignores cursor style requests.
  case disabled

  /// Tessera owns cursor styling. `default` is applied when no focused component or
  /// runtime request overrides it; `.enabled(default: nil)` owns styling for future
  /// dynamic requests but emits nothing at startup.
  case enabled(default: CursorStyle?)
}

/// Controls OSC 8 hyperlink rendering.
public enum HyperlinkRenderingMode: Equatable, Sendable {
  /// Do not encode OSC 8 hyperlink sequences.
  case disabled

  /// Encode OSC 8 hyperlink sequences when frame styles contain hyperlink metadata.
  case enabled
}

/// Controls keyboard protocol enablement.
public enum KeyboardProtocolMode: Equatable, Sendable {
  /// Enable Kitty keyboard only after active probes report support.
  case kittyIfAvailable

  /// Always request Kitty keyboard.
  case kittyRequired

  /// Never enable Kitty keyboard; parse legacy input only.
  case legacyOnly
}

/// Controls application mouse tracking.
public enum MouseTrackingMode: Equatable, Sendable {
  /// Enable any-event mouse tracking, including hover motion.
  case anyEvent

  /// Enable button-event mouse tracking.
  case buttonEvents

  /// Do not enable mouse tracking.
  case disabled
}

/// Controls whether startup consults terminfo underline declarations.
public enum UnderlineCompatibilityMode: Equatable, Sendable {
  /// Use the application's concrete underline rendering policy unchanged.
  case off

  /// Downgrade only axes absent from a valid ncurses terminfo entry.
  case terminfoDatabase
}

/// Configuration for a scoped live terminal application session.
public struct TerminalApplicationConfiguration: Equatable, Sendable {
  /// The default terminal application configuration.
  public static var `default`: Self {
    Self()
  }

  /// Terminal modes to acquire for the session.
  ///
  /// This low-level view remains for tests and protocol demos that need exact mode sets.
  /// Intent-level configuration should prefer the explicit protocol fields below.
  ///
  /// Setting it takes the set as exact, as building from a mode set does:
  /// ``cursorStyling``, ``enableBracketedPaste``, ``enableFocusEvents``,
  /// ``keyboardProtocol``, and ``mouseTracking`` are rewritten to match the set, and the
  /// other fields keep their values.
  ///
  /// Replace the set whole rather than inserting or removing one mode. Read from a
  /// configuration built from intent, it leaves out what depends on the terminal, such as
  /// the Kitty keyboard of ``KeyboardProtocolMode/kittyIfAvailable``, so writing an edited
  /// copy back turns that off.
  public var modes: Set<ModeLifecycle.Mode> {
    get {
      switch modeSelection {
      case .explicit(let modes):
        return Self.normalized(modes)
      case .intent:
        return resolvedIntentModes(capabilities: .conservativeDefault)
      }
    }
    set {
      cursorStyling =
        if let cursorStyle = Self.requestedCursorStyle(in: newValue) {
          .enabled(default: cursorStyle)
        } else {
          .disabled
        }
      enableBracketedPaste = newValue.contains(.bracketedPaste)
      enableFocusEvents = newValue.contains(.focusEvents)
      keyboardProtocol =
        newValue.contains(.kittyKeyboard) ? .kittyRequired : .legacyOnly
      mouseTracking =
        switch Self.requestedMouseTracking(in: newValue) {
        case .anyEvent:
          .anyEvent
        case .buttonEvents:
          .buttonEvents
        case nil:
          .disabled
        }
      modeSelection = .explicit(Self.normalized(newValue))
    }
  }

  /// Whether capability detection runs before startup.
  ///
  /// The default, ``CapabilityDetectionMode/passive``, sends no questions, so the terminal is
  /// never asked whether it clusters graphemes (DEC mode 2027). The session then goes by the
  /// terminal's detected identity: Ghostty, iTerm2, and WezTerm count as clustering, and every
  /// other or unknown terminal counts as not clustering, so a frame repairs the row after each
  /// multi-code-point grapheme.
  public var capabilityDetection: CapabilityDetectionMode
  /// Maximum time to await each serialized active-probe round, one second by default.
  ///
  /// A round ends sooner, after one round trip, when the terminal answers the round's DA1
  /// query. A terminal that answers nothing waits out the timeout twice at startup: once
  /// for the private-mode round, whose timeout skips the Kitty rounds, and once for the
  /// color round.
  public var activeProbeTimeout: Duration

  /// OSC 52 clipboard write policy.
  public var clipboardWriting: ClipboardWriteMode

  /// Cursor shape and color styling policy.
  public var cursorStyling: CursorStylingPolicy

  /// Whether bracketed paste mode should be enabled.
  public var enableBracketedPaste: Bool

  /// Whether focus events should be enabled.
  public var enableFocusEvents: Bool

  /// OSC 8 hyperlink rendering policy.
  public var hyperlinkRendering: HyperlinkRenderingMode

  /// Keyboard protocol policy.
  public var keyboardProtocol: KeyboardProtocolMode

  /// Progressive-enhancement flags requested whenever Kitty keyboard mode is active.
  public var kittyKeyboardFlags: KittyKeyboardFlags

  /// Mouse tracking policy.
  public var mouseTracking: MouseTrackingMode

  /// Whether draw transactions should use DEC synchronized output wrappers.
  public var synchronizedOutput: SynchronizedOutputPolicy

  /// Optional startup-only compatibility projection from terminfo declarations.
  public var underlineCompatibility: UnderlineCompatibilityMode

  /// Underline rendering policy applied to drawn frames.
  public var underlineRendering: UnderlineRenderingPolicy

  /// Application override for renderer color degradation policy.
  public var colorCapability: ColorCapabilityOverride

  /// Whether raw mode reads Ctrl-C and Ctrl-Z as keys, where a POSIX device otherwise
  /// interrupts and suspends the program for them.
  ///
  /// The owner of such a session ends the program on a Ctrl-C that nothing took, and pauses
  /// it with `TerminalSession.suspend()` on a Ctrl-Z that nothing took. Ctrl-\ still ends
  /// the program: the device raises `SIGQUIT` for it, and where the terminal sends it as a
  /// key, the input reader does. A Windows console always reads both as keys.
  package var readsInterruptKeys = false

  private var modeSelection: ModeSelection

  /// Creates a terminal application configuration from protocol intent.
  public init(
    activeProbeTimeout: Duration = .seconds(1),
    capabilityDetection: CapabilityDetectionMode = .passive,
    enableBracketedPaste: Bool = true,
    enableFocusEvents: Bool = true,
    mouseTracking: MouseTrackingMode = .disabled,
    keyboardProtocol: KeyboardProtocolMode = .kittyIfAvailable,
    kittyKeyboardFlags: KittyKeyboardFlags = .tesseraDefault,
    hyperlinkRendering: HyperlinkRenderingMode = .enabled,
    synchronizedOutput: SynchronizedOutputPolicy = .enabled,
    colorCapability: ColorCapabilityOverride = .detect,
    underlineRendering: UnderlineRenderingPolicy = .extended,
    underlineCompatibility: UnderlineCompatibilityMode = .off,
    clipboardWriting: ClipboardWriteMode = .disabled,
    cursorStyling: CursorStylingPolicy = .disabled
  ) {
    self.activeProbeTimeout = activeProbeTimeout
    self.capabilityDetection = capabilityDetection
    self.clipboardWriting = clipboardWriting
    self.cursorStyling = cursorStyling
    self.enableBracketedPaste = enableBracketedPaste
    self.enableFocusEvents = enableFocusEvents
    self.hyperlinkRendering = hyperlinkRendering
    self.keyboardProtocol = keyboardProtocol
    self.kittyKeyboardFlags = kittyKeyboardFlags
    self.mouseTracking = mouseTracking
    self.synchronizedOutput = synchronizedOutput
    self.colorCapability = colorCapability
    self.underlineRendering = underlineRendering
    self.underlineCompatibility = underlineCompatibility
    self.modeSelection = .intent
  }

  /// Creates a terminal application configuration from an exact mode set.
  ///
  /// The session decides for itself whether to turn on grapheme clustering, from what the
  /// terminal reports, so `ModeLifecycle.Mode.graphemeClustering` in `modes` is ignored.
  public init(
    activeProbeTimeout: Duration = .seconds(1),
    modes: Set<ModeLifecycle.Mode>,
    kittyKeyboardFlags: KittyKeyboardFlags = .tesseraDefault,
    synchronizedOutput: SynchronizedOutputPolicy = .enabled,
    colorCapability: ColorCapabilityOverride = .detect,
    underlineRendering: UnderlineRenderingPolicy = .extended,
    underlineCompatibility: UnderlineCompatibilityMode = .off,
    clipboardWriting: ClipboardWriteMode = .disabled
  ) {
    self.init(
      activeProbeTimeout: activeProbeTimeout,
      kittyKeyboardFlags: kittyKeyboardFlags,
      synchronizedOutput: synchronizedOutput,
      colorCapability: colorCapability,
      underlineRendering: underlineRendering,
      underlineCompatibility: underlineCompatibility,
      clipboardWriting: clipboardWriting
    )
    self.modes = modes
  }

  private static func normalized(
    _ modes: Set<ModeLifecycle.Mode>
  ) -> Set<ModeLifecycle.Mode> {
    var normalizedModes = modes.filter { mode in
      switch mode {
      case .mouseTracking, .cursorStyle, .graphemeClustering:
        return false
      case .altScreen, .bracketedPaste, .colorSchemeNotifications, .focusEvents,
        .kittyKeyboard, .rawMode:
        return true
      }
    }

    if let mouseTracking = requestedMouseTracking(in: modes) {
      normalizedModes.insert(.mouseTracking(mouseTracking))
    }

    if let cursorStyle = requestedCursorStyle(in: modes) {
      normalizedModes.insert(.cursorStyle(cursorStyle))
    }
    return normalizedModes
  }

  private static func requestedMouseTracking(
    in modes: Set<ModeLifecycle.Mode>
  ) -> MouseTracking? {
    var requestedButtonEvents = false
    for mode in modes {
      switch mode {
      case .mouseTracking(.anyEvent):
        return .anyEvent
      case .mouseTracking(.buttonEvents):
        requestedButtonEvents = true
      case .altScreen, .bracketedPaste, .colorSchemeNotifications, .cursorStyle,
        .focusEvents, .graphemeClustering, .kittyKeyboard, .rawMode:
        continue
      }
    }
    return requestedButtonEvents ? .buttonEvents : nil
  }

  /// Selects one requested cursor style deterministically when multiple payloads reach the
  /// configuration. Cursor styles have no broadest-wins superset, so ties are resolved by
  /// a private ordering over shape first, then RGB color components, with nil facets last.
  private static func requestedCursorStyle(
    in modes: Set<ModeLifecycle.Mode>
  ) -> CursorStyle? {
    var requestedStyle: CursorStyle?
    for mode in modes {
      switch mode {
      case .cursorStyle(let style) where style.shape != nil || style.color != nil:
        guard let currentStyle = requestedStyle else {
          requestedStyle = style
          continue
        }
        if cursorStyleSortValue(style) < cursorStyleSortValue(currentStyle) {
          requestedStyle = style
        }
      case .cursorStyle:
        continue
      case .rawMode, .altScreen, .bracketedPaste, .colorSchemeNotifications,
        .focusEvents, .graphemeClustering, .mouseTracking, .kittyKeyboard:
        continue
      }
    }
    return requestedStyle
  }

  private static func cursorStyleSortValue(
    _ style: CursorStyle
  ) -> (Int, Int, Int, Int) {
    let color = style.color
    return (
      style.shape.map(cursorShapeSortValue) ?? .max,
      color.map { Int($0.red) } ?? .max,
      color.map { Int($0.green) } ?? .max,
      color.map { Int($0.blue) } ?? .max
    )
  }

  private static func cursorShapeSortValue(_ shape: CursorShape) -> Int {
    switch shape {
    case .defaultUserShape:
      0
    case .blinkingBlock:
      1
    case .steadyBlock:
      2
    case .blinkingUnderline:
      3
    case .steadyUnderline:
      4
    case .blinkingBar:
      5
    case .steadyBar:
      6
    }
  }

  /// Whether the environment asks for no colour. As <https://no-color.org> specifies, only a
  /// non-empty `NO_COLOR` does.
  private static func hasNoColor(in environment: [String: String]) -> Bool {
    environment["NO_COLOR"]?.isEmpty == false
  }

  private static func hasDumbTerminal(in environment: [String: String]) -> Bool {
    guard let term = environment["TERM"]?.lowercased() else {
      return false
    }

    return term == "dumb" || term.hasPrefix("dumb-")
  }

  package func resolve(environment: [String: String]) -> TerminalApplicationResolution {
    resolve(
      environment: environment,
      terminfoDatabase: .system(environment: environment)
    )
  }

  package func resolve(
    environment: [String: String],
    terminfoDatabase: TerminfoDatabase
  ) -> TerminalApplicationResolution {
    var detectedCapabilities: TerminalCapabilities
    let runsActiveProbes: Bool
    switch capabilityDetection {
    case .active:
      detectedCapabilities = TerminalCapabilityDetector.detect(environment: environment)
        .preparingActiveProbes()
      runsActiveProbes = true
    case .disabled:
      detectedCapabilities = .conservativeDefault
      runsActiveProbes = false
    case .passive:
      detectedCapabilities = TerminalCapabilityDetector.detect(environment: environment)
      runsActiveProbes = false
    }

    if underlineCompatibility == .terminfoDatabase {
      detectedCapabilities.underlineDeclarations =
        terminfoDatabase.underlineDeclarations()
    }

    return resolve(
      capabilities: detectedCapabilities,
      runsActiveProbes: runsActiveProbes,
      hasDumbTerminal: Self.hasDumbTerminal(in: environment),
      hasNoColorEnvironment: Self.hasNoColor(in: environment)
    )
  }

  package func resolve(
    capabilities: TerminalCapabilities
  ) -> TerminalApplicationResolution {
    resolve(
      capabilities: capabilities,
      runsActiveProbes: false,
      hasDumbTerminal: false,
      hasNoColorEnvironment: false
    )
  }

  private func resolve(
    capabilities: TerminalCapabilities,
    runsActiveProbes: Bool,
    hasDumbTerminal: Bool,
    hasNoColorEnvironment: Bool
  ) -> TerminalApplicationResolution {
    let effectiveColorCapability = colorCapability.effectiveColorCapability(
      detected: capabilities.color,
      hasDumbTerminal: hasDumbTerminal,
      hasNoColorEnvironment: hasNoColorEnvironment
    )
    let resolvedUnderlineRendering = underlineRendering.resolved(
      compatibility: underlineCompatibility,
      declarations: capabilities.underlineDeclarations
    )

    let modes =
      switch modeSelection {
      case .explicit(let modes):
        Self.normalized(modes)
      case .intent:
        resolvedIntentModes(capabilities: capabilities)
      }

    return TerminalApplicationResolution(
      activeProbeTimeout: activeProbeTimeout,
      capabilities: capabilities,
      clipboardWriting: clipboardWriting,
      colorCapability: colorCapability,
      cursorStyling: cursorStyling,
      cursorStyle: Self.requestedCursorStyle(in: modes),
      effectiveColorCapability: effectiveColorCapability,
      enabledProtocolModes: modes,
      hasDumbTerminal: hasDumbTerminal,
      hasNoColorEnvironment: hasNoColorEnvironment,
      hyperlinkRendering: hyperlinkRendering,
      keyboardProtocol: keyboardProtocol,
      kittyKeyboardFlags: kittyKeyboardFlags,
      modes: modes,
      runsActiveProbes: runsActiveProbes,
      synchronizedOutput: synchronizedOutput,
      underlineRendering: resolvedUnderlineRendering,
    )
  }

  private func resolvedIntentModes(
    capabilities: TerminalCapabilities
  ) -> Set<ModeLifecycle.Mode> {
    var modes: Set<ModeLifecycle.Mode> = [.rawMode, .altScreen]

    // Each color-scheme notification re-runs the color round, which only active
    // detection sends, so passive and disabled detection never enable the mode.
    if capabilityDetection == .active {
      modes.insert(.colorSchemeNotifications)
    }

    if enableBracketedPaste {
      modes.insert(.bracketedPaste)
    }
    if enableFocusEvents {
      modes.insert(.focusEvents)
    }
    switch mouseTracking {
    case .anyEvent:
      modes.insert(.mouseTracking(.anyEvent))
    case .buttonEvents:
      modes.insert(.mouseTracking(.buttonEvents))
    case .disabled:
      break
    }

    switch keyboardProtocol {
    case .kittyIfAvailable where capabilities.kittyKeyboard == .supported:
      modes.insert(.kittyKeyboard)
    case .kittyRequired:
      modes.insert(.kittyKeyboard)
    case .kittyIfAvailable, .legacyOnly:
      break
    }

    if case .enabled(let defaultStyle) = cursorStyling, let defaultStyle {
      if defaultStyle.shape != nil || defaultStyle.color != nil {
        modes.insert(.cursorStyle(defaultStyle))
      }
    }

    return modes
  }
}

package struct TerminalApplicationResolution: Equatable, Sendable {
  package var activeProbeTimeout: Duration
  package var capabilities: TerminalCapabilities
  package var clipboardWriting: ClipboardWriteMode
  package var colorCapability: ColorCapabilityOverride
  package var cursorStyling: CursorStylingPolicy
  package var cursorStyle: CursorStyle?
  package var effectiveColorCapability: ColorCapability
  package var enabledProtocolModes: Set<ModeLifecycle.Mode>
  package var hasDumbTerminal: Bool
  package var hasNoColorEnvironment: Bool
  package var hyperlinkRendering: HyperlinkRenderingMode
  package var keyboardProtocol: KeyboardProtocolMode
  package var kittyKeyboardFlags: KittyKeyboardFlags
  package var modes: Set<ModeLifecycle.Mode>
  package var runsActiveProbes: Bool
  package var synchronizedOutput: SynchronizedOutputPolicy
  package var underlineRendering: UnderlineRenderingPolicy
}

private enum ModeSelection: Equatable, Sendable {
  case explicit(Set<ModeLifecycle.Mode>)
  case intent
}

extension ColorCapabilityOverride {
  package func effectiveColorCapability(
    detected: ColorCapability,
    hasDumbTerminal: Bool,
    hasNoColorEnvironment: Bool
  ) -> ColorCapability {
    guard !hasDumbTerminal, !hasNoColorEnvironment else {
      return .noColor
    }

    switch self {
    case .detect:
      return detected
    case .force(let capability):
      return capability
    }
  }
}

extension UnderlineRenderingPolicy {
  fileprivate func resolved(
    compatibility: UnderlineCompatibilityMode,
    declarations: TerminfoUnderlineDeclarations
  ) -> Self {
    guard compatibility == .terminfoDatabase else {
      return self
    }

    var resolved = self
    if declarations.style == .notDeclared {
      resolved.style = .singleOnly
    }
    if declarations.color == .notDeclared {
      resolved.color = .omit
    }
    return resolved
  }
}

extension TerminalCapabilities {
  package func preparingActiveProbes() -> Self {
    var capabilities = self
    capabilities.bracketedPaste = .probing
    capabilities.focusEvents = .probing
    capabilities.graphemeClustering = .probing
    capabilities.mouseTracking = .probing
    capabilities.kittyGraphics = .probing
    capabilities.kittyKeyboard = .probing
    capabilities.synchronizedOutput = .probing
    capabilities.osc8Hyperlinks = .notDetectable
    capabilities.osc52Clipboard = .notDetectable
    return capabilities
  }
}
