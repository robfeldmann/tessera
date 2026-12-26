---
type: research
observed: 2026-12-24
status: resolved
description: What a calendar in many languages and regions has to replace, what Foundation gives, and four designs with their costs.
---

# Languages and regions for the calendar

## Question

The calendar and the date field are in English only, and the owner requires that gone before a tagged release, with as many languages and regions as can be supported (see [known issues](../known-issues.md)). Which words and conventions does the library fix, what would Foundation supply, and what does each way of supplying them cost?

## Findings

Paths without a directory are under `Sources/TesseraWidgets/`. Widths are cells, measured with Tessera's `terminalCellWidth`. The programs that measured sizes, locales and names are not kept in the repository.

### What the calendar and the date field fix

| Fixed                                                                                                  | Where                                                                             | Can a program replace it?                                      |
| ------------------------------------------------------------------------------------------------------ | --------------------------------------------------------------------------------- | -------------------------------------------------------------- |
| Month names                                                                                            | `Input/CalendarDay.swift:115-119`                                                 | No                                                             |
| Short month: the first 3 characters of the name                                                        | `Input/CalendarDay.swift:136-138`                                                 | No                                                             |
| Weekdays `Mo` to `Su`                                                                                  | `Input/CalendarDay.swift:209-211`, drawn at `Input/CalendarDrawing.swift:290-298` | No                                                             |
| Month title `month year`                                                                               | `Input/CalendarDrawing.swift:377`                                                 | No                                                             |
| Week title `Mon d – Mon d, year`                                                                       | `Input/CalendarDrawing.swift:230-246`                                             | No                                                             |
| Written date `Mon d, year`                                                                             | `Input/DateDrawing.swift:101`                                                     | No                                                             |
| Legend `day`, `week`, `month`, `preset`, `start`, `end`, `pick`, `today`, and `t` as the key for today | `Input/CalendarView.swift:428-480`                                                | No: a kind's key wins over a program's binding of the same key |
| Accessibility labels `previous` and `next`; a day's label is its ISO date                              | `Input/CalendarView.swift:530,545`                                                | No                                                             |
| Week start: Sunday or Monday only                                                                      | `Input/CalendarView.swift:207`                                                    | Between those two                                              |
| `Pick a date`, `Pick dates`                                                                            | `Input/DateView.swift:253`                                                        | Yes, `placeholder`                                             |
| Legend `open`, `close`                                                                                 | `Input/DateView.swift:303-314`                                                    | No                                                             |

The calendar is Gregorian only and writes ASCII digits. Dates cross the API as ISO strings, and the library reads no clock, locale or time zone, so its tests are deterministic.

### English fixed elsewhere in the library

These are the words as this page's survey found them. A program now replaces them, the legend words included, with [`Wording`](../design/guide.md#words-of-the-library).

| Words                                                                                                                    | Where                                                                                                               | Can a program replace them?                                            |
| ------------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------- |
| Card status words; `N more lines`                                                                                        | `Layout/Card.swift:382-391,635`                                                                                     | No                                                                     |
| Empty search result and its advice                                                                                       | `Layout/Empty.swift:196-197`                                                                                        | Yes, with another initializer                                          |
| Scroll pill: `999+`, `new`, `more`, `go to newest`, `page down`                                                          | `Layout/ScrollPane.swift:110-125`                                                                                   | The noun only, singular and plural                                     |
| Pager: comma grouping, `Loading…`, `of`, `Page`, `All N shown`, `Show N more`, `left`                                    | `Lists/Pager.swift:294-363`                                                                                         | At most the noun                                                       |
| Picker: `No … match`, `No … yet`, `rows`, `N of M`                                                                       | `Lists/PickerState.swift:417-431`                                                                                   | The noun and the empty message                                         |
| Picker: `Filter`, `Actions`, `Scopes`, `Filters`, `Tabs`, `More filters`, `Clear search`, `Remove`, `Keep`, legend words | `Lists/PickerPlan.swift:88-96,438-453`, `Lists/PickerParts.swift:378-384`, `Lists/PickerSheet.swift:187-436`        | Where a program's label takes a word's place; not checked word by word |
| Picker figures: `G`, `M`, `k`, `d h m s`, `free`, `$`, `.` as decimal mark                                               | `Lists/PickerCatalog.swift:452-508`                                                                                 | No                                                                     |
| Table: `selected`, `Clear`                                                                                               | `Data/TableDrawing.swift:466-480`                                                                                   | No                                                                     |
| Select: `Type to search…`, `Select…`, `No options`, `Nothing found`, `N of M`                                            | `Input/Select.swift:233-269`                                                                                        | All but `N of M`                                                       |
| Input: `INSERT` (also the mode's sentinel value), `Show`, `Hide`, legend                                                 | `Input/Input.swift:311,402-408,654`                                                                                 | No                                                                     |
| Switch: `Off`, `On`, legend                                                                                              | `Input/Switch.swift:90-97,234`                                                                                      | `Off` and `On`, with `labels`                                          |
| Slider legend and `.` as decimal mark; one-time code `cell N`                                                            | `Input/Slider.swift:158-172`, `Input/SliderText.swift:25`, `Input/Otp.swift:318`                                    | No                                                                     |
| Elapsed time `1m 05s`; chart figures `<1%`, `k`, `M`, `B`                                                                | `Motion/Elapsed.swift:179-198`, `Motion/ChartScale.swift:141,160`                                                   | No                                                                     |
| `Cancel`, `Close`, `More`, `back`                                                                                        | `Chrome/Confirm.swift:142`, `Chrome/Overlay.swift:596`, `Lists/NavMore.swift:83`, `Layout/NavigationStack.swift:59` | No                                                                     |
| `Slide N`, `N folded`, `Resize panes`, `divider`, legends of tabs, menus and navigation                                  | `Data/Carousel.swift:852-866`, `Lists/Breadcrumb.swift:245`, `SplitView+Divider.swift:65,102`, `Lists/`             | No; accessibility overrides not checked                                |
| Legends of scrolling, rows, text editing and layers                                                                      | `Shared/TextEditKeys.swift`, `Sources/TesseraCore/Runtime/ViewGraph.swift:3602`                                     | No                                                                     |
| Key names and keycaps: `ctrl`, `alt`, `space`, `bksp`, `del`, `pgup`, `pgdn`                                             | `KeyLegend.swift:163-176`, `Shared/Glyph.swift:441-456`                                                             | No                                                                     |
| Kinds not drawn yet show their role and slot names                                                                       | `Shared/FallbackBox.swift`                                                                                          | No                                                                     |

`required` and `invalid` draw a mark and no words (`Input/Field.swift:377`).

### Assumptions beyond words

- Nothing handles right-to-left or bidirectional text. 98 of the 1072 locales macOS knows are right-to-left.
- Plain letter shortcuts match the typed character; only Ctrl chords of another script fall back to the US key position (`Sources/TesseraTerminalInput/Key+Standard.swift:28-32`). On a Cyrillic or Greek layout the plain ones should therefore not fire (inference).
- Text wraps at spaces and cuts a longer run at any character (`Sources/TesseraCore/Views/Text.swift:92-190`). Chinese and Japanese wrap, with no rule about punctuation at the start of a line.
- 18 locales default to the Persian, Buddhist or Islamic calendar, and 92 to digits other than `latn`.
- Avatar initials are the first 2 characters, uppercased (`Data/Avatar.swift:93,179`).

### Foundation's coverage

`Calendar(identifier: .gregorian)` with each available locale, on macOS 27.2 and on Linux with Swift 6.3.3:

- macOS knows 1072 locales in 306 languages; Linux knows 1034 in 285.
- 47 languages of the 306 get English weekday names, so 259 have their own.
- The first day of the week by locale: Monday 656, Sunday 376, Saturday 37, Friday 3.
- Of `en_US`, `de_DE`, `fr_FR`, `ja_JP`, `ar_EG`, `he_IL`, `ru_RU` and `th_TH`, only `th_TH` differed between the two systems: its short weekday names are full names on macOS and abbreviations on Linux.
- Windows was not run. It is built from the same swift-foundation sources and bundled ICU as Linux, so it should give Linux's names (inference).

### How names fit the column

A day takes 4 cells and its weekday name starts in the second (`Input/CalendarDrawing.swift:61,295-298`): 2 cells sit over the digits, 3 leave a one-cell gap, and 4 touch the next name.

The counts below are languages in which every locale passes, on macOS.

| Weekday rule                                              | Of 306          | Of the 259 with own names |
| --------------------------------------------------------- | --------------- | ------------------------- |
| The whole short name, 7 distinct                          | 306             | 259                       |
| Short name fits 2 / 3 / 4 cells                           | 26 / 205 / 245  | 26 / 158 / 198            |
| Very short name fits 2 / 3 / 4 cells                      | 298 / 305 / 306 | 251 / 258 / 259           |
| Very short name has 7 distinct values                     | 66              | 66                        |
| Short name cut to 1 cell, distinct                        | 38              | 38                        |
| Cut to 2 cells, distinct                                  | 201             | 154                       |
| Cut to 3 cells, distinct                                  | 273             | 226                       |
| Cut to 4 cells, distinct                                  | 289             | 242                       |
| Very short if distinct and at most 2 cells, else cut to 2 | not counted     | 172                       |
| The same, after stripping a shared prefix                 | not counted     | 181                       |
| The same with 3 cells, without and with stripping         | not counted     | 236 and 241               |

| Month rule                              | Of 306                |
| --------------------------------------- | --------------------- |
| Short month, 12 distinct                | 306                   |
| Short month fits 3 / 4 / 5 / 6 cells    | 184 / 234 / 253 / 267 |
| Full name cut to 3 characters, distinct | 218                   |

- Cut to 2 cells, the names repeat in, among others, Chinese, Portuguese, Indonesian, Swahili, Vietnamese, Urdu and Hebrew. They stay distinct in English, Spanish, Arabic, French, German, Russian, Japanese, Korean, Hindi, Bengali, Turkish, Italian, Polish, Ukrainian, Dutch, Greek, Czech, Swedish, Thai, Persian, Marathi, Telugu and Tamil.
- The widest short weekday name is 21 cells (`cic`), the widest very short one 4 (`sd`), the widest short month 21 (`bua`), and the widest month name 30 (`kde`), against a grid of 28 cells.

### What `Locale.current` says

| Platform | `Locale.current`                                                                                | Evidence                    |
| -------- | ----------------------------------------------------------------------------------------------- | --------------------------- |
| Linux    | `en_001`, whose week starts on Monday, with `LANG`, `LC_TIME`, `LC_ALL`, `C` or `POSIX` set     | Run                         |
| macOS    | The system setting; those variables are ignored (`de_DE`, `ja_JP` and `POSIX` all gave `en_US`) | Run                         |
| Windows  | `en_001`, the same code path as Linux                                                           | Read in the source, not run |

swift-foundation 6.3.3 fixes `en_001` outside Darwin (`Sources/FoundationEssentials/Locale/Locale_Cache.swift`), and so do 6.4.x and `main`, which reads system settings on Android only. [swift-foundation#717](https://github.com/swiftlang/swift-foundation/issues/717) is open. [swift-foundation#2057](https://github.com/swiftlang/swift-foundation/pull/2057) would read `LC_ALL`, `LC_MESSAGES` and `LANG`, but not `LC_TIME`, and is not merged.

### Size

Linux aarch64 (Ubuntu 24.04), Swift 6.3.3, static musl SDK, release, stripped, at commit `736b7049`:

| Program                                                          | Bytes      |
| ---------------------------------------------------------------- | ---------- |
| `print` only                                                     | 6,389,104  |
| `Date()` from `import Foundation`                                | 6,401,392  |
| `ProcessInfo`                                                    | 9,694,576  |
| `Calendar(identifier: .gregorian).shortStandaloneWeekdaySymbols` | 49,565,040 |
| `String(format:)`, or `FileHandle(forReadingFrom:)`              | 56,429,496 |
| Smallest program that imports `Tessera`                          | 65,133,608 |
| HelloTessera                                                     | 57,728,040 |
| HelloTessera with one use of `Calendar`                          | 57,728,040 |

- A program that imports Tessera already links ICU, so a `Calendar` adds nothing to it today.
- Two lines of the library pull ICU in, each by itself: `String(format:)` at `Sources/TesseraTerminalIO/TerminfoDatabase.swift:227` and `FileHandle` at line 154. Whether others do was not checked. With none left, a calendar that used Foundation would add about 43 to 50 MB to a static program.
- Linked against glibc, HelloTessera is 6,041,176 bytes and loads shared libraries, of which `lib_FoundationICU.so` is 40,616,272.
- HelloTessera does not build against static musl as it is, because `Examples/Sources/ExampleSupport/TerminalExampleSupport.swift:6` imports `Glibc`; it was measured with that line changed. CI's static job builds the library targets only (`scripts/build-static-linux.sh`).

### Designs

Each needs a week start on any of the 7 days, a rule for names wider than the column, and the legend words, most of which Foundation does not have. A locale or a set of words can travel in the environment, as the charset does (`Sources/TesseraCore/Styling/Charset.swift`), and tests then set it.

| Design                            | What it is                                                                                | Costs                                                                                                                                                                                                                                | Gives                                                       |
| --------------------------------- | ----------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ----------------------------------------------------------- |
| A. The program supplies the words | A public environment value: month and weekday names, date and title formats, legend words | New public API, about 40 strings and a few formatters for the calendar; each program localizes; an English default is still English in the source                                                                                    | Any language, the same on every platform, no new dependency |
| B. Tessera reads Foundation       | Names and the first day of the week from a locale in the environment                      | Ties the library to ICU; must read `LANG` and `LC_*` itself outside Darwin; 47 languages stay English; needs a width rule; output can differ by platform and ICU version, so tests must fix the words; the legend words still need A | The languages Foundation has, with no work by the program   |
| C. A, plus an optional module     | The core takes words as in A; a second product fills them from Foundation                 | A's API, and a module with its tests; B's limits for programs that use it                                                                                                                                                            | A core free of ICU, and each program chooses                |
| D. Tessera ships CLDR tables      | Generated names inside the package                                                        | A generator, its updates and the Unicode license; about 100 KB of names (estimate); the legend words still to be translated                                                                                                          | The same output everywhere, without Foundation              |

None of them brings right-to-left layout, other calendars or other digits by itself.

### Not verified

- Nothing was run on Windows.
- How terminals show right-to-left text and complex scripts, and whether their widths there match the counted cells.
- What the calendar does with a title wider than its grid.
- Whether the library has other uses of Foundation that link ICU.
- The size of the data design D would ship.

## Conclusion

Foundation can name months and weekdays for 259 languages at no added size today, but it cannot say which locale the person uses on Linux or Windows, lacks most of the legend words, and leaves 47 languages in English. No rule for cutting its names fits every language into the present column. Which design to take, and whether an English default is acceptable, is the owner's choice; this record recommends none.
