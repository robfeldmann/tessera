import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor private var carousel: CarouselControl<some View> {
  CarouselControl {
    Text("one")
    Text("two")
    Text("three")
  }
  .slideHeight(.lines(3))
}

@Observable
private final class Model {
  var style = CarouselStyle.peek
  var moved: [Int] = []
  var text = ""
}

@MainActor
@Suite
struct `Carousel styles` {
  @Test
  func `a style reaches every carousel under it, and the nearest one wins`() {
    let view = VStack {
      carousel
      CarouselControl { carousel }.slideHeight(.lines(5)).carouselStyle(.arrows)
      carousel.carouselStyle(.automatic)
    }
    .carouselStyle(.strip)

    #expect(
      sentLooks(of: "carousel", in: view) == [
        .name("strip"), .name("arrows"), .name("arrows"), nil,
      ])
  }

  @Test(
    arguments: [
      (CarouselStyle.automatic, nil, "1 / 3"), (.peek, "peek", "1 / 3"),
      (.arrows, "arrows", "● ○ ○"), (.strip, "strip", "▐1▌"),
    ] as [(CarouselStyle, String?, String)])
  func `a carousel draws the look it is sent as`(
    style: CarouselStyle, sent: String?, mark: String
  ) {
    let view = carousel.carouselStyle(style)

    #expect(sentLooks(of: "carousel", in: view) == [sent.map { .name($0) }])
    #expect(drawnText(view, columns: 40, rows: 6).contains(mark))
  }

  @Test(
    arguments: [(CarouselStyle.arrows, "›"), (.peek, "›"), (.strip, "2")], [60, 24])
  func `a click and the keys move what is drawn`(
    look: (style: CarouselStyle, next: String), columns: Int
  ) throws {
    var moved: [Int] = []
    let screen = StyledScreen(columns: columns, rows: 6) {
      carousel.onChange { moved.append($0) }.carouselStyle(look.style)
    }

    try screen.click(look.next)
    screen.press(.tab)
    screen.press(.right)

    #expect(moved == [1, 2])
  }

  @Test
  func `the slide shown and the focus stay as the style changes`() {
    let model = Model()
    let screen = StyledScreen(columns: 40, rows: 6) {
      carousel.onChange { model.moved.append($0) }.carouselStyle(model.style)
    }
    screen.press(.tab)
    screen.press(.right)
    let focused = screen.graph.focusedIdentity

    for style in [CarouselStyle.arrows, .strip, .peek] {
      model.style = style
      #expect(screen.text.contains("two"), "\(style)")
      #expect(screen.graph.focusedIdentity == focused)
    }
    screen.press(.right)
    #expect(focused != nil)
    #expect(model.moved == [1, 2])
  }

  @Test
  func `what a slide holds keeps its focus and its text as the style changes`() {
    let model = Model()
    let screen = StyledScreen(columns: 40, rows: 8) {
      CarouselControl {
        Input(text: model.text).onChange { model.text = $0 }
      }
      .slideHeight(.lines(3))
      .carouselStyle(model.style)
    }
    screen.press(.tab)
    screen.press(.character("a"))
    let focused = screen.graph.focusedIdentity

    for (style, typed) in [(CarouselStyle.arrows, "b"), (.strip, "c"), (.peek, "d")] {
      model.style = style
      _ = screen.text
      #expect(screen.graph.focusedIdentity == focused)
      screen.press(.character(Character(typed)))
    }
    #expect(focused != nil)
    #expect(model.text == "abcd")
  }
}
