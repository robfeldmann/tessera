import CustomDump
import TesseraLayout
import Testing

@testable import TesseraHarness

extension Spacer {
  /// An app's own type nested in an extension of a library type.
  struct ZStack {}
}

struct TypeNameTests {
  @Test
  func `a short name drops the module and every generic argument`() {
    let reflected = [
      "TesseraCore.TextRows",
      "TesseraLayout.VStack<TesseraCore.TupleView<(TesseraCore.TextRows, Int)>>",
      "MyApp.Outer<Int>.Inner<String>", "Text",
    ]

    expectNoDifference(
      reflected.map(TypeName.short), ["TextRows", "VStack", "Inner", "Text"])
  }

  @Test
  func `a private type in another module keeps its name and loses its build address`() {
    let reflected = "TesseraLayout.(unknown context at $104f0c1a8)._FrameLayout"

    #expect(TypeName.short(reflected) == "_FrameLayout")
    #expect(!TypeName.short(reflected).contains("$"))
  }

  @Test
  func `a module is the one that declares the type`() {
    let reflected = [
      "TesseraLayout.VStack<TesseraCore.TupleView<(TesseraCore.TextRows, Int)>>",
      "TesseraLayout.(unknown context at $104f0c1a8)._FrameLayout",
      "MyApp.Outer<Int>.Inner<String>",
      "(extension in MyApp):TesseraLayout.Outer<Swift.Int>.ZStack",
    ]

    expectNoDifference(
      reflected.map { TypeName.Names($0).module },
      ["TesseraLayout", "TesseraLayout", "MyApp", "MyApp"]
    )
    #expect(TypeName.Names(reflected[3]).short == "ZStack")
    let nested = String(reflecting: Spacer.ZStack.self)
    #expect(TypeName.Names(nested).module == "TesseraHarnessTests")
  }

  @Test
  func `a layout container reports the short name of its algorithm`() {
    let frame =
      "TesseraCore._LayoutContainer<TesseraLayout.(unknown context at $104f0c1a8)._FrameLayout, "
      + "TesseraCore.TextRows>"
    let padding =
      "TesseraCore._LayoutContainer<TesseraLayout.(unknown context at $1051d2e00)."
      + "_PaddingLayout, TesseraCore.ModifiedContent<TesseraCore.TextRows, Int>>"
    let custom = "TesseraCore._LayoutContainer<MyApp.Stagger<Int>, TesseraCore.TextRows>"

    #expect(TypeName.Names(frame).short == "_LayoutContainer")
    expectNoDifference(
      [frame, padding, custom].map { TypeName.Names($0).layout },
      ["_FrameLayout", "_PaddingLayout", "Stagger"])
  }

  @Test
  func `only a layout container has a layout`() {
    let reflected = [
      "TesseraLayout.HStack<TesseraCore.TextRows>", "TesseraCore.TextRows",
      "TesseraCore._LayoutContainer",
    ]

    expectNoDifference(reflected.map { TypeName.Names($0).layout }, [nil, nil, nil])
  }

  @Test
  func `the library's view lists are lists whatever they hold`() {
    let lists = [
      "TesseraCore.ForEach<Swift.Array<Swift.String>, TesseraCore.TextRows>",
      "TesseraCore.TupleView<(TesseraCore.TextRows, TesseraCore.TextRows)>",
      "TesseraCore.ConditionalView<TesseraCore.TextRows, TesseraCore.TextRows>",
      "TesseraCore.EmptyView", "Swift.Optional<TesseraCore.TextRows>",
    ]

    expectNoDifference(
      lists.map { TypeName.Names($0).isViewList }, Array(repeating: true, count: 5))
  }

  @Test
  func `a view of an app's own with a list's name is not a list`() {
    let views = [
      "MyApp.ForEach", "MyApp.TupleView<Swift.Int>",
      "MyApp.Optional<TesseraCore.TextRows>",
      "MyApp.Outer.EmptyView", "ForEach",
    ]

    expectNoDifference(
      views.map { TypeName.Names($0).isViewList }, Array(repeating: false, count: 5))
  }

  @Test
  func `a view that only has a list inside its arguments is not a list`() {
    let views = [
      "TesseraLayout.VStack<TesseraCore.TupleView<(Int, Int)>>", "TesseraCore.TextRows",
      "Swift.Array<TesseraCore.ForEach<Int, Int>>",
    ]

    expectNoDifference(
      views.map { TypeName.Names($0).isViewList }, Array(repeating: false, count: 3))
  }
}
