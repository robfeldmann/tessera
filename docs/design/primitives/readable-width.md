---
kind: primitive
status: implemented
swift: []
---

# Readable width

Readable width keeps prose to a comfortable line length on wide terminals. It is the most cells a row of prose takes: 72 by default, and `.readableWidth(_:)` sets another for a view and what is in it. It is a measure for wrapping, not a frame: the view that draws prose reads it and wraps at it or at the width given, whichever is less. It draws nothing, holds no state, and has no focus, bindings, actions, keys, or pointer regions.

```swift
extension View {
    public func readableWidth(_ cells: Int) -> some View
}

MarkdownView(source).readableWidth(60)
```

The environment value behind the modifier is the library's own; an app sets it with the modifier. [MarkdownView](../kinds/md.md) and [DocumentView](../kinds/doc.md) read it.

## Prior art

- UIKit [`readableContentGuide`](https://developer.apple.com/documentation/uikit/uiview/readablecontentguide) - copy the idea of a readable measure that caps a text column's width. Reject its font-size-dependent width, its layout-guide object, and its built-in centring: Tessera measures in cells and leaves placement to the parent.
- SwiftUI `.frame(maxWidth:)` - a cap on a whole view. Readable width differs: what is not prose, such as code and tables, may be wider.

## Variants

| Configuration         | Behavior                                                                               |
| --------------------- | -------------------------------------------------------------------------------------- |
| No modifier           | Prose wraps at 72 cells, or at the width given when that is less.                      |
| `.readableWidth(n)`   | Prose in the view wraps at `n` cells or at the width given. The nearest modifier wins. |
| `n` below 1           | Taken as 1.                                                                            |
| `n` of 65,535 or more | No limit: no terminal is wider.                                                        |

- **Prose:** paragraphs, headings, list items and quotes. Code and tables are not held by it.
- **Width:** a wide grapheme counts two cells, so a CJK paragraph gets 36 characters a row at the default.
- **Source:** the source of a document being edited wraps at the same measure, with one cell more for the caret after a full row.
- **Text:** `Text` does not read it; a `Text` is capped with `.frame(maxWidth:)`.

## Requirements

- `prose wraps at 72 cells by default` (variants: no modifier).
- `a subtree readable width overrides the default` (variants: `.readableWidth(n)`).
- `a readable width below one is one` (variants: `n` below 1).
- `the largest readable width is no limit` (variants: `n` of 65,535 or more).
- `readable width counts cells not characters` (Width).

## Degradation

Readable width draws no glyphs and consumes no style or terminal capability. Its sizing is the same in ASCII-only, 16-color, and `NO_COLOR` modes. On a terminal narrower than the readable width it has no effect.

## Decisions

- **One value in cells (owner decision, 2026-10-18):** 72 by default, settable per subtree.
- **A maximum only (owner decision, 2026-10-18):** it does not fill the proposal or place anything; the parent's alignment places a narrower view.

## Inspiration

On a 120-column terminal, unbroken prose runs past the point where the eye can find the next line. Typographers keep body text to about 45-75 characters a line; 72 cells sits at the top of that range and matches the long-standing convention for plain-text email and commit message bodies.
