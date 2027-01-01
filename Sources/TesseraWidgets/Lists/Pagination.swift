@_spi(Kinds) import TesseraCore

/// Moves through a long collection one page at a time. It can say which items are on screen
/// between two arrows, list the page numbers, or offer to load further items.
///
/// Give it a binding to the current page, counted from 1, and a press or a key writes the
/// page it asks for:
///
/// ```swift
/// @State private var page = 1
///
/// Pagination(page: $page, total: 148, pageSize: 10, noun: "files")
/// ```
///
/// A program that keeps the page elsewhere gives the number and takes the one asked for in
/// ``onChange(_:)``. Without that action it is only read: it takes no focus, key or press.
/// A `.constant` binding takes no page, so its arrows and numbers are read the same way,
/// whatever ``onChange(_:)`` says; the chip of ``more(_:)`` still calls ``onMore(_:)``.
///
/// Everything it says is worked out from what it is given. `total` and `pageSize` make the
/// range, `21–30 of 148 files`, and count the pages; `pages` counts them outright. With
/// neither, the number of pages is unknown: the text is `Page 4`, and there is always a page
/// after. A page outside the pages is read as the nearest of them.
///
/// ``TesseraCore/View/paginationStyle(_:)`` chooses between two one-row forms.
/// ``PaginationStyle/range``, the default, starts with the text and ends with the arrows
/// `‹` `›`. ``PaginationStyle/pages`` puts the arrows on both sides of numbered slots, all as
/// wide as the longest number, with caps around the current one; there are never more than
/// seven, and `…` stands for the numbers that are skipped.
///
/// A pagination with something to press is one stop of the Tab order. In it, Left and Right
/// (or `h` and `l`) turn the page, and Home and End (or `g` and `G`) go to the first and the
/// last. A key with nowhere to go is left to the views around. With focus the current page of
/// a strip, or the arrows of a range that can move, turn into the focus chip. Clicking an
/// arrow, or a page other than the one shown, turns to it.
///
/// A focused pagination that is left with nothing to press, such as one whose last items
/// have loaded, keeps the focus and shows it on what it says instead, and takes no key.
/// Once focus moves on, it is no stop of the Tab order.
///
/// Inside `disabled()` a pagination takes no focus, key or press. It is not drawn dimmed.
public struct Pagination: View {
  private let page: Binding<Int>?
  private let number: Int?
  private let pages: Int?
  private let total: Int?
  private let pageSize: Int?
  private let noun: String?
  private var isMore = false
  private var isLoading = false
  private var changeAction: ((Int) -> Void)?
  private var moreAction: (() -> Void)?

  public var body: some View {
    var control = PaginationControl(
      page: page?.wrappedValue ?? number, pages: pages, total: total, size: pageSize,
      label: noun
    )
    .more(isMore)
    .loading(isLoading)
    // A constant binding takes no page, so nothing asks for one; more items are not a
    // page, and the chip still asks for them.
    if page?.isConstant != true, page != nil || changeAction != nil {
      control = control.onChange { [page, changeAction] asked in
        page?.wrappedValue = asked
        changeAction?(asked)
      }
    }
    if let moreAction {
      control = control.onMore(moreAction)
    }
    return control
  }

  /// A pagination showing `page` of `pages`, or of as many as `total` items make at
  /// `pageSize` a page, with its items called `noun`. What a person asks for goes to
  /// ``onChange(_:)``.
  public init(
    page: Int? = nil,
    pages: Int? = nil,
    total: Int? = nil,
    pageSize: Int? = nil,
    noun: String? = nil
  ) {
    self.page = nil
    number = page
    self.pages = pages
    self.total = total
    self.pageSize = pageSize
    self.noun = noun
  }

  /// A pagination showing and changing `page`, counted from 1, of `pages`, or of as many as
  /// `total` items make at `pageSize` a page, with its items called `noun`.
  public init(
    page: Binding<Int>,
    pages: Int? = nil,
    total: Int? = nil,
    pageSize: Int? = nil,
    noun: String? = nil
  ) {
    self.page = page
    number = nil
    self.pages = pages
    self.total = total
    self.pageSize = pageSize
    self.noun = noun
  }

  /// This pagination at the foot of a long list, when `more` is true: a thin line and under
  /// it, centred, a chip that asks for the next items, saying how many remain, or a note that
  /// everything is shown. It takes two rows and draws the same in every ``PaginationStyle``.
  ///
  /// The chip calls ``onMore(_:)`` for a click, Enter or Space, and never asks for a page by
  /// number. Without that action it is only read.
  public func more(_ more: Bool = true) -> Self {
    var pagination = self
    pagination.isMore = more
    return pagination
  }

  /// This pagination showing that what was asked for is on its way, when `loading` is true:
  /// a spinner follows the range, stands where the current number was, or takes over from the
  /// chevron on the chip. The chip asks for nothing while it loads.
  public func loading(_ loading: Bool = true) -> Self {
    var pagination = self
    pagination.isLoading = loading
    return pagination
  }

  /// This pagination calling `action` with the number of the page a person asks to see, after
  /// writing it to the binding, if it has one.
  public func onChange(_ action: @escaping (Int) -> Void) -> Self {
    var pagination = self
    pagination.changeAction = action
    return pagination
  }

  /// This pagination doing `action` when a person asks its chip for the next items.
  public func onMore(_ action: @escaping () -> Void) -> Self {
    var pagination = self
    pagination.moreAction = action
    return pagination
  }
}
