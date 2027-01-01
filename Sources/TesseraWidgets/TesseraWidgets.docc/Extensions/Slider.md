# ``TesseraWidgets/Slider``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "slider-card", alt: "A slider labelled Lamp at 40 percent.")
}

A number, or a range of numbers, set by sliding along a line.

## Overview

![A slider labelled Lamp at 40 percent, its thumb left of the middle.](slider-level)

A slider shows a number your app holds and asks for another. Give it a binding, the ends of
the track, and the step between two values:

@Snippet(path: "tessera/Snippets/TesseraWidgets/SliderViews", slice: "level")

The left and right arrows move the thumb one step, and Home and End take it to the first and the last
step. The up and down arrows never move a slider. Here the right arrow was pressed twice:

![The same slider at 50 percent.](slider-moved)

A press on the track brings the thumb there, and the thumb then follows the pointer until the
button is released. Escape puts it back.

### Set a range

![A slider labelled Warmth with two thumbs, reading 16 degrees to 22 degrees.](slider-range)

A range takes two thumbs. Space moves the focus from one to the other:

@Snippet(path: "tessera/Snippets/TesseraWidgets/SliderViews", slice: "range")

### Answer a change yourself

![A slider labelled Chirp every at 2.5 seconds, above the words The cricket takes note.](slider-answer)

A slider given a plain number moves only when your app answers `onChange(_:)` with a new one.
`format(.duration)` reads the number as a time in milliseconds:

@Snippet(path: "tessera/Snippets/TesseraWidgets/SliderViews", slice: "answer")

`onChange(_:)` hands you a ``SliderValue``: one number, or a range.

### Mark the track

![A slider labelled Mice with a tick at each whole number, above one labelled Plums in the accent color with ticks at each quarter.](slider-ticks)

`ticks(_:)` marks the track, and `sliderStyle(.accent)` fills it in the accent color:

@Snippet(path: "tessera/Snippets/TesseraWidgets/SliderViews", slice: "ticks")

### Disable a slider

![A dimmed slider labelled Boiler at 30, with The keeper has the key in italic under the label.](slider-disabled)

A disabled slider takes no focus, key, or click. `disabled(reason:)` says why:

@Snippet(path: "tessera/Snippets/TesseraWidgets/SliderViews", slice: "disabled")

A slider over a constant binding shows its value and takes no input either.

## Topics

### Creating a slider

- ``init(_:value:in:step:)-(_,Double,_,_)``
- ``init(_:value:in:step:)-(_,Binding<Double>,_,_)``
- ``init(_:values:in:step:)-(_,ClosedRange<Double>,_,_)``
- ``init(_:values:in:step:)-(_,Binding<ClosedRange<Double>>,_,_)``

### Its value

- ``onChange(_:)``
- ``SliderValue``
- ``unit(_:)``
- ``format(_:)``
- ``SliderFormat``
- ``ticks(_:)``
- ``SliderTicks``
- ``disabled(_:)``
- ``disabled(reason:)``

### Changing its look

- ``TesseraCore/View/sliderStyle(_:)``
- ``SliderStyle``
