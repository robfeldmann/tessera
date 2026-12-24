---
kind: reference
---

# Kinds

Every view kind of the reference, and `doc` and `shell`, which the swift-tern-sdk builds outside the reference's pages, has one page in `design/kinds/`, whose frontmatter is the record this page is rendered from by `scripts/kinds.py`: change a page's `status`, `milestone`, `cells`, or `described` and re-run it (`mise run quality:lint` fails while this page is stale). `cells` is `fallback` while the kind has no drawing of its own, `stand-in` while its drawing is a recorded labelled box, and `drawn` once it draws for real; `described` says whether the kind gives a description to the emitter. `props` lists the reference's props for the kind, sorted: each prop the swift-tern-sdk's builders write for it and each the reference's sample data sets that the SDK has no builder for. The SDK's half was taken at commit `3c9a712`, and `scripts/kind_props.py` compares it with the SDK at its pin, as `mise run quality:kinds` runs it. A common prop's name is listed when the kind's builder writes it as a prop of its own (a breadcrumb's `max`), or when the samples set `actions`, `hidden` or `hovercard` on the kind. A test fails when a listed prop has no row in the kind's table and is not named there as left out. Each `wire` name is the kind's name in the TSP reference (for `doc`, its name in the SDK), and each Swift name is the one swift-tern-sdk gives its builder. The `milestone` is the rung of [the kind layer plan](../plans/kind-layer.md) that builds the kind; `status` is the [status ladder](../design.md#status-ladder), and a kind page reaches `ready` on the owner's approval of its wireframes.

## Counts

76 kinds.

### By milestone

| Milestone | Kinds |
| --------- | ----- |
| 1         | 19    |
| 2         | 11    |
| 3         | 13    |
| 4         | 10    |
| 5         | 23    |

### By cells

| Cells    | Kinds |
| -------- | ----- |
| fallback | 33    |
| stand-in | 0     |
| drawn    | 43    |

## Kinds

| Kind                                  | Swift          | Page   | Group                | Milestone | Cells    | Described | Status      |
| ------------------------------------- | -------------- | ------ | -------------------- | --------- | -------- | --------- | ----------- |
| [`card`](kinds/card.md)               | `Card`         | Layout | layout               | 1         | drawn    | yes       | implemented |
| [`col`](kinds/col.md)                 | `Col`          | Layout | layout               | 1         | drawn    | yes       | implemented |
| [`empty`](kinds/empty.md)             | `Empty`        | Layout | layout               | 1         | drawn    | yes       | implemented |
| [`row`](kinds/row.md)                 | `Row`          | Layout | layout               | 1         | drawn    | yes       | implemented |
| [`rule`](kinds/rule.md)               | `Rule`         | Layout | layout               | 1         | drawn    | yes       | implemented |
| [`scroll`](kinds/scroll.md)           | `Scroll`       | Layout | panes                | 4         | fallback | yes       | ready       |
| [`section`](kinds/section.md)         | `Section`      | Layout | layout               | 1         | drawn    | yes       | implemented |
| [`spacer`](kinds/spacer.md)           | `SpacerView`   | Layout | layout               | 1         | drawn    | yes       | implemented |
| [`split`](kinds/split.md)             | `Split`        | Layout | panes                | 4         | fallback | yes       | ready       |
| [`ansi`](kinds/ansi.md)               | `Ansi`         | Text   | documents            | 5         | fallback | yes       | sketch      |
| [`code`](kinds/code.md)               | `Code`         | Text   | documents            | 5         | fallback | yes       | wireframed  |
| [`diff`](kinds/diff.md)               | `Diff`         | Text   | documents            | 5         | fallback | yes       | sketch      |
| [`doc`](kinds/doc.md)                 | `Doc`          | Text   | documents            | 5         | fallback | yes       | wireframed  |
| [`math`](kinds/math.md)               | `Math`         | Text   | images-and-stand-ins | 5         | fallback | yes       | sketch      |
| [`md`](kinds/md.md)                   | `Md`           | Text   | documents            | 5         | fallback | yes       | wireframed  |
| [`rows`](kinds/rows.md)               | `Rows`         | Text   | documents            | 5         | fallback | yes       | sketch      |
| [`text`](kinds/text.md)               | `Text`         | Text   | text-and-marks       | 1         | drawn    | yes       | implemented |
| [`attachment`](kinds/attachment.md)   | `Attachment`   | Data   | images-and-stand-ins | 5         | fallback | yes       | sketch      |
| [`avatar`](kinds/avatar.md)           | `Avatar`       | Data   | text-and-marks       | 1         | drawn    | yes       | implemented |
| [`avatars`](kinds/avatars.md)         | `Avatars`      | Data   | text-and-marks       | 1         | drawn    | yes       | implemented |
| [`badge`](kinds/badge.md)             | `Badge`        | Data   | text-and-marks       | 1         | drawn    | yes       | implemented |
| [`carousel`](kinds/carousel.md)       | `Carousel`     | Data   | data                 | 4         | fallback | yes       | ready       |
| [`icon`](kinds/icon.md)               | `Icon`         | Data   | text-and-marks       | 1         | drawn    | yes       | implemented |
| [`image`](kinds/image.md)             | `Image`        | Data   | images-and-stand-ins | 5         | fallback | yes       | wireframed  |
| [`json`](kinds/json.md)               | `JSON`         | Data   | documents            | 5         | fallback | yes       | sketch      |
| [`kbd`](kinds/kbd.md)                 | `Kbd`          | Data   | text-and-marks       | 1         | drawn    | yes       | implemented |
| [`kv`](kinds/kv.md)                   | `KV`           | Data   | data                 | 1         | drawn    | yes       | implemented |
| [`media`](kinds/media.md)             | `Media`        | Data   | images-and-stand-ins | 5         | fallback | yes       | sketch      |
| [`stats`](kinds/stats.md)             | `Stats`        | Data   | data                 | 1         | drawn    | yes       | implemented |
| [`table`](kinds/table.md)             | `Table`        | Data   | data                 | 2         | drawn    | yes       | implemented |
| [`tree`](kinds/tree.md)               | `Tree`         | Data   | data                 | 2         | drawn    | yes       | implemented |
| [`breadcrumb`](kinds/breadcrumb.md)   | `Breadcrumb`   | Lists  | lists                | 2         | drawn    | yes       | implemented |
| [`item`](kinds/item.md)               | `Item`         | Lists  | lists                | 2         | drawn    | yes       | implemented |
| [`list`](kinds/list.md)               | `List`         | Lists  | lists                | 2         | drawn    | yes       | implemented |
| [`menu`](kinds/menu.md)               | `Menu`         | Lists  | choices              | 3         | drawn    | yes       | implemented |
| [`menubar`](kinds/menubar.md)         | `Menubar`      | Lists  | lists                | 2         | drawn    | yes       | implemented |
| [`nav`](kinds/nav.md)                 | `Nav`          | Lists  | lists                | 2         | drawn    | yes       | implemented |
| [`pager`](kinds/pager.md)             | `Pager`        | Lists  | lists                | 2         | drawn    | yes       | implemented |
| [`picker`](kinds/picker.md)           | `Picker`       | Lists  | choices              | 3         | drawn    | yes       | implemented |
| [`tabs`](kinds/tabs.md)               | `Tabs`         | Lists  | lists                | 2         | drawn    | yes       | implemented |
| [`chart`](kinds/chart.md)             | `Chart`        | Motion | data                 | 4         | fallback | yes       | ready       |
| [`effort`](kinds/effort.md)           | `Effort`       | Motion | motion               | 4         | fallback | yes       | ready       |
| [`elapsed`](kinds/elapsed.md)         | `Elapsed`      | Motion | motion               | 4         | fallback | yes       | ready       |
| [`meter`](kinds/meter.md)             | `Meter`        | Motion | data                 | 1         | drawn    | yes       | implemented |
| [`progress`](kinds/progress.md)       | `ProgressView` | Motion | data                 | 1         | drawn    | yes       | implemented |
| [`rate`](kinds/rate.md)               | `Rate`         | Motion | motion               | 4         | fallback | yes       | ready       |
| [`shimmer`](kinds/shimmer.md)         | `Shimmer`      | Motion | motion               | 4         | fallback | yes       | ready       |
| [`skeleton`](kinds/skeleton.md)       | `Skeleton`     | Motion | motion               | 4         | fallback | yes       | ready       |
| [`spinner`](kinds/spinner.md)         | `Spinner`      | Motion | motion               | 4         | fallback | yes       | ready       |
| [`button`](kinds/button.md)           | `Button`       | Input  | input                | 2         | drawn    | yes       | implemented |
| [`buttons`](kinds/buttons.md)         | `Buttons`      | Input  | input                | 2         | drawn    | yes       | implemented |
| [`calendar`](kinds/calendar.md)       | `CalendarView` | Input  | choices              | 3         | drawn    | yes       | implemented |
| [`date`](kinds/date.md)               | `DateView`     | Input  | choices              | 3         | drawn    | yes       | implemented |
| [`editor`](kinds/editor.md)           | `Editor`       | Input  | fields               | 3         | drawn    | yes       | implemented |
| [`field`](kinds/field.md)             | `Field`        | Input  | fields               | 3         | drawn    | yes       | implemented |
| [`input`](kinds/input.md)             | `Input`        | Input  | fields               | 3         | drawn    | yes       | implemented |
| [`otp`](kinds/otp.md)                 | `Otp`          | Input  | fields               | 3         | drawn    | yes       | implemented |
| [`select`](kinds/select.md)           | `Select`       | Input  | choices              | 3         | drawn    | yes       | implemented |
| [`slider`](kinds/slider.md)           | `Slider`       | Input  | choices              | 3         | drawn    | yes       | implemented |
| [`switch`](kinds/switch.md)           | `Switch`       | Input  | choices              | 3         | drawn    | yes       | implemented |
| [`overlay`](kinds/overlay.md)         | `Overlay`      | Chrome | chrome               | 3         | drawn    | yes       | implemented |
| [`seg`](kinds/seg.md)                 | `Seg`          | Chrome | chrome               | 1         | drawn    | yes       | implemented |
| [`status`](kinds/status.md)           | `Status`       | Chrome | chrome               | 1         | drawn    | yes       | implemented |
| [`toast`](kinds/toast.md)             | `Toast`        | Chrome | chrome               | 3         | drawn    | yes       | implemented |
| [`agent`](kinds/agent.md)             | `Agent`        | Work   | work                 | 5         | fallback | yes       | sketch      |
| [`block`](kinds/block.md)             | `Block`        | Work   | work                 | 5         | fallback | yes       | sketch      |
| [`checklist`](kinds/checklist.md)     | `Checklist`    | Work   | work                 | 5         | fallback | yes       | sketch      |
| [`message`](kinds/message.md)         | `Message`      | Work   | work                 | 5         | fallback | yes       | sketch      |
| [`prefs`](kinds/prefs.md)             | `Prefs`        | Work   | work                 | 5         | fallback | yes       | sketch      |
| [`questions`](kinds/questions.md)     | `Questions`    | Work   | work                 | 5         | fallback | yes       | sketch      |
| [`shell`](kinds/shell.md)             | `Shell`        | Work   | work                 | 5         | fallback | yes       | sketch      |
| [`stacktrace`](kinds/stacktrace.md)   | `Stacktrace`   | Work   | work                 | 5         | fallback | yes       | sketch      |
| [`suggestions`](kinds/suggestions.md) | `Suggestions`  | Work   | work                 | 5         | fallback | yes       | sketch      |
| [`tool`](kinds/tool.md)               | `Tool`         | Work   | work                 | 5         | fallback | yes       | sketch      |
| [`trace`](kinds/trace.md)             | `Trace`        | Work   | work                 | 5         | fallback | yes       | sketch      |
| [`el`](kinds/el.md)                   | `El`           | El     | images-and-stand-ins | 5         | fallback | yes       | sketch      |
