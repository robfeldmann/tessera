# ``TesseraWidgets/Checklist``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "checklist-card", alt: "Five steps of a feeding round: one done, one running, one failed, one pending, and one cancelled.")
}

Progress through a list of steps, which may be grouped into phases.

## Overview

![Five steps, each with a mark: the done one and the cancelled one struck through, the running one bold, and the failed one with the word failed and a line that says why.](checklist-steps)

Use a `Checklist` to show how far a job of several steps has got. The program sets the ``WorkStatus`` of each step; a person reads the list and doesn't tick it. Give it your own values, and make a ``ChecklistItem`` of each:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ChecklistViews", slice: "steps")

A step without a status reads as pending. A step that failed or was cancelled says so in words, so it reads without color too. A checklist without a step draws nothing.

### Group steps into phases

![Three phases. The first is folded, with 2 of 2 steps done; the other two show their steps.](checklist-phases)

Give a second builder to make a ``ChecklistPhase`` of each group. Each phase has a row with the count of its finished steps, and one folds when all its steps are finished, unless a person or your program chose otherwise:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ChecklistViews", slice: "phases")

`^` and `v` move between the phases, `←` and `→` close and open one, and `Enter`, `Space` or a click toggle it.

### Keep the open phases yourself

![The same day, with the first two phases open and the third folded.](checklist-expanded)

``expanded(_:)`` binds the set of open phases, so your program can open one, and hears the ones a person opens or closes:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ChecklistViews", slice: "expanded")

### Shrink it to a capsule

![A screen whose last row ends in a capsule that names the running step, 2 of 5 finished.](checklist-capsule)

``TesseraCore/View/checklistStyle(_:)`` sets how the checklists in a view show. ``ChecklistStyle/capsule`` is one row with the current step and the count of all: the running step, or else the first that failed, is pending, or asks.

@Snippet(path: "tessera/Snippets/TesseraWidgets/ChecklistViews", slice: "capsule")

![After Enter, the whole list in a popover above the capsule.](checklist-capsule-open)

`Enter` or a click opens the whole list in a popover above the capsule, or below it where there is no room above. `Esc`, `Tab` or a press elsewhere closes it.

### Remind of what is still open

![A row that says 3 steps still open, with a note under it that says to lock up at six.](checklist-reminder)

``ChecklistStyle/reminder`` counts the steps that are neither done nor cancelled, and ``note(_:)`` adds your own words. With nothing open it draws nothing.

@Snippet(path: "tessera/Snippets/TesseraWidgets/ChecklistViews", slice: "reminder")

![After Enter, the three open steps listed under the row.](checklist-reminder-open)

`Enter` or a click lists the open steps under the row.

## Topics

### Creating a checklist

- ``init(_:content:)``
- ``init(_:id:content:)``
- ``init(_:steps:phase:step:)``
- ``init(_:id:steps:stepID:phase:step:)``

### Describing steps and phases

- ``ChecklistItem``
- ``ChecklistPhase``
- ``WorkStatus``

### Folding and noting

- ``expanded(_:)``
- ``note(_:)``

### Changing its look

- ``TesseraCore/View/checklistStyle(_:)``
- ``ChecklistStyle``
