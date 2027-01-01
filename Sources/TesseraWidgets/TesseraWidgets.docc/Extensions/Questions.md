# ``TesseraWidgets/Questions``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "questions-card", alt: "A question about a gate, with Yes picked and a Submit button.")
}

Multiple-choice questions for a person to answer, one at a time or all in a list.

## Overview

![A required question with three choices, one picked, and a Next button.](questions-first)

Use `Questions` when a program needs a few decisions from a person. Each ``Question`` has a
prompt, its choices, and the binding its answer goes to. A choice is a `Text` with a
`tag(_:)`, and `hint(_:)` puts a line about it beside it:

@Snippet(path: "tessera/Snippets/TesseraWidgets/QuestionViews", slice: "plan")

The program owns the answers, so they last as long as what it binds. `onSubmit(_:)` is
called when a person sends them with every `required()` question answered; without it there
is no button to send them. `step` is the number of the question shown, from 0. Pass it to
keep the place or to move among the questions yourself. A number past the last question
shows the last one.

### Take one answer or several

![Three days with boxes, one ticked, and a field for another day.](questions-several)

The type of the binding says how many answers there are. An optional value takes one
choice. A `Set` takes any number, drawn with boxes. A value that no choice is tagged with
shows nothing chosen and stays in the binding until a person chooses. Of two choices with
the same tag, the first is offered.

`written(_:prompt:)` adds a field for an answer in the person's own words. Where the
question has one answer, it is either a choice or the written text: writing lets go of the
selection, and choosing empties the text. With several answers the ticks and the text stand
together, as in "these two, and also".

### Build the choices and questions

![Three animals to choose from, the last with a line about it.](questions-choices)

Choices are built as the views of a stack are, with `if`, `switch` and `for`:

@Snippet(path: "tessera/Snippets/TesseraWidgets/QuestionViews", slice: "choices")

`hint(_:)` adds a line about a choice. The default style draws it; ``QuestionsStyle/list``
and ``QuestionsStyle/inline`` leave it out.

Questions are built the same way, and with `ForEach`. A question is known by where it is
written, or by `id(_:)`, so one that appears or goes leaves the others as they were. A
`for` loop knows a question only by its place in the loop, so a list that changes takes a
`ForEach`, or `id(_:)`.

Questions and choices draw nothing outside the braces of `Questions`, so a `ForEach` of them
that stands among other views, as in a `VStack`, shows nothing.

### Ask for words alone

![A question with a line under it and an empty field.](questions-words)

A question made with `text` has no choices. `description(_:)` puts a line under its prompt:

@Snippet(path: "tessera/Snippets/TesseraWidgets/QuestionViews", slice: "words")

### Show all the questions at once

![An answered question with its choices, a second one folded, and a count beside Submit.](questions-list)

``TesseraCore/View/questionsStyle(_:)`` sets how the questions are put. The default is a
question at a time. ``QuestionsStyle/list`` shows all of them, with the ones answered
folded to a row:

@Snippet(path: "tessera/Snippets/TesseraWidgets/QuestionViews", slice: "list")

### Ask one short question

![A question with Yes and No in a row, a Submit button and a line of help.](questions-inline)

``QuestionsStyle/inline`` fits a question among the text around it. The line beside the
button says what the keys do, and `hint(_:)` puts words of your own there:

@Snippet(path: "tessera/Snippets/TesseraWidgets/QuestionViews", slice: "inline")

### Answer from the keyboard

The arrows move among the choices and, where one answer holds, pick. A digit picks or
ticks the choice with that number, and Space does the same to the choice under the cursor.
Where one answer holds, Enter on a choice that is not picked picks it, and the next Enter
goes on. Enter on the last question sends the answers, and in the list it sends them from
any question. Sending needs every required answer: without one, Enter goes to the first
question that lacks it. `[` and Page Up go back a question. `]` and Page Down go on without
an answer where the question is not required and not the last.

## Topics

### Creating questions

- ``init(step:questions:)``
- ``Question``
- ``QuestionsBuilder``
- ``QuestionGroup``
- ``ChoiceBuilder``

### Sending the answers

- ``onSubmit(_:)``
- ``hint(_:)``

### Changing the look

- ``TesseraCore/View/questionsStyle(_:)``
- ``QuestionsStyle``
