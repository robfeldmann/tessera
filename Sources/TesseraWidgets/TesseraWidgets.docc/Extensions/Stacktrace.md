# ``TesseraWidgets/Stacktrace``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "stacktrace-card", alt: "A card headed Fault, with the message and three calls, feed chosen.")
}

Where an error happened: what was thrown, the calls that led to it, and the source of the
call a person has chosen.

## Overview

![A card headed Fault over the message No mice left for the owl. Under it are the calls
serve, feed, 2 library frames and main, each with its file and line, then four lines of
Swift with line 12 marked.](stacktrace-failure)

Use a stack trace to report a failure that a person can follow back to its cause. Give it the
error as a ``StackError`` and the calls as ``StackFrame``s, the one that failed first:

@Snippet(path: "tessera/Snippets/TesseraWidgets/StacktraceViews", slice: "failure")

A ``StackFrame`` says its function, file, line and column, as far as you know them. Give it the
lines around the call with ``StackFrame/source(_:)``, and the source of the chosen call shows
under the list with the line that failed marked. Calls you mark with
``StackFrame/library(_:)`` are a library's: a run of them folds into one row, so your own code
stays in view.

@Snippet(path: "tessera/Snippets/TesseraWidgets/StacktraceViews", slice: "calls")

``StackSource`` numbers its lines from `firstLine` and marks the frame's own line unless you
name another with `failedLine`. The file's name picks the highlighting;
``TesseraWidgets/Stacktrace/language(_:)`` names a language instead.

### Read the calls

The arrow keys move through the calls, Home and End go to the first and the last, and a click
chooses the call under the pointer. Enter or Space opens or folds a run of library calls, as
do Right and Left. `c` copies the whole trace as text, and so does the Copy button.

![The same trace after Down, Down and Enter: the run of library calls is open and shows
resume and tick, and feed is still the chosen call.](stacktrace-library)

The library calls fold by themselves. When the trace has fewer rows than it needs, the calls
scroll under the error, and the source of the chosen one shows while there is room for both.

### Open a file from a call

![The call feed is chosen, its source shows under the list, and a line below the card says
Opened Rounds.swift.](stacktrace-choose)

Give ``TesseraWidgets/Stacktrace/onActivate(_:)`` what to do with a call. It hears Enter or a
double click on a call, with the call's number in your frames. Without it, Enter does nothing
on a call and the key legend names nothing for it.

To read or set which call is chosen, pass a binding to its number:

@Snippet(path: "tessera/Snippets/TesseraWidgets/StacktraceViews", slice: "choose")

While the binding holds `nil`, or a number past the calls, the first call that is not a
library's is chosen. A constant binding keeps the choice where it is.

### Choose a look

``TesseraCore/View/stacktraceStyle(_:)`` sets how a trace draws. The default,
``StacktraceStyle/frames``, is the card above. ``StacktraceStyle/mono`` writes plain lines, as
a log does, with every library call in the list and no source:

![The error and five calls written as lines of text, each starting with at, with a Copy
button beside the error.](stacktrace-mono)

@Snippet(path: "tessera/Snippets/TesseraWidgets/StacktraceViews", slice: "mono")

``StacktraceStyle/split`` stands the source to the right of the calls. Under 60 columns it goes
below them:

![The error over two columns: the calls at the left with serve chosen, and at the right the
source of serve with line 12 marked.](stacktrace-split)

@Snippet(path: "tessera/Snippets/TesseraWidgets/StacktraceViews", slice: "split")

### Say less

A trace with no calls shows the error alone:

![A card headed Fault with the message The gate is stuck.](stacktrace-message)

@Snippet(path: "tessera/Snippets/TesseraWidgets/StacktraceViews", slice: "message")

A trace with neither an error nor a call draws nothing and takes no room.

## Topics

### Creating a stack trace

- ``init(_:frames:)``
- ``init(_:frames:selection:)``

### Describing the failure

- ``StackError``
- ``StackFrame``
- ``StackSource``
- ``language(_:)``

### Opening a call

- ``onActivate(_:)``

### Styling

- ``StacktraceStyle``
- ``TesseraCore/View/stacktraceStyle(_:)``
