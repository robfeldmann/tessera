# Settings

Every setting Tessera reads: its values, its default, what it changes, and what overrides it.

## Overview

Three parties set something, and each has its own section below:

- The person running a program, with environment variables.
- The program, when it opens a terminal session, with ``/TesseraTerminal/TerminalApplicationConfiguration``.
- The program, on a view, with view modifiers.

Where settings disagree:

1. For colour, the person wins: `NO_COLOR` and `TERM=dumb` beat anything the program asks for.
2. A value the program sets in its configuration beats what Tessera detects about the terminal.
3. For motion, the program wins: `reducesMotion(_:)` on a view beats `TESSERA_REDUCE_MOTION`, both ways.
4. On views, the modifier nearest to a view wins, except where its section says otherwise.

## Set by the person running the program

Tessera reads these variables for a program running in a real terminal. The harness's headless commands, such as `tessera run` and `tessera shot`, describe their own terminal and ignore them.

### NO_COLOR

- **Values:** any value that is not empty, as <https://no-color.org> specifies. An empty `NO_COLOR` counts as unset.
- **Default:** unset.
- **Changes:** Tessera sends no foreground, background, or underline colour. Bold, underline, reverse video, and the other attributes stay, style roles use them to mark what colour would, and `tint(_:)` does nothing. Of the terminal's colours, a session with active capability detection asks only for the background, which decides the light or dark scheme.
- **Conflicts:** beats every colour setting of the program, `.force` and `setColorCapability(_:)` included.

### TERM

- **Values:** the terminal type, compared without regard to case.
- **Default:** unset.
- **Changes:** `dumb`, or a name starting with `dumb-`, turns colour off as `NO_COLOR` does, though it does not change which of its colours the terminal is asked for. Otherwise the name hints at the colour depth: one containing `truecolor` or `24bit` means 24-bit colour; one containing `256color` means 256 colours; one containing `color`, or starting with `ansi`, `vt`, or `xterm`, means 16 colours. Any other name, or none, leaves the depth unknown, which draws as 16 colours. `TERM` also helps recognise the terminal and names its terminfo entry, both described below.
- **Conflicts:** `dumb` beats every colour setting of the program. As a depth hint, `TERM` yields to `COLORTERM` and to the program's `colorCapability`.

### COLORTERM

- **Values:** `truecolor` or `24bit`, in any letter case. Other values are ignored.
- **Default:** unset.
- **Changes:** the terminal is taken to show 24-bit colour.
- **Conflicts:** beats the depth hint in `TERM`. `NO_COLOR`, `TERM=dumb`, and the program's `colorCapability` beat it.

### COLORFGBG

- **Values:** two or three fields separated by `;`, the last one a background colour slot, as some terminals set it (`15;0`).
- **Default:** unset, which means a dark background.
- **Changes:** a last field of `7` or `15` selects the light colour scheme, anything else the dark one. It changes `EnvironmentValues.colorScheme` and the colours of style roles. Only the view host behind `tessera launch` reads it; a ``/TesseraTerminal/TerminalSession`` does not.
- **Conflicts:** the background colour the terminal reports beats it. A terminal is asked only under active capability detection.

### TESSERA_REDUCE_MOTION

- **Values:** any value that is not empty, `0` and `false` included. An empty `TESSERA_REDUCE_MOTION` counts as unset.
- **Default:** unset, which leaves motion on.
- **Changes:** motion that is for looks alone is off: a spinner keeps its first frame, a shimmer has no band, a skeleton neither sweeps nor pulses, and a rate goes to a new value at once, and none of them asks for a tick. What changes is content goes on as before: a running timer counts, a `TimelineView` follows its schedule, and a toast leaves when its time is up. Only the view host behind `tessera launch` reads it; a ``/TesseraTerminal/TerminalSession`` does not.
- **Conflicts:** `reducesMotion(_:)` on a view beats it, both ways.

### TERMINFO and TERMINFO_DIRS

- **Values:** `TERMINFO` is a directory of compiled terminfo entries. `TERMINFO_DIRS` is a `:`-separated list of them, where an empty item stands for the system directories.
- **Default:** unset.
- **Changes:** where the entry named by `TERM` is looked up, which matters only when the program sets `underlineCompatibility` to `.terminfoDatabase`. The order is `TERMINFO`, then `~/.terminfo` (from `HOME`), then `TERMINFO_DIRS`, or the system directories when it is unset. The first entry found is used.
- **Conflicts:** an entry only takes underline styles or colours away from the program's `underlineRendering`, never adds them.

### TESSERA_TRACE

- **Values:** a file path.
- **Default:** unset or empty, which writes no trace.
- **Changes:** `tessera launch` replaces the file and appends one JSON record for each step of the app. The trace holds what was typed, except keys and pastes that went into a view marked secret. When the file cannot be created, the app does not start and the command exits with status 3. When a later write fails, the command reports it after the app ends and exits with status 3.
- **Conflicts:** none. Only `launch` reads it.

### Variables that only identify the terminal

These are not settings. A terminal or multiplexer sets them, and Tessera reads them to fill in `TerminalCapabilities.identity` and `TerminalCapabilities.isNested`. An empty value counts as unset.

- `TERM_PROGRAM`, `WT_SESSION`, `TERM`, `KONSOLE_VERSION`, and `VTE_VERSION` name the terminal. The first of them, in this order, that names a terminal Tessera knows wins.
- `TERM_PROGRAM_VERSION` records the version beside `TERM_PROGRAM`.
- `TMUX`, `STY`, or a `TERM` starting with `screen` or `tmux` mean the program runs inside a multiplexer.

Two behaviours follow from them. When the terminal does not answer whether it clusters graphemes, Tessera assumes that Ghostty, iTerm2, and WezTerm do, outside a multiplexer, and that any other terminal does not. Inside a multiplexer, a clipboard write is refused unless the program's clipboard policy allows passthrough. Under `.disabled` capability detection Tessera recognises nothing, so neither a terminal nor a multiplexer is detected.

## Set by the program when it opens a session

A program that opens a session with `TerminalSession.withApplicationTerminal(configuration:_:)` passes a ``/TesseraTerminal/TerminalApplicationConfiguration``. Its properties are listed here with their defaults. Where a `TerminalSession` method is named, it changes the setting while the session is open.

`HarnessCLI.main(registry:)` takes no configuration from the program. Its `launch` command uses the defaults with two changes: `capabilityDetection` is `.active`, and `clipboardWriting` is enabled with the default policy, multiplexer passthrough allowed. Because detection is active, the default `keyboardProtocol`, `.kittyIfAvailable`, takes effect on a terminal that reports the Kitty keyboard protocol.

### Detection

#### capabilityDetection

- **Values:** `.passive` reads environment variables only. `.active` also asks the terminal what it supports and for its colours at startup. `.disabled` does neither.
- **Default:** `.passive`.
- **Changes:** what Tessera knows about the terminal, and so the colour depth, the Kitty keyboard, and the shades style roles draw in. `NO_COLOR` and `TERM=dumb` apply under all three.
- **Conflicts:** an explicit value of another property beats what detection finds.

#### activeProbeTimeout

- **Values:** a `Duration`.
- **Default:** one second.
- **Changes:** how long each round of questions to the terminal waits for an answer. A terminal that answers ends the round sooner; one that never answers delays the first frame by two rounds.
- **Conflicts:** none. It matters only when the terminal is asked.

### Colour and drawing

#### colorCapability

- **Values:** `.detect`, or `.force` with `.truecolor`, `.indexed256`, `.ansi16`, or `.noColor`. Method: `setColorCapability(_:)`.
- **Default:** `.detect`, which takes the depth from `COLORTERM` and `TERM`, and draws 16 colours when neither says.
- **Changes:** the colour depth frames are written in. Deeper colours are mapped to the nearest one the depth has.
- **Conflicts:** `NO_COLOR` and `TERM=dumb` beat `.force`.

#### underlineRendering

- **Values:** an `UnderlineRenderingPolicy`: underline styles preserved or all drawn single, underline colours sent or omitted. `.extended` preserves and sends both; `.baseline` draws single underlines with no colour. Method: `setUnderlineRendering(_:)`.
- **Default:** `.extended`.
- **Changes:** how curly, dotted, dashed, and double underlines and their colours are written.
- **Conflicts:** `underlineCompatibility` can lower it at startup. With colour off, no underline colour is sent whatever the policy says.

#### underlineCompatibility

- **Values:** `.off` or `.terminfoDatabase`.
- **Default:** `.off`.
- **Changes:** `.terminfoDatabase` reads the terminfo entry of `TERM` at startup. When the entry declares no underline styles, underlines are drawn single; when it declares no underline colour, colour is omitted.
- **Conflicts:** an entry that cannot be read changes nothing. A later `setUnderlineRendering(_:)` replaces the lowered policy.

#### hyperlinkRendering

- **Values:** `.enabled` or `.disabled`. Method: `setHyperlinkRendering(_:)`.
- **Default:** `.enabled`.
- **Changes:** whether text that carries a link is written as an OSC 8 hyperlink.
- **Conflicts:** none.

#### synchronizedOutput

- **Values:** `.enabled` or `.disabled`. Method: `setSynchronizedOutput(_:)`.
- **Default:** `.enabled`.
- **Changes:** whether each frame is wrapped in synchronized output (DEC mode 2026), so that the terminal shows it at once.
- **Conflicts:** none. It does not depend on detection.

#### cursorStyling

- **Values:** `.disabled`, or `.enabled(default:)` with an optional cursor style. Method: `setCursorStyle(_:)`.
- **Default:** `.disabled`.
- **Changes:** whether Tessera sets the cursor's shape and colour. When disabled, it sends neither and ignores `setCursorStyle(_:)`.
- **Conflicts:** none.

### Input

#### keyboardProtocol

- **Values:** `.kittyIfAvailable`, `.kittyRequired`, or `.legacyOnly`. Method: `setKeyboardProtocol(_:)`.
- **Default:** `.kittyIfAvailable`.
- **Changes:** whether the Kitty keyboard protocol is turned on. `.kittyRequired` always asks for it. `.kittyIfAvailable` asks only after the terminal has reported support, so under `.passive` or `.disabled` detection it stays off at startup. `.legacyOnly` never asks.
- **Conflicts:** `.kittyIfAvailable` follows what the terminal reports, never its name.

#### kittyKeyboardFlags

- **Values:** a set of `KittyKeyboardFlags`.
- **Default:** `.tesseraDefault`: disambiguated escape codes, event types, and alternate keys.
- **Changes:** what the terminal reports while the Kitty keyboard protocol is on.
- **Conflicts:** none.

#### mouseTracking

- **Values:** `.disabled`, `.buttonEvents`, or `.anyEvent`, which includes movement with no button held. Method: `setMouseTracking(_:)`.
- **Default:** `.disabled`.
- **Changes:** which mouse events the terminal reports. While it reports any, its own text selection usually needs a modifier key.
- **Conflicts:** in a view app, the host raises tracking to what the views on screen need, so this value is the least it asks for, and `.disabled` does not keep the mouse off.

#### enableBracketedPaste

- **Values:** `true` or `false`.
- **Default:** `true`.
- **Changes:** whether a paste arrives as one paste event instead of as typed keys.
- **Conflicts:** none.

#### enableFocusEvents

- **Values:** `true` or `false`. Method: `setFocusEvents(_:)`.
- **Default:** `true`.
- **Changes:** whether the terminal reports that its window gained or lost focus.
- **Conflicts:** none.

#### modes

This is the low-level form of the settings above: the exact set of terminal modes the session turns on, for tests and protocol demonstrations. Assigning it replaces the modes that `enableBracketedPaste`, `enableFocusEvents`, `mouseTracking`, and `cursorStyling` would choose at startup. `keyboardProtocol` still decides the Kitty keyboard.

### Clipboard

#### clipboardWriting

- **Values:** `.disabled`, or `.enabled` with a `ClipboardWritePolicy`. The policy's `maximumPayloadBytes` defaults to 64 KiB, its `allowedTargets` to the clipboard alone, and its `allowsNestedTerminalPassthrough` to `false`.
- **Default:** `.disabled`.
- **Changes:** whether the program may write to the terminal's clipboard (OSC 52). Each write must also state the user's intent.
- **Conflicts:** inside a multiplexer a write is refused unless passthrough is allowed.

## Set by the program on a view

A modifier applies to a view and everything inside it. When the same setting is applied twice, the one nearest to a view wins, unless its section says otherwise. `environment(_:_:)` sets the matching value of `EnvironmentValues` directly.

### foreground(_:), bold(_:), italic(_:), underline(_:), and style(_:)

- **Values:** a `Color`, a `Bool` for each attribute, or a whole `Style`, of which `style(_:)` merges the parts that are set.
- **Default:** nothing set, so text draws in the terminal's own colours.
- **Changes:** the style that text inside the view inherits, `EnvironmentValues.defaultStyle`.
- **Conflicts:** a part of a view's own style beats the inherited one. `NO_COLOR` and `TERM=dumb` drop the colours.

### tint(_:)

- **Values:** a `Color`.
- **Default:** the accent colour of the terminal's palette.
- **Changes:** the accent role, including focus rings, and the selection fill made from it.
- **Conflicts:** does nothing when colour is off.

### lineLimit(_:)

- **Values:** `nil` or at least 1.
- **Default:** `nil`, as many rows as the text needs.
- **Changes:** how many rows each `Text` inside the view shows.
- **Conflicts:** a height that fits fewer rows beats it.

### truncationMode(_:)

- **Values:** `.tail`, `.head`, `.middle`, or `.clip`.
- **Default:** `.tail`.
- **Changes:** where a `Text` cuts its last row when rows are hidden, and so where it draws the truncation mark. `.clip` draws none.
- **Conflicts:** none.

### reducesMotion(_:)

- **Values:** a `Bool`, `true` when none is given.
- **Default:** what `TESSERA_REDUCE_MOTION` says, which leaves motion on when unset.
- **Changes:** whether the view and the views in it move for looks alone, as `TESSERA_REDUCE_MOTION` describes.
- **Conflicts:** beats the variable, so `reducesMotion(false)` keeps a view moving for a person who turned motion off. A terminal that draws a view itself, from its description, animates it its own way and ignores the setting.

### hoverEffectDisabled(_:)

- **Values:** a `Bool`, `true` when none is given.
- **Default:** `false`: a view that a press acts on shows the pointer resting on it.
- **Changes:** whether the views inside show the pointer resting on them. With the effect disabled for the whole page, the terminal reports presses, drags, and the wheel, and no other movement of the pointer.
- **Conflicts:** the outer one wins, so `hoverEffectDisabled(false)` inside a view that disables the effect does nothing.

### scrollIndicators(_:)

- **Values:** `.automatic` or `.hidden`.
- **Default:** `.automatic`, an indicator along each axis whose content overflows.
- **Changes:** whether scroll views inside the view draw indicators. A hidden indicator leaves its cells to the content.
- **Conflicts:** none.

### scrollIndicatorPlacement(_:)

- **Values:** `.reserved` or `.border`.
- **Default:** `.border` for a `ScrollView`, and `.reserved` for the other views that scroll: a column at the trailing edge of the view, or a row at its bottom, for each axis whose content overflows.
- **Changes:** where scroll views inside the view draw their indicators. Under `.border` the box around a scroll view draws the thumb of the vertical indicator on its right edge, with that edge as the track, and the scroll view keeps the column for its content. A horizontal indicator keeps its row.
- **Conflicts:** `.border` draws as `.reserved` unless the nearest box above the scroll view holds it with no other scroll view and no `border()` between them. A box carries the thumb of one overflowing scroll view; another one that overflows under the same box draws as `.reserved`.

### scrollIndicatorStyle(_:)

- **Values:** `.standard`, `.thin`, `.heavy`, `.outer`, `.inner`, `.dashed`, `.dotted`, or `.thumbOnly`, which has no track.
- **Default:** `.standard`.
- **Changes:** the glyphs of the thumb and the track of the scroll indicators inside the view: those of a `ScrollView`, a list, a table, a tree, a text editor, and a `ScrollIndicator` placed by hand. The thumb keeps its length, its place, and its colours.
- **Conflicts:** a thumb drawn on the edge of a box has its style's thumb, and the edge stands for the track. A terminal that draws a view itself, from its description, draws its own mark and ignores the style.

Modifiers that lay out a view or change how it takes input are part of the view rather than settings, and are documented with it. The modifiers that work on any view, such as `tone(_:)` and `frame(minWidth:maxWidth:minHeight:maxHeight:)`, are listed with the TesseraWidgets module.
