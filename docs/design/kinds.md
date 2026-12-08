---
kind: reference
---

# Kinds

Every view kind of the reference has one page in `design/kinds/`, whose frontmatter is the record this page is rendered from by `scripts/kinds.py`: change a page's `status`, `milestone`, `cells`, or `described` and re-run it (`mise run quality:lint` fails while this page is stale). `cells` is `fallback` while the kind has no drawing of its own, `stand-in` while its drawing is a recorded labelled box, and `drawn` once it draws for real; `described` says whether the kind gives a description to the emitter. Each `wire` name is the kind's name in the TSP reference, and each Swift name is the one swift-tern-sdk gives its builder. The `milestone` is the rung of [the kind layer plan](../plans/kind-layer.md) that builds the kind; `status` is the [status ladder](../design.md#status-ladder), and a kind page reaches `ready` on the owner's approval of its wireframes.

## Counts

74 kinds.

### By milestone

| Milestone | Kinds |
| --------- | ----- |
| 1         | 19    |
| 2         | 11    |
| 3         | 13    |
| 4         | 10    |
| 5         | 21    |

### By cells

| Cells    | Kinds |
| -------- | ----- |
| fallback | 74    |
| stand-in | 0     |
| drawn    | 0     |

## Kinds

| Kind                                  | Swift          | Page   | Group                | Milestone | Cells    | Described | Status     |
| ------------------------------------- | -------------- | ------ | -------------------- | --------- | -------- | --------- | ---------- |
| [`card`](kinds/card.md)               | `Card`         | Layout | layout               | 1         | fallback | yes       | sketch     |
| [`col`](kinds/col.md)                 | `Col`          | Layout | layout               | 1         | fallback | yes       | sketch     |
| [`empty`](kinds/empty.md)             | `Empty`        | Layout | layout               | 1         | fallback | yes       | wireframed |
| [`row`](kinds/row.md)                 | `Row`          | Layout | layout               | 1         | fallback | yes       | sketch     |
| [`rule`](kinds/rule.md)               | `Rule`         | Layout | layout               | 1         | fallback | yes       | sketch     |
| [`scroll`](kinds/scroll.md)           | `Scroll`       | Layout | panes                | 4         | fallback | yes       | wireframed |
| [`section`](kinds/section.md)         | `Section`      | Layout | layout               | 1         | fallback | yes       | wireframed |
| [`spacer`](kinds/spacer.md)           | `Spacer`       | Layout | layout               | 1         | fallback | yes       | sketch     |
| [`split`](kinds/split.md)             | `Split`        | Layout | panes                | 4         | fallback | yes       | wireframed |
| [`ansi`](kinds/ansi.md)               | `Ansi`         | Text   | documents            | 5         | fallback | no        | sketch     |
| [`code`](kinds/code.md)               | `Code`         | Text   | documents            | 5         | fallback | no        | wireframed |
| [`diff`](kinds/diff.md)               | `Diff`         | Text   | documents            | 5         | fallback | no        | sketch     |
| [`math`](kinds/math.md)               | `Math`         | Text   | images-and-stand-ins | 5         | fallback | no        | sketch     |
| [`md`](kinds/md.md)                   | `Md`           | Text   | documents            | 5         | fallback | no        | wireframed |
| [`rows`](kinds/rows.md)               | `Rows`         | Text   | documents            | 5         | fallback | no        | sketch     |
| [`text`](kinds/text.md)               | `Text`         | Text   | text-and-marks       | 1         | fallback | no        | sketch     |
| [`attachment`](kinds/attachment.md)   | `Attachment`   | Data   | images-and-stand-ins | 5         | fallback | no        | sketch     |
| [`avatar`](kinds/avatar.md)           | `Avatar`       | Data   | text-and-marks       | 1         | fallback | no        | sketch     |
| [`avatars`](kinds/avatars.md)         | `Avatars`      | Data   | text-and-marks       | 1         | fallback | no        | sketch     |
| [`badge`](kinds/badge.md)             | `Badge`        | Data   | text-and-marks       | 1         | fallback | no        | sketch     |
| [`carousel`](kinds/carousel.md)       | `Carousel`     | Data   | data                 | 4         | fallback | no        | sketch     |
| [`icon`](kinds/icon.md)               | `Icon`         | Data   | text-and-marks       | 1         | fallback | no        | sketch     |
| [`image`](kinds/image.md)             | `Image`        | Data   | images-and-stand-ins | 5         | fallback | no        | wireframed |
| [`json`](kinds/json.md)               | `JSON`         | Data   | documents            | 5         | fallback | no        | sketch     |
| [`kbd`](kinds/kbd.md)                 | `Kbd`          | Data   | text-and-marks       | 1         | fallback | no        | sketch     |
| [`kv`](kinds/kv.md)                   | `KV`           | Data   | data                 | 1         | fallback | no        | wireframed |
| [`media`](kinds/media.md)             | `Media`        | Data   | images-and-stand-ins | 5         | fallback | no        | sketch     |
| [`stats`](kinds/stats.md)             | `Stats`        | Data   | data                 | 1         | fallback | no        | sketch     |
| [`table`](kinds/table.md)             | `Table`        | Data   | data                 | 2         | fallback | no        | wireframed |
| [`tree`](kinds/tree.md)               | `Tree`         | Data   | data                 | 2         | fallback | no        | wireframed |
| [`breadcrumb`](kinds/breadcrumb.md)   | `Breadcrumb`   | Lists  | lists                | 2         | fallback | no        | sketch     |
| [`item`](kinds/item.md)               | `Item`         | Lists  | lists                | 2         | fallback | no        | sketch     |
| [`list`](kinds/list.md)               | `List`         | Lists  | lists                | 2         | fallback | no        | wireframed |
| [`menu`](kinds/menu.md)               | `Menu`         | Lists  | choices              | 3         | fallback | no        | sketch     |
| [`menubar`](kinds/menubar.md)         | `Menubar`      | Lists  | lists                | 2         | fallback | no        | sketch     |
| [`nav`](kinds/nav.md)                 | `Nav`          | Lists  | lists                | 2         | fallback | no        | sketch     |
| [`pager`](kinds/pager.md)             | `Pager`        | Lists  | lists                | 2         | fallback | no        | sketch     |
| [`picker`](kinds/picker.md)           | `Picker`       | Lists  | choices              | 3         | fallback | no        | wireframed |
| [`tabs`](kinds/tabs.md)               | `Tabs`         | Lists  | lists                | 2         | fallback | no        | wireframed |
| [`chart`](kinds/chart.md)             | `Chart`        | Motion | data                 | 4         | fallback | no        | sketch     |
| [`effort`](kinds/effort.md)           | `Effort`       | Motion | motion               | 4         | fallback | no        | sketch     |
| [`elapsed`](kinds/elapsed.md)         | `Elapsed`      | Motion | motion               | 4         | fallback | no        | sketch     |
| [`meter`](kinds/meter.md)             | `Meter`        | Motion | data                 | 1         | fallback | no        | sketch     |
| [`progress`](kinds/progress.md)       | `ProgressView` | Motion | data                 | 1         | fallback | no        | wireframed |
| [`rate`](kinds/rate.md)               | `Rate`         | Motion | motion               | 4         | fallback | no        | sketch     |
| [`shimmer`](kinds/shimmer.md)         | `Shimmer`      | Motion | motion               | 4         | fallback | no        | sketch     |
| [`skeleton`](kinds/skeleton.md)       | `Skeleton`     | Motion | motion               | 4         | fallback | no        | sketch     |
| [`spinner`](kinds/spinner.md)         | `Spinner`      | Motion | motion               | 4         | fallback | no        | sketch     |
| [`button`](kinds/button.md)           | `Button`       | Input  | input                | 2         | fallback | no        | wireframed |
| [`buttons`](kinds/buttons.md)         | `Buttons`      | Input  | input                | 2         | fallback | no        | sketch     |
| [`calendar`](kinds/calendar.md)       | `CalendarView` | Input  | choices              | 3         | fallback | no        | sketch     |
| [`date`](kinds/date.md)               | `DateView`     | Input  | choices              | 3         | fallback | no        | sketch     |
| [`editor`](kinds/editor.md)           | `Editor`       | Input  | fields               | 3         | fallback | no        | sketch     |
| [`field`](kinds/field.md)             | `Field`        | Input  | fields               | 3         | fallback | no        | sketch     |
| [`input`](kinds/input.md)             | `Input`        | Input  | fields               | 3         | fallback | no        | wireframed |
| [`otp`](kinds/otp.md)                 | `Otp`          | Input  | fields               | 3         | fallback | no        | sketch     |
| [`select`](kinds/select.md)           | `Select`       | Input  | choices              | 3         | fallback | no        | sketch     |
| [`slider`](kinds/slider.md)           | `Slider`       | Input  | choices              | 3         | fallback | no        | sketch     |
| [`switch`](kinds/switch.md)           | `Switch`       | Input  | choices              | 3         | fallback | no        | wireframed |
| [`overlay`](kinds/overlay.md)         | `Overlay`      | Chrome | chrome               | 3         | fallback | no        | sketch     |
| [`seg`](kinds/seg.md)                 | `Seg`          | Chrome | chrome               | 1         | fallback | no        | sketch     |
| [`status`](kinds/status.md)           | `Status`       | Chrome | chrome               | 1         | fallback | no        | sketch     |
| [`toast`](kinds/toast.md)             | `Toast`        | Chrome | chrome               | 3         | fallback | no        | sketch     |
| [`agent`](kinds/agent.md)             | `Agent`        | Work   | work                 | 5         | fallback | no        | sketch     |
| [`block`](kinds/block.md)             | `Block`        | Work   | work                 | 5         | fallback | no        | sketch     |
| [`checklist`](kinds/checklist.md)     | `Checklist`    | Work   | work                 | 5         | fallback | no        | sketch     |
| [`message`](kinds/message.md)         | `Message`      | Work   | work                 | 5         | fallback | no        | sketch     |
| [`prefs`](kinds/prefs.md)             | `Prefs`        | Work   | work                 | 5         | fallback | no        | sketch     |
| [`questions`](kinds/questions.md)     | `Questions`    | Work   | work                 | 5         | fallback | no        | sketch     |
| [`stacktrace`](kinds/stacktrace.md)   | `Stacktrace`   | Work   | work                 | 5         | fallback | no        | sketch     |
| [`suggestions`](kinds/suggestions.md) | `Suggestions`  | Work   | work                 | 5         | fallback | no        | sketch     |
| [`tool`](kinds/tool.md)               | `Tool`         | Work   | work                 | 5         | fallback | no        | sketch     |
| [`trace`](kinds/trace.md)             | `Trace`        | Work   | work                 | 5         | fallback | no        | sketch     |
| [`el`](kinds/el.md)                   | `El`           | El     | images-and-stand-ins | 5         | fallback | no        | sketch     |
