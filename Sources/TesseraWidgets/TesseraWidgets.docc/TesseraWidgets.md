# ``TesseraWidgets``

@Metadata {
    @PageImage(purpose: icon, source: "widgets-icon", alt: "Octopus icon.")
    @PageImage(purpose: card, source: "widgets-card", alt: "Mosaic of an octopus with eight curling arms.")
    @PageColor(orange)
}

Text, icons, badges, and cards, views that scroll, split, and navigate, a legend of keys, and views that follow the time.

## Overview

A ``Text`` draws words, wrapped or cut to fit, and an ``Icon``, a ``Badge``, and ``KeyCaps`` draw a sign, a state, and a shortcut beside them.

A ``NavigationStack`` shows one screen at a time from a path the program holds: its root, then the screen for each element. The screens under the top one keep their state, and Esc goes back. A page with room for two views lays them out itself: it keeps the stack around the first, so a resize keeps that view's state, leaves the path empty, and draws the second beside it.

A ``ScrollView`` draws a ``ScrollIndicator`` along each axis its content overflows, and keeps the whole frame for content that fits. `scrollIndicators(_:)` with ``ScrollIndicatorVisibility/hidden`` turns the indicators off, and `scrollIndicatorStyle(_:)` draws them with another ``ScrollIndicatorStyle``.

A log is a scroll view with ``ScrollView/followsEnd()``: it opens at its end and stays there as lines come in, until the reader scrolls away.

A program reads the size of a scroll view's content, the size of its container, and the offset it draws at as a ``ScrollGeometry``, through `onScrollGeometryChange(for:of:action:)` on any view that holds the scroll view. With it a program can page by its own keys, or show whether there is anything to scroll. The action runs only when the value the program makes from the geometry changes.

A ``SplitView`` puts panes side by side or one under another, with dividers a person can move. A ``KeyLegend`` names the keys that work now.

A ``TimelineView`` is how a program reads time: its content is evaluated at each beat of a schedule and handed the time, and the time the view appeared, as a ``TimelineContext``.

A ``Button`` runs an action when it is clicked or its key is pressed, ``Buttons`` joins several into one control, and a ``Toggle`` shows a setting that is on or off. A ``Picker`` chooses one of several options, a ``Slider`` sets a number or a range, and a ``DatePicker`` chooses a day or a range of days. `disabled(_:)` turns off every control in a view.

An ``Input`` takes a line of text, an ``Editor`` many, and a ``OneTimeCodeField`` a code of one character to a cell. A ``Field`` puts a label over any control, and a hint or an error under it.

A ``Tree`` shows your own values as an outline whose branches fold, such as files in folders, and a ``JSON`` view does the same for a JSON text, such as a server's reply.

A ``List`` shows rows a person moves through and selects one of, each usually an ``Item``. It scrolls when it has more rows than its room. A ``SearchPanel`` is a sheet over the page that finds one row among many, such as a command palette.

A ``Table`` shows rows of cells in columns, which a person can select, pick and sort.

A ``TabBar`` shows the places of an app, one of them current, a ``Breadcrumb`` the path to the current one, and a ``Pagination`` the page of a long collection. A ``Carousel`` shows views one at a time.

While something is on its way, a ``ProgressView`` shows how far it has got, a ``Skeleton`` its shape, and a ``Shimmer`` a line about it. ``Elapsed`` counts how long it takes, and a ``Rate`` follows a changing speed.

A ``KeyValueView`` states the facts about one thing, and ``Stats`` the headline figures of a page. A ``Gauge`` shows how full something is. An ``Avatar`` says who, and ``Avatars`` who is in a group. A ``Message`` is one turn of a conversation. A ``Chart`` shows the shape of many numbers.

A ``Code`` shows source with line numbers, marks, and folds, in the colors of a ``SyntaxHighlighter`` your program brings. A ``Diff`` shows what changed in it, and ``ANSIText`` what another program printed.

A ``MarkdownView`` shows Markdown to read, and a ``DocumentView`` has a text commented on or
edited in place.

A ``Stacktrace`` shows where an error happened: what was thrown, the calls that led to it, and
the source of one of them.
A ``Checklist`` shows how far a list of steps has got.

A ``Status`` strip keeps short facts at an edge of the window. An ``Overlay`` is a card over the page, or a sheet docked to one of its sides, and a ``Confirm`` asks yes or no before a change. ``Toasts`` say what was done, in short messages that leave by themselves.

An ``Attachment`` shows a file with its upload and what can be done with it, and an ``Image`` a picture of your own pixels.

``Questions`` asks a person to choose among answers or write their own.

A ``Menu`` opens a list of actions from a button, and a ``MenuBar`` keeps the menus of an app in one row. Each row is a ``MenuItem``.

## Topics

### Text and signs

- ``Text``
- ``Icon``
- ``Badge``
- ``KeyCaps``

### Documents

- ``MarkdownView``
- ``DocumentView``
- ``DocumentFormat``
- ``DocumentComment``
- ``DocumentCommentTarget``
- ``DocumentCommentDraft``

### Buttons and choices

- ``Button``
- <doc:HeldKeysAndClicks>
- ``ButtonRole``
- ``ButtonStyle``
- ``TesseraCore/View/buttonStyle(_:)``
- ``Buttons``
- ``ButtonsStyle``
- ``TesseraCore/View/buttonsStyle(_:)``
- ``Toggle``
- ``ToggleStyle``
- ``ToggleStyleConfiguration``
- ``BuiltInToggleStyle``
- ``TesseraCore/View/toggleStyle(_:)``
- ``Picker``
- ``PickerStyle``
- ``TesseraCore/View/pickerStyle(_:)``
- ``DatePicker``
- ``DatePickerStyle``
- ``TesseraCore/View/datePickerStyle(_:)``
- ``CalendarDay``
- ``CalendarMonth``
- ``ControlSize``
- ``Slider``
- ``SliderValue``
- ``SliderFormat``
- ``SliderTicks``
- ``SliderStyle``
- ``TesseraCore/View/sliderStyle(_:)``
- ``TesseraCore/View/disabled(_:)``

### Fields

- ``Input``
- ``InputStyle``
- ``TesseraCore/View/inputStyle(_:)``
- ``Editor``
- ``EditorStyle``
- ``TesseraCore/View/editorStyle(_:)``
- ``ButtonContent``
- ``TesseraCore/View/characterLimit(_:)``
- ``Field``
- ``FieldStyle``
- ``TesseraCore/View/fieldStyle(_:)``
- ``OneTimeCodeField``
- ``OneTimeCodeFieldMask``
- ``OneTimeCodeFieldState``
- ``OneTimeCodeFieldStyle``
- ``TesseraCore/View/oneTimeCodeFieldStyle(_:)``

### Questions

- ``Questions``
- ``Question``
- ``QuestionsBuilder``
- ``QuestionGroup``
- ``ChoiceBuilder``
- ``ChoiceGroup``
- ``Choice``
- ``QuestionsStyle``
- ``TesseraCore/View/questionsStyle(_:)``

### Menus

- ``Menu``
- ``MenuItem``
- ``MenuAlign``
- ``MenuStyle``
- ``TesseraCore/View/menuStyle(_:)``
- ``MenuBar``
- ``MenuBarMenu``
- ``MenuBarStyle``
- ``TesseraCore/View/menuBarStyle(_:)``

### Lists

- ``List``
- ``Item``
- ``RowActivation``
- ``TesseraCore/View/rowActivates(on:)``
- ``SearchPanel``
- ``SearchPanelItem``
- ``SearchPanelAction``
- ``SearchPanelMark``
- ``SearchPanelChip``
- ``SearchPanelLayout``
- ``SearchPanelPreview``
- ``SearchPanelSize``
- ``SearchPanelState``
- ``Chip``

### Tables

- ``Table``
- ``TableColumn``
- ``TableCell``
- ``TableSort``
- ``TableSortOrder``
- ``ColumnBuilder``

### Data

- ``Tree``
- ``TreeItem``
- ``JSON``

### Steps of work

- ``Checklist``
- ``ChecklistItem``
- ``ChecklistPhase``
- ``ChecklistStyle``

### Windows and the status strip

- ``Status``
- ``StatusItem``
- ``Overlay``
- ``OverlaySide``
- ``OverlaySize``
- ``OverlayStyle``
- ``TesseraCore/View/overlayStyle(_:)``
- ``Confirm``
- ``Toasts``
- ``TesseraCore/View/toasts(_:)``

### Frames and headings

- ``Card``
- ``CardStyle``
- ``CardPreview``
- ``WorkStatus``
- ``TesseraCore/View/cardStyle(_:)``
- ``Section``
- ``Rule``
- ``RuleKind``

### Places with nothing in them

- ``Empty``
- ``EmptyStyle``
- ``TesseraCore/View/emptyStyle(_:)``

### Code

- ``Code``
- ``CodeFold``
- ``CodeMark``
- ``LongLines``
- <doc:HighlightingCode>
- ``SyntaxHighlighter``
- ``SyntaxToken``
- ``SyntaxRole``
- ``TesseraCore/View/syntaxHighlighter(_:)``
- ``TesseraCore/View/codeTabWidth(_:)-(Int)``
- ``TesseraCore/View/codeTabWidth(_:)-((String?)->Int)``

### Changes and output

- ``Diff``
- ``DiffHunk``
- ``DiffStyle``
- ``TesseraCore/View/diffStyle(_:)``
- ``ANSIText``

### Errors

- ``Stacktrace``
- ``StackError``
- ``StackFrame``
- ``StackSource``
- ``StacktraceStyle``
- ``TesseraCore/View/stacktraceStyle(_:)``

### Waiting

- ``ProgressView``
- ``SpinnerStyle``
- ``TesseraCore/View/spinnerStyle(_:)``
- ``Elapsed``
- ``ElapsedFormat``
- ``Rate``
- ``Skeleton``
- ``SkeletonShape``
- ``SkeletonStyle``
- ``TesseraCore/View/skeletonStyle(_:)``
- ``Shimmer``
- ``ShimmerStyle``
- ``TesseraCore/View/shimmerStyle(_:)``

### Facts and figures

- ``KeyValueView``
- ``KeyValueItem``
- ``KeyValueViewStyle``
- ``TesseraCore/View/keyValueViewStyle(_:)``
- ``Stats``
- ``StatsItem``

### People

- ``Avatar``
- ``Avatars``

### Conversations

- ``Message``
- ``MessageSide``
- ``MessageReaction``
- ``MessageActionsVisibility``
- ``MessageStyle``
- ``TesseraCore/View/messageStyle(_:)``

### Charts

- ``Chart``
- ``ChartBar``
- ``ChartValue``
- ``ChartSeries``
- ``ChartSegment``
- ``ChartMark``
- ``ChartColumn``
- ``ChartLineStyle``
- ``TesseraCore/View/chartLineStyle(_:)``

### Levels

- ``Gauge``
- ``GaugePart``
- ``GaugeMark``
- ``Thresholds``
- ``GaugeStyle``
- ``TesseraCore/View/gaugeStyle(_:)``

### Files and pictures

- ``Attachment``
- ``AttachmentState``
- ``AttachmentStyle``
- ``TesseraCore/View/attachmentStyle(_:)``
- ``Image``
- ``Picture``

### Stack options

- ``Justification``

### Size and color of any view

- ``TesseraCore/View/tone(_:)``
- ``TesseraCore/View/hidden(_:)``
- ``TesseraCore/View/grow(_:)``
- ``TesseraCore/View/shrink(_:)``
- ``TesseraCore/View/basis(_:)``
- ``TesseraCore/View/frame(minWidth:maxWidth:minHeight:maxHeight:)``
- ``Tone``
- ``Basis``
- ``Extent``

### What a view says about itself

- ``TesseraCore/View/accessibilityLabel(_:)``
- ``TesseraCore/View/help(_:)``
- ``TesseraCore/View/link(_:)``
- ``TesseraCore/View/role(_:)``
- ``TesseraCore/View/mark(_:)``
- ``Mark``

### Screens and panes

- ``NavigationStack``
- ``SplitView``
- ``SplitViewPane``
- ``SplitViewPaneSizing``
- ``SplitViewStyle``
- ``TesseraCore/View/splitViewStyle(_:)``

### Places and pages

- ``TabBar``
- ``TabBarKeys``
- ``TabBarStyle``
- ``TesseraCore/View/tabBarStyle(_:)``
- ``Breadcrumb``
- ``BreadcrumbItem``
- ``BreadcrumbStyle``
- ``TesseraCore/View/breadcrumbStyle(_:)``
- ``Pagination``
- ``PaginationStyle``
- ``TesseraCore/View/paginationStyle(_:)``
- ``Carousel``
- ``CarouselStyle``
- ``TesseraCore/View/carouselStyle(_:)``

### Scrolling

- ``ScrollView``
- ``ScrollViewStyle``
- ``TesseraCore/View/scrollViewStyle(_:)``
- ``ScrollGeometry``
- ``ScrollIndicator``
- ``ScrollIndicatorStyle``
- ``ScrollIndicatorVisibility``
- ``ScrollIndicatorPlacement``

### Keys

- ``KeyLegend``
- ``KeyBindingScope``
- ``TesseraCore/View/tabStopName(_:)``

### Time

- ``TimelineView``
- ``TimelineContext``
