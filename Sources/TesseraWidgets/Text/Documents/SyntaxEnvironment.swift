import TesseraCore

/// The cells a tab of code goes to the next multiple of, by language.
package struct CodeTabWidth: Sendable {
  /// Two cells in every language.
  package static let standard = Self { _ in 2 }

  private let width: @Sendable (String?) -> Int

  package init(_ width: @escaping @Sendable (String?) -> Int) {
    self.width = width
  }

  /// The width for code of `language`, `nil` for code that names none.
  package func cells(for language: String?) -> Int {
    max(width(language), 1)
  }
}

private enum CodeTabWidthKey: EnvironmentKey {
  static var defaultValue: CodeTabWidth { .standard }
}

private enum SyntaxHighlighterKey: EnvironmentKey {
  static var defaultValue: (any SyntaxHighlighter)? { nil }
}

extension EnvironmentValues {
  /// How wide the tabs of the code here are.
  package var codeTabWidth: CodeTabWidth {
    get { self[CodeTabWidthKey.self] }
    set { self[CodeTabWidthKey.self] = newValue }
  }

  /// What colours the code here; `nil` leaves it plain.
  package var syntaxHighlighter: (any SyntaxHighlighter)? {
    get { self[SyntaxHighlighterKey.self] }
    set { self[SyntaxHighlighterKey.self] = newValue }
  }
}

extension View {
  /// Sets the width of a tab in the code of this view: a tab goes to the next multiple of
  /// `cells`, counted from the start of its line. Two is the default.
  @_spi(Kinds)
  public func codeTabWidth(_ cells: Int) -> some View {
    codeTabWidth { _ in cells }
  }

  /// Sets the width of a tab in the code of this view by the language of the code, `nil`
  /// for code that names none.
  ///
  /// ```swift
  /// ContentView()
  ///   .codeTabWidth { $0 == "fish" ? 4 : 2 }
  /// ```
  @_spi(Kinds)
  public func codeTabWidth(_ cells: @escaping @Sendable (_ language: String?) -> Int)
    -> some View
  {
    environment(\.codeTabWidth, CodeTabWidth(cells))
  }

  /// Colours the code of this view with `highlighter`.
  ///
  /// Code that names no language, and code under no highlighter, stays plain.
  @_spi(Kinds)
  public func syntaxHighlighter(_ highlighter: some SyntaxHighlighter) -> some View {
    environment(\.syntaxHighlighter, highlighter)
  }
}

extension SyntaxHighlighter {
  /// Whether `other` is this highlighter, and so gives the same tokens.
  func isSame(as other: any SyntaxHighlighter) -> Bool {
    other as? Self == self
  }
}
