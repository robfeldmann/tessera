---
type: guide
description: 'How an app colours its code with a real grammar: a SyntaxHighlighter built on Tree-sitter, the versions that work together, and how to add a language.'
---

# Highlighting code

`Code`, `Diff`, and the code blocks of `MarkdownView` draw source code in the colours of the theme, but Tessera ships no grammar. An app chooses what reads its languages and installs it as a `SyntaxHighlighter`. This guide builds one for Python on [Tree-sitter](https://tree-sitter.github.io/tree-sitter/), the parser many editors use.

These views are still `@_spi(Kinds)`, so the import below needs that attribute.

## Add the packages

```swift
dependencies: [
  .package(url: "https://github.com/ChimeHQ/SwiftTreeSitter", from: "0.10.0"),
  .package(
    url: "https://github.com/tree-sitter/tree-sitter-python",
    .upToNextMinor(from: "0.23.6")
  ),
]
```

Give the target that draws the code the products `SwiftTreeSitter` and `TreeSitterPython`, beside Tessera's.

Two details matter here:

- **The grammar's version.** Version 0.25.0 of the Python grammar does not link when another package depends on it: its manifest leaves out `src/scanner.c`. The error names `tree_sitter_python_external_scanner_create`.
- **The address of `SwiftTreeSitter`.** It has moved to `tree-sitter/swift-tree-sitter`, but this version of the grammar names the old address. Use the same one, so that SwiftPM sees one package and not two.

## Write the highlighter

A highlighter is asked for the tokens of a source and returns ranges, each with a role. The theme decides what colour a role has.

```swift
import Foundation
import SwiftTreeSitter
@_spi(Kinds) import TesseraWidgets
import TreeSitterPython

struct PythonHighlighter: SyntaxHighlighter {
  /// Loading the grammar and its query is slow, so it happens once.
  private static let python = try? LanguageConfiguration(
    tree_sitter_python(), name: "Python")

  func tokens(for source: String, language: String) -> [SyntaxToken] {
    guard ["py", "python"].contains(language.lowercased()),
      let python = Self.python, let query = python.queries[.highlights]
    else { return [] }

    let parser = Parser()
    guard (try? parser.setLanguage(python.language)) != nil,
      let tree = parser.parse(source)
    else { return [] }

    return query.execute(in: tree)
      .resolve(with: .init(string: source))
      .highlights()
      .compactMap { highlight in
        guard let role = SyntaxRole(capture: highlight.name),
          let range = Range(highlight.range, in: source)
        else { return nil }
        // Tree-sitter's Swift package counts in UTF-16, Tessera in UTF-8.
        let lower = source.utf8.distance(from: source.startIndex, to: range.lowerBound)
        let upper = source.utf8.distance(from: source.startIndex, to: range.upperBound)
        return SyntaxToken(range: lower..<upper, role: role)
      }
  }
}
```

- **Offsets are UTF-8.** `SwiftTreeSitter` gives UTF-16 ranges. Without the conversion, every colour after an `é` or an emoji is out of place.
- **Tokens can overlap.** Tree-sitter often names one word twice, first as a variable and then as a function. The later of two equal ranges wins, and a token inside another is drawn on top, so the result needs no cleaning.
- **An unknown language has no tokens.** Its code is drawn plain.

Grammars name the parts of a source in their own words, so map those to Tessera's roles:

```swift
extension SyntaxRole {
  /// The role for the name a grammar gives a part of the source, such as
  /// `function.builtin`. Nil leaves the part as it is.
  init?(capture name: String) {
    switch name.prefix(while: { $0 != "." }) {
    case "comment": self = .comment
    case "constant", "escape", "number": self = .constant
    case "constructor", "type": self = .type
    case "embedded", "property", "variable": self = .plain
    case "function": self = .function
    case "keyword": self = .keyword
    case "operator", "punctuation": self = .punctuation
    case "string": self = .string
    default: return nil
    }
  }
}
```

## Install it

Put the highlighter on any view. All code inside that view uses it:

```swift
VStack(spacing: 1) {
  Code(source).language("python")
  Diff(patch)
}
.syntaxHighlighter(PythonHighlighter())
```

The language is the one given with `language(_:)`, or else the extension of the file's path. A diff takes its path from its own header, so `Diff` above needs no language. That is why the highlighter accepts both `py` and `python`.

A diff holds only parts of a file. Tree-sitter reads incomplete code, so those parts are coloured too, though a part that starts inside a long string can be read wrongly.

## Add a language

Add the grammar's package, load a second `LanguageConfiguration`, and choose between them by `language`. The mapping to roles can stay as it is until a grammar uses a name it lacks.

Before you settle on a grammar's version, build your app with it: other grammars have the same fault in their manifest as Python's 0.25.0, JavaScript's 0.25.0 among them.

## When the code stays plain

- **No language.** Name one with `language(_:)`, or give the path.
- **The grammar did not load.** `SwiftTreeSitter` reads the grammar's `highlights.scm` from a resource bundle beside the program. An app that is copied somewhere else needs the bundle copied with it: `TreeSitterPython_TreeSitterPython.bundle` on macOS, `.resources` on Linux and Windows. The `try?` above hides this error; use `try` while you set it up.

## How often it runs

Tessera asks again only when the source, the language, or the highlighter changes. It compares highlighters with `==`, so one with settings should hold them as properties: a changed setting then colours the code anew.
