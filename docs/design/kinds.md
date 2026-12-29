---
kind: reference
---

# Kinds

Each of Tessera's view kinds has a page in `design/kinds/`, and a view sent as one of several kinds has one page for them all. The page's frontmatter is the record this page is rendered from by `scripts/kinds.py`: change a page's `status`, `milestone`, `cells`, or `described` and re-run it (`mise run quality:lint` fails while this page is stale). The kinds the swift-tern-sdk builds that Tessera leaves out are listed in `scripts/omitted-kinds.txt`. `cells` is `fallback` while the kind has no drawing of its own, `stand-in` while its drawing is a recorded labelled box, and `drawn` once it draws for real; `described` says whether the kind gives a description to the emitter. `props` lists the reference's props for the kind, sorted: each prop the swift-tern-sdk's builders write for it and each the reference's sample data sets that the SDK has no builder for. The SDK's half was taken at commit `3c9a712`, and `scripts/kind_props.py` compares it with the SDK at its pin, as `mise run quality:kinds` runs it. A common prop's name is listed when the kind's builder writes it as a prop of its own (a breadcrumb's `max`), or when the samples set `actions`, `hidden` or `hovercard` on the kind. A test fails when a listed prop has no row in the kind's table and is not named there as left out. Each `wire` name is the kind's name in the TSP reference (for `doc`, its name in the SDK), and each Swift name is the one swift-tern-sdk gives its builder. The `milestone` is the rung of [the kind layer plan](../plans/kind-layer.md) that builds the kind; `status` is the [status ladder](../design.md#status-ladder), and a kind page reaches `ready` on the owner's approval of its wireframes.

## Counts

64 kinds.

### By milestone

| Milestone | Kinds |
| --------- | ----- |
| 1         | 19    |
| 2         | 11    |
| 3         | 13    |
| 4         | 9     |
| 5         | 12    |

### By cells

| Cells    | Kinds |
| -------- | ----- |
| fallback | 0     |
| stand-in | 0     |
| drawn    | 64    |

## Kinds

| Kind                                | Swift              | Page   | Group                | Milestone | Cells | Described | Status      |
| ----------------------------------- | ------------------ | ------ | -------------------- | --------- | ----- | --------- | ----------- |
| [`card`](kinds/card.md)             | `Card`             | Layout | layout               | 1         | drawn | yes       | implemented |
| [`col`](kinds/col.md)               | `VStack`           | Layout | layout               | 1         | drawn | yes       | implemented |
| [`empty`](kinds/empty.md)           | `Empty`            | Layout | layout               | 1         | drawn | yes       | implemented |
| [`row`](kinds/row.md)               | `HStack`           | Layout | layout               | 1         | drawn | yes       | implemented |
| [`rule`](kinds/rule.md)             | `Rule`             | Layout | layout               | 1         | drawn | yes       | implemented |
| [`scroll`](kinds/scroll.md)         | `ScrollView`       | Layout | panes                | 4         | drawn | yes       | implemented |
| [`section`](kinds/section.md)       | `Section`          | Layout | layout               | 1         | drawn | yes       | implemented |
| [`spacer`](kinds/spacer.md)         | `SpacerView`       | Layout | layout               | 1         | drawn | yes       | implemented |
| [`split`](kinds/split.md)           | `SplitView`        | Layout | panes                | 4         | drawn | yes       | implemented |
| [`ansi`](kinds/ansi.md)             | `ANSIText`         | Text   | documents            | 5         | drawn | yes       | implemented |
| [`code`](kinds/code.md)             | `Code`             | Text   | documents            | 5         | drawn | yes       | implemented |
| [`diff`](kinds/diff.md)             | `Diff`             | Text   | documents            | 5         | drawn | yes       | implemented |
| [`doc`](kinds/doc.md)               | `DocumentView`     | Text   | documents            | 5         | drawn | yes       | implemented |
| [`md`](kinds/md.md)                 | `MarkdownView`     | Text   | documents            | 5         | drawn | yes       | implemented |
| [`text`](kinds/text.md)             | `Text`             | Text   | text-and-marks       | 1         | drawn | yes       | implemented |
| [`attachment`](kinds/attachment.md) | `Attachment`       | Data   | images-and-stand-ins | 5         | drawn | yes       | implemented |
| [`avatar`](kinds/avatar.md)         | `Avatar`           | Data   | text-and-marks       | 1         | drawn | yes       | implemented |
| [`avatars`](kinds/avatars.md)       | `Avatars`          | Data   | text-and-marks       | 1         | drawn | yes       | implemented |
| [`badge`](kinds/badge.md)           | `Badge`            | Data   | text-and-marks       | 1         | drawn | yes       | implemented |
| [`carousel`](kinds/carousel.md)     | `Carousel`         | Data   | data                 | 4         | drawn | yes       | implemented |
| [`icon`](kinds/icon.md)             | `Icon`             | Data   | text-and-marks       | 1         | drawn | yes       | implemented |
| [`image`](kinds/image.md)           | `Image`            | Data   | images-and-stand-ins | 5         | drawn | yes       | implemented |
| [`json`](kinds/json.md)             | `JSON`             | Data   | documents            | 5         | drawn | yes       | implemented |
| [`kbd`](kinds/kbd.md)               | `KeyCaps`          | Data   | text-and-marks       | 1         | drawn | yes       | implemented |
| [`kv`](kinds/kv.md)                 | `KeyValueView`     | Data   | data                 | 1         | drawn | yes       | implemented |
| [`stats`](kinds/stats.md)           | `Stats`            | Data   | data                 | 1         | drawn | yes       | implemented |
| [`table`](kinds/table.md)           | `Table`            | Data   | data                 | 2         | drawn | yes       | implemented |
| [`tree`](kinds/tree.md)             | `Tree`             | Data   | data                 | 2         | drawn | yes       | implemented |
| [`breadcrumb`](kinds/breadcrumb.md) | `Breadcrumb`       | Lists  | lists                | 2         | drawn | yes       | implemented |
| [`item`](kinds/item.md)             | `Item`             | Lists  | lists                | 2         | drawn | yes       | implemented |
| [`list`](kinds/list.md)             | `List`             | Lists  | lists                | 2         | drawn | yes       | implemented |
| [`menu`](kinds/menu.md)             | `Menu`             | Lists  | choices              | 3         | drawn | yes       | implemented |
| [`menubar`](kinds/menubar.md)       | `MenuBar`          | Lists  | lists                | 2         | drawn | yes       | implemented |
| [`nav`](kinds/tab-bar.md)           | `TabBar`           | Lists  | lists                | 2         | drawn | yes       | implemented |
| [`pager`](kinds/pager.md)           | `Pagination`       | Lists  | lists                | 2         | drawn | yes       | implemented |
| [`picker`](kinds/picker.md)         | `SearchPanel`      | Lists  | choices              | 3         | drawn | yes       | implemented |
| [`tabs`](kinds/tab-bar.md)          | `TabBar`           | Lists  | lists                | 2         | drawn | yes       | implemented |
| [`chart`](kinds/chart.md)           | `Chart`            | Motion | data                 | 4         | drawn | yes       | implemented |
| [`elapsed`](kinds/elapsed.md)       | `Elapsed`          | Motion | motion               | 4         | drawn | yes       | implemented |
| [`meter`](kinds/meter.md)           | `Meter`            | Motion | data                 | 1         | drawn | yes       | implemented |
| [`progress`](kinds/progress.md)     | `ProgressView`     | Motion | data                 | 1         | drawn | yes       | implemented |
| [`rate`](kinds/rate.md)             | `Rate`             | Motion | motion               | 4         | drawn | yes       | implemented |
| [`shimmer`](kinds/shimmer.md)       | `Shimmer`          | Motion | motion               | 4         | drawn | yes       | implemented |
| [`skeleton`](kinds/skeleton.md)     | `Skeleton`         | Motion | motion               | 4         | drawn | yes       | implemented |
| [`spinner`](kinds/spinner.md)       | `Spinner`          | Motion | motion               | 4         | drawn | yes       | implemented |
| [`button`](kinds/button.md)         | `Button`           | Input  | input                | 2         | drawn | yes       | implemented |
| [`buttons`](kinds/buttons.md)       | `Buttons`          | Input  | input                | 2         | drawn | yes       | implemented |
| [`calendar`](kinds/calendar.md)     | `CalendarView`     | Input  | choices              | 3         | drawn | yes       | implemented |
| [`date`](kinds/date.md)             | `DateView`         | Input  | choices              | 3         | drawn | yes       | implemented |
| [`editor`](kinds/editor.md)         | `Editor`           | Input  | fields               | 3         | drawn | yes       | implemented |
| [`field`](kinds/field.md)           | `Field`            | Input  | fields               | 3         | drawn | yes       | implemented |
| [`input`](kinds/input.md)           | `Input`            | Input  | fields               | 3         | drawn | yes       | implemented |
| [`otp`](kinds/otp.md)               | `OneTimeCodeField` | Input  | fields               | 3         | drawn | yes       | implemented |
| [`select`](kinds/select.md)         | `Picker`           | Input  | choices              | 3         | drawn | yes       | implemented |
| [`slider`](kinds/slider.md)         | `Slider`           | Input  | choices              | 3         | drawn | yes       | implemented |
| [`switch`](kinds/switch.md)         | `Toggle`           | Input  | choices              | 3         | drawn | yes       | implemented |
| [`overlay`](kinds/overlay.md)       | `Overlay`          | Chrome | chrome               | 3         | drawn | yes       | implemented |
| [`seg`](kinds/seg.md)               | `StatusItem`       | Chrome | chrome               | 1         | drawn | yes       | implemented |
| [`status`](kinds/status.md)         | `Status`           | Chrome | chrome               | 1         | drawn | yes       | implemented |
| [`toast`](kinds/toast.md)           | `Toast`            | Chrome | chrome               | 3         | drawn | yes       | implemented |
| [`checklist`](kinds/checklist.md)   | `Checklist`        | Work   | work                 | 5         | drawn | yes       | implemented |
| [`message`](kinds/message.md)       | `Message`          | Work   | work                 | 5         | drawn | yes       | implemented |
| [`questions`](kinds/questions.md)   | `Questions`        | Work   | work                 | 5         | drawn | yes       | implemented |
| [`stacktrace`](kinds/stacktrace.md) | `Stacktrace`       | Work   | work                 | 5         | drawn | yes       | implemented |
