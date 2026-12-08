import TesseraCore

/// A settings page (`prefs`): a navigation of pages and a document of sections of rows,
/// each with a control. The program owns every setting. Its children are placed by their
/// role: a preview after the sections, an editor over the page.
@_spi(Kinds) public struct Prefs<Content: View>: KindView {
  package static var role: String { "prefs" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("title", \.title),
      KindProp("pages", \.pages),
      KindProp("page", \.page),
      KindProp("lead", \.lead),
      KindProp("sections", \.sections),
      KindProp("query", \.query),
      KindProp("cursor", \.cursor),
      KindProp("focus", \.focus),
      KindProp("editing", \.editing),
    ]
  }

  /// The page's brand title.
  public var title: String?
  /// The navigation's pages.
  public var pages: [PrefsPage] = []
  /// The id of the current page.
  public var page: String?
  /// A paragraph under the page title.
  public var lead: String?
  /// The document's sections.
  public var sections: [PrefsSection] = []
  /// The search text.
  public var query: String?
  /// The caret's UTF-16 offset in the search field.
  public var cursor: Int?
  /// The row or section id with the focus ring.
  public var focus: String?
  /// The row being edited with the keyboard.
  public var editing: PrefsEditing?

  private let content: Content

  package var descriptionLabel: String? { title }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {
      Slot(content)
    }
  }

  /// A settings page titled `title` of `pages`, showing `page` under `lead`, with
  /// `sections` or, for a non-empty `query`, the results of searching them, `cursor` the
  /// caret of the search field, `focus` the id with the focus ring, and `editing` the row
  /// being edited with the keyboard.
  public init(
    title: String? = nil,
    pages: [PrefsPage] = [],
    page: String? = nil,
    lead: String? = nil,
    sections: [PrefsSection] = [],
    query: String? = nil,
    cursor: Int? = nil,
    focus: String? = nil,
    editing: PrefsEditing? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.title = title
    self.pages = pages
    self.page = page
    self.lead = lead
    self.sections = sections
    self.query = query
    self.cursor = cursor
    self.focus = focus
    self.editing = editing
    self.content = content()
  }
}

extension Prefs where Content == EmptyView {
  /// A settings page titled `title` of `pages`, showing `page` under `lead`, with
  /// `sections` and no children.
  public init(
    title: String? = nil,
    pages: [PrefsPage] = [],
    page: String? = nil,
    lead: String? = nil,
    sections: [PrefsSection] = [],
    query: String? = nil,
    cursor: Int? = nil,
    focus: String? = nil,
    editing: PrefsEditing? = nil
  ) {
    self.init(
      title: title,
      pages: pages,
      page: page,
      lead: lead,
      sections: sections,
      query: query,
      cursor: cursor,
      focus: focus,
      editing: editing
    ) {}
  }
}
