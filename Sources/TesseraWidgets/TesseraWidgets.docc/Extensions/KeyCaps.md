# ``TesseraWidgets/KeyCaps``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "keycaps-card", alt: "Three keycaps, control, shift, and G, before the words Lock every gate.")
}

A keyboard shortcut, with each key on a cap of its own.

## Overview

![Three filled caps, control, shift, and G, before the words Lock every gate.](keycaps-gate)

Name the keys in the order a person presses them:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TextViews", slice: "keys")

The caps only show the shortcut. To make the keys work, use `keyBinding(_:_:label:priority:when:isEnabled:action:)`, and to list the keys that work now, use a ``KeyLegend``.

### Name the keys

| Name | Cap | ASCII |
| --- | --- | --- |
| `ctrl`, `control` | `⌃` | `ctrl` |
| `alt`, `option`, `opt` | `⌥` | `alt` |
| `shift` | `⇧` | `shift` |
| `cmd`, `command`, `meta`, `super`, `win` | `⌘` | `cmd` |
| `enter`, `return` | `⏎` | `enter` |
| `esc`, `escape` | `esc` | `esc` |
| `tab` | `⇥` | `tab` |
| `space` | `space` | `space` |
| `backspace` | `⌫` | `bksp` |
| `delete`, `del` | `⌦` | `del` |
| `up`, `down`, `left`, `right` | `↑ ↓ ← →` | `^ v < >` |
| `pageup`, `pagedown` | `⇞ ⇟` | `pgup`, `pgdn` |
| `home`, `end` | `↖ ↘` | `home`, `end` |

A single letter and a function key such as `f5` are drawn in upper case. Anything else is drawn as you wrote it.

### Fit a narrow row

![In nine columns, control and shift on the first line and G on the second.](keycaps-narrow)

A row that is too short continues on the next line. A cap is cut only when the row is narrower than the cap itself.

### Put a shortcut in a sentence

![Press control G before the goats notice, with control G on one cap.](keycaps-text)

In running text, use a `TextSpan` with the `key` token. The whole shortcut shares one cap, with a `+` between the names in your code:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TextViews", slice: "keyspan")

## Topics

### Creating keycaps

- ``init(_:_:)``
- ``init(_:)``
