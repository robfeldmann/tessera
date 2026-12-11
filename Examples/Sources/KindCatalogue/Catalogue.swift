import Tessera
@_spi(Kinds) import TesseraWidgets

/// One page of the reference, holding the states of the page's kinds.
///
/// Each page is an empty enum declared here with no states; the page's own file,
/// `<Page>.swift` beside this one, gives it ``states`` and ``gaps`` in an extension, so a page
/// is filled by adding its file and nothing else.
public protocol CataloguePage {
  /// The page's name, as a kind page's `page` field gives it: `Layout`, `Text`.
  static var title: String { get }

  /// The states of the page's kinds, grouped by kind in the order the page lists them.
  static var states: [KindState] { get }

  /// The states the page's kinds cannot show yet, each with what its kind lacks.
  static var gaps: [KindGap] { get }
}

extension CataloguePage {
  /// No states, until the page's file gives them.
  public static var states: [KindState] { [] }

  /// No gaps, until the page's file gives them.
  public static var gaps: [KindGap] { [] }
}

public enum LayoutPage: CataloguePage { public static let title = "Layout" }
public enum TextPage: CataloguePage { public static let title = "Text" }
public enum DataPage: CataloguePage { public static let title = "Data" }
public enum ListsPage: CataloguePage { public static let title = "Lists" }
public enum MotionPage: CataloguePage { public static let title = "Motion" }
public enum InputPage: CataloguePage { public static let title = "Input" }
public enum ChromePage: CataloguePage { public static let title = "Chrome" }
public enum WorkPage: CataloguePage { public static let title = "Work" }
public enum ElPage: CataloguePage { public static let title = "El" }

/// The catalogue of states: the one list the registrations, the goldens, the checks, the
/// coverage test, and the `elements` app read.
public enum Catalogue {
  /// One page's title, states, and gaps.
  public struct Page: Sendable {
    public let title: String
    public let states: [KindState]
    public let gaps: [KindGap]

    init(_ page: any CataloguePage.Type) {
      title = page.title
      states = page.states
      gaps = page.gaps
    }
  }

  /// The reference's nine pages, in the reference's order.
  public static let pages: [Page] = [
    Page(LayoutPage.self),
    Page(TextPage.self),
    Page(DataPage.self),
    Page(ListsPage.self),
    Page(MotionPage.self),
    Page(InputPage.self),
    Page(ChromePage.self),
    Page(WorkPage.self),
    Page(ElPage.self),
  ]

  /// Every state of every page, in page order.
  public static var states: [KindState] {
    pages.flatMap(\.states)
  }
}

/// A run of sample text in the reference's span style `tokens`, drawn in the nearest
/// terminal style: `strong` bold, `em` italic, `muted` and `dim` dim, and any other token
/// plain.
func span(_ text: String, _ tokens: SpanToken...) -> TextSpan {
  var attributes: TextAttributes = []
  for token in tokens {
    switch token {
    case .strong: attributes.insert(.bold)
    case .em: attributes.insert(.italic)
    case .muted, .dim: attributes.insert(.dim)
    default: break
    }
  }
  return TextSpan(text, style: Style(attributes: attributes))
}
