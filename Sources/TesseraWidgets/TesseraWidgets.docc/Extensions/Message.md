# ``TesseraWidgets/Message``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "message-card", alt: "A question from Ida on the left and an answer on a raised block at the right.")
}

One turn of a conversation: who said it, when, what was said, and what can be done with it.

## Overview

![A round avatar with NL, the name Noor Lindqvist and the time, and under them the words.](message-one)

Use a `Message` for each thing someone said. Give it the writer's name and the time as your program writes them, the words as any views, and their picture in the `avatar` slot:

@Snippet(path: "tessera/Snippets/TesseraWidgets/MessageViews", slice: "one")

It takes the whole width it is offered, and the words wrap. Name, time, avatar, and body can each be left out. A message with no body, no name, and nothing else draws nothing.

### Say which side it is on

![Ida's question at the left under her avatar, and the answer on a raised block at the right with its time under it.](message-sides)

Messages of the person at the program take ``MessageSide/trailing``. They stand at the right on a raised block, without a name, and their time goes under the words. A status or ``pending(_:)`` takes the place of that time:

@Snippet(path: "tessera/Snippets/TesseraWidgets/MessageViews", slice: "sides")

### Follow on from the message before

![Two lines from Sami under one avatar and name, the second marked Edited.](message-continued)

``continued(_:)`` leaves out the avatar, the name, and the time of a second message by the same writer. ``status(_:)`` writes a short quiet line under the body:

@Snippet(path: "tessera/Snippets/TesseraWidgets/MessageViews", slice: "continued")

### Show that it is still on its way

![An answer in faded words at the right, marked as sending.](message-pending)

``pending(_:)`` fades the words, and writes "Sending" under them, from `wording.message.sending`, unless the message has a status of its own:

@Snippet(path: "tessera/Snippets/TesseraWidgets/MessageViews", slice: "pending")

### Let people react

![A report about newts with two reactions under it: Congratulations 4, with a check for yours and the cursor on it, and Names? 2.](message-reactions)

Give ``reactions(_:)-(Binding<[MessageReaction]>)`` a binding to your ``MessageReaction``s. A press on a chip changes its ``MessageReaction/isOn`` and its count in your value, and the chips draw what the binding reads:

@Snippet(path: "tessera/Snippets/TesseraWidgets/MessageViews", slice: "reactions")

With a plain array, ``reactions(_:)-([MessageReaction])`` only counts them: they are drawn without caps and no key or click reaches them.

### Give it buttons

![A question with Copy, Reply and Delete under it, Copy marked by the cursor and Delete in the error color.](message-actions)

The buttons of ``actions(visibility:_:)`` are ``Button``s as anywhere else, and ``copyable(_:)`` adds a Copy button that puts the words on the clipboard. A body with no words, such as a picture alone, gets no Copy button:

@Snippet(path: "tessera/Snippets/TesseraWidgets/MessageViews", slice: "actions")

The buttons come into sight while the pointer is over the message, after a click on it, and while it is focused. Their row is there all the time, so nothing moves when they appear. ``MessageActionsVisibility/visible`` keeps them up.

A message with a button or a chip to press is one Tab stop. ← and →, or `h` and `l`, move over the buttons and then the reactions, Enter and Space press the one under the cursor, `c` copies, and a button's own key presses it. The cursor never starts on a destructive button. A focused message that has scrolled wholly out of sight answers none of these keys.

## Make a conversation

![A thread of one-line messages over an input, scrolled to the end, with the cursor on the Copy button of the last message but one.](message-thread)

Put messages straight into a `ScrollView` that follows its end, and give it a `focusGroup()` so the whole conversation is one Tab stop. Give the `Input` under it `prefersDefaultFocus()`, or the first message has the keys when the program starts. Shift-Tab goes from the input to the newest message, and ↑ and ↓ walk from message to message. Here ↑ was pressed once after Shift-Tab.

@Snippet(path: "tessera/Snippets/TesseraWidgets/MessageViews", slice: "thread")

### Show the end of a long history

A `ScrollView` builds every message on each frame. In a release build a key press in a conversation of copyable messages took about 30 ms at 100 messages, 200 ms at 1,000, and 1.7 s at 5,000, and about 10 ms with the last 100 of 5,000 shown. So show the newest ones and let the reader ask for more:

@Snippet(path: "tessera/Snippets/TesseraWidgets/MessageViews", slice: "window")

Keep the `ForEach` straight in the `ScrollView`. A reader who has scrolled up then stays on the same words while new messages push old ones out of the window. Inside a `VStack` the text moves up by each message that leaves.

## Change the look

``TesseraCore/View/messageStyle(_:)`` sets how the messages in a view draw. ``MessageStyle/bubble`` puts every side on a block:

![The same two messages, both on raised blocks.](message-bubble)

@Snippet(path: "tessera/Snippets/TesseraWidgets/MessageViews", slice: "bubble")

``MessageStyle/flat`` has no blocks and keeps everyone on the leading side:

![The same two messages, both plain and at the left: the question under its name, the answer under its time.](message-flat)

@Snippet(path: "tessera/Snippets/TesseraWidgets/MessageViews", slice: "flat")

## Topics

### Creating a message

- ``init(_:time:side:content:avatar:)``
- ``init(_:time:side:content:)``
- ``init(_:time:side:)``
- ``MessageSide``

### Saying how it stands

- ``continued(_:)``
- ``status(_:)``
- ``pending(_:)``

### Reacting and acting

- ``reactions(_:)-(Binding<[MessageReaction]>)``
- ``reactions(_:)-([MessageReaction])``
- ``MessageReaction``
- ``actions(visibility:_:)``
- ``MessageActionsVisibility``
- ``copyable(_:)``

### Changing its look

- ``TesseraCore/View/messageStyle(_:)``
- ``MessageStyle``
