---
kind: view
status: wireframed
wire: elapsed
swift: Elapsed
page: Motion
group: motion
milestone: 4
cells: fallback
described: true
props:
- age
- format
- stopped
---

# Elapsed

How long something has been running, or how long until it happens, as text that keeps itself up to date.

TSP reference: `elements/motion.md#elapsed`.

## Anatomy

One line of text in `secondary`, right-aligned in seven cells. It has no mark and no label; the program puts those beside it.

| Time shown  | `short` (default) | `clock`   |
| ----------- | ----------------- | --------- |
| under 1 min | `12.3s`           | `0:12`    |
| under 1 h   | `4m 05s`          | `4:05`    |
| 1 h or more | `1h 02m`          | `1:02:03` |

- **Rounding.** Down to the last unit shown, so a time never runs ahead. A time below zero is zero. There are no days: 26 hours are `26h 00m`.
- **Seven cells.** `59m 59s`, `23h 59m` and `1:02:03` need seven, so up to 100 hours in `short`, and 10 in `clock`, the text gets longer and shorter without moving what stands beside it. A longer time takes the cells it needs.
- **`age`** is how long it had been running when the program built it. The count is `age` plus the time since.
- **A negative `age`** counts down from `-age` to zero and stays there.
- **`stopped`** shows that time and does not move, whatever `age` says. It looks as it did running: what ended, and how, is for the mark or the word beside it.
- **An unknown `format`** is `short`.

## Frames

The time is read from [the clock every moving kind shares](../tokens.md#motion), and only on its beats: every 100 ms while a `short` time is under a minute, otherwise every 1000 ms. A timer that arrives between two beats shows its `age` until the next one.

`shown = age + max(0, floor(now / beat) * beat - arrived)`, and for a countdown `max(0, -age - max(0, floor(now / beat) * beat - arrived))`. A `short` time takes the 100 ms beat first; when that gives a minute or more it takes the 1000 ms beat, and not less than `1m 00s`.

A timer built at 0 ms with an age of 58 750 ms, over the minute:

```text
    ms    short   clock
     0    58.7s    0:58
   100    58.8s    0:58
   200    58.9s    0:58
   300    59.0s    0:58
   400    59.1s    0:58
  1200    59.9s    0:59
  1300   1m 00s    0:59
  2000   1m 00s    1:00
  3000   1m 01s    1:01
```

Over the hour, with an age of 3 597 500 ms:

```text
    ms     short     clock
     0   59m 57s     59:57
  1000   59m 58s     59:58
  2000   59m 59s     59:59
  3000    1h 00m   1:00:00
  4000    1h 00m   1:00:01
```

A countdown with an age of -3250 ms, to its end:

```text
    ms   short   clock
     0    3.2s    0:03
   100    3.1s    0:03
   200    3.0s    0:03
   300    2.9s    0:03
  1000    2.2s    0:02
  2000    1.2s    0:01
  3000    0.2s    0:00
  3100    0.1s    0:00
  3200    0.0s    0:00
  3300    0.0s    0:00
  4000    0.0s    0:00
```

- **At time zero** a timer shows its `age` as it was given, which is the frame of snapshots and still pictures.
- **In step.** Beats belong to the clock and not to the timer, so all timers on a page change in the same frame, even when they began at different times. The price is that a time in seconds can be up to a second late, never early. Timer A here arrives at 0 ms, and B at 200 ms:

```text
    ms       A      B   B clock
     0   12.3s
   100   12.4s
   200   12.5s   4.3s      0:04
   300   12.6s   4.4s      0:04
   400   12.7s   4.5s      0:04
  1000   13.3s   5.1s      0:05
  2000   14.3s   6.1s      0:06
```

- **What changes.** One digit on most beats; at most the seven cells.
- **Ticks.** While it is in view, a running timer asks for a frame on its beat. A stopped timer, a countdown at zero, one out of view, and one on a described surface ask for none. It asks for 100 ms only while it shows tenths, or, for a `short` countdown, from 61 s on, so that it passes the minute on time.

## States

### default

A running timer, a stopped one, a countdown, an hour in both formats, and one with no props. At time zero:

```wireframe 80x6 id=default-80
  12.3s
  18.4s
   0:30
1:02:05
 1h 02m
   0.0s
```

```text
Callouts (80x6, 0-based):
1. r0-r5 c0-c6  Time -- seven cells, the digits at the right; `secondary`
2. r0           running: moves every 100 ms
3. r1           stopped: never moves
4. r2           a countdown as a clock: moves every second and stops at 0:00
5. r3-r4        one hour and more, as `clock` and as `short`: move every second, though `short` looks the same for a minute
6. r5           no age: a count from zero
```

```text
── chars ──
  12.3s
  18.4s
   0:30
1:02:05
 1h 02m
   0.0s
── style ──
..aaaaa
..aaaaa
...aaaa
aaaaaaa
.aa.aaa
...aaaa
── legend ──
.  default
a  fg=secondary -- the time
```

The same page 1500 ms later. The stopped one has not moved:

```wireframe 80x6 id=default-later-80
  13.8s
  18.4s
   0:29
1:02:06
 1h 02m
   1.5s
```

```text
── chars ──
  13.8s
  18.4s
   0:29
1:02:06
 1h 02m
   1.5s
── style ──
..aaaaa
..aaaaa
...aaaa
aaaaaaa
.aa.aaa
...aaaa
── legend ──
.  default
a  fg=secondary -- the time
```

It is the same page in 40 columns, and in ASCII, for the text holds nothing else:

```wireframe 40x6 id=default-40
  12.3s
  18.4s
   0:30
1:02:05
 1h 02m
   0.0s
```

```text
── chars ──
  12.3s
  18.4s
   0:30
1:02:05
 1h 02m
   0.0s
── style ──
..aaaaa
..aaaaa
...aaaa
aaaaaaa
.aa.aaa
...aaaa
── legend ──
.  default
a  fg=secondary -- the time
```

```wireframe 40x6 id=default-ascii-40
  12.3s
  18.4s
   0:30
1:02:05
 1h 02m
   0.0s
```

```text
── chars ──
  12.3s
  18.4s
   0:30
1:02:05
 1h 02m
   0.0s
── style ──
..aaaaa
..aaaaa
...aaaa
aaaaaaa
.aa.aaa
...aaaa
── legend ──
.  default
a  fg=secondary -- the time
```

### default-step-1

The first timer has stopped at 13.8 s. The digits stay in their cells.

```wireframe 80x6 id=default-step-1-80
  13.8s
  18.4s
   0:30
1:02:05
 1h 02m
   0.0s
```

```text
── chars ──
  13.8s
  18.4s
   0:30
1:02:05
 1h 02m
   0.0s
── style ──
..aaaaa
..aaaaa
...aaaa
aaaaaaa
.aa.aaa
...aaaa
── legend ──
.  default
a  fg=secondary -- the time
```

```wireframe 40x6 id=default-step-1-40
  13.8s
  18.4s
   0:30
1:02:05
 1h 02m
   0.0s
```

```text
── chars ──
  13.8s
  18.4s
   0:30
1:02:05
 1h 02m
   0.0s
── style ──
..aaaaa
..aaaaa
...aaaa
aaaaaaa
.aa.aaa
...aaaa
── legend ──
.  default
a  fg=secondary -- the time
```

### preview-badges-and-elapsed

The timers of a row of icons, badges and timers, two cells apart: one running, one stopped as a clock.

```wireframe 80x1 id=preview-badges-and-elapsed-80
  12.3s     4:05
```

```text
── chars ──
  12.3s     4:05
── style ──
..aaaaa.....aaaa
── legend ──
.  default
a  fg=secondary -- the time
```

```wireframe 40x1 id=preview-badges-and-elapsed-40
  12.3s     4:05
```

```text
── chars ──
  12.3s     4:05
── style ──
..aaaaa.....aaaa
── legend ──
.  default
a  fg=secondary -- the time
```

### Without colour

`secondary` is dim, so the time is.

```wireframe 40x6 id=mono-40
  12.3s
  18.4s
   0:30
1:02:05
 1h 02m
   0.0s
```

```text
── chars ──
  12.3s
  18.4s
   0:30
1:02:05
 1h 02m
   0.0s
── style ──
..aaaaa
..aaaaa
...aaaa
aaaaaaa
.aa.aaa
...aaaa
── legend ──
.  default
a  dim -- the time
```

### Still

With motion off a timer keeps counting: the number is the content, not decoration. A program that wants a quiet page sets `format` to `clock`, which changes once a second.

### Too narrow

1. Under seven cells the blanks before the digits go: `4m 05s` in six.
2. When the text itself does not fit, its smaller unit goes: `4m`, `1h`, and `12s` for `12.3s`. A `clock` has no unit to drop.
3. When that does not fit either, one cell shows `…`, or `~` in ASCII. A time is never cut in the middle, since `1:0` reads as another time.

## Key table

| Key     | Precondition | Effect                       | Consumed |
| ------- | ------------ | ---------------------------- | -------- |
| any key | always       | none: a timer takes no focus | no       |

## Mouse table

| Event | Region  | Precondition | Effect                              | Consumed |
| ----- | ------- | ------------ | ----------------------------------- | -------- |
| any   | Elapsed | always       | none: it goes to the view behind it | no       |

## State model

| State                      | Owner       | Type                 | Reset or clamp rule                                                                                  |
| -------------------------- | ----------- | -------------------- | ---------------------------------------------------------------------------------------------------- |
| `age`, `stopped`, `format` | program     | props                | no `age` is 0; a negative `stopped` is 0                                                             |
| arrived                    | kind        | milliseconds         | set to the clock when the timer appears and when `age` becomes another number                        |
| now                        | environment | milliseconds         | the shared clock; zero when the program starts                                                       |
| time shown                 | derived     | milliseconds         | worked out at each draw; never stored                                                                |
| tick requirement           | derived     | an interval, or none | 100 ms with tenths, else 1000 ms; none when stopped, at zero, out of view, or on a described surface |

A program draws its whole view again on every update, so an `age` that is the same number again leaves the count running. (owner to weigh) The reference starts the count again at every `age` that arrives; with it, any update of the page would throw a timer back.

A timer that scrolls out of view and back, or whose view is covered, shows the right time at once.

## Described form

`age`, `stopped` and `format`. The terminal counts by itself: nothing is sent as time passes, and the program asks for no ticks. `age` is sent when the program gives another one. When the whole node has to be sent again, as after a reconnect, its `age` is what the timer shows at that moment, so the terminal goes on from there.

## Accessibility

A timer whose value is the time in words ("4 minutes 5 seconds", "30 seconds left"), named by the program. It is not announced as it counts; the program announces the end.

## Sizing

| Proposal              | Result | Rule                              |
| --------------------- | ------ | --------------------------------- |
| nil x nil, `12.3s`    | 7x1    | the digits at the right           |
| nil x nil, `123h 04m` | 8x1    | a longer time takes what it needs |
| 80 x nil, `12.3s`     | 7x1    | it never stretches                |
| 6 x nil, `4m 05s`     | 6x1    | no blanks before the digits       |
| 5 x nil, `4m 05s`     | 2x1    | `4m`                              |
| 1 x nil, any          | 1x1    | `…`                               |

## Colour

| Part | Role        | `NO_COLOR` |
| ---- | ----------- | ---------- |
| time | `secondary` | dim        |

A `tone` colours the time in its role, for a countdown that runs out or a job that is late.

## Degradation

- **ASCII.** Digits, letters and `:` only.
- **Terminal under load.** The next frame shows the right time; no beat is caught up.

## Open questions

- **Fixed-width numbers, or their own width.** One question for this kind and [`Rate`](rate.md). Proposed: a fixed width with the digits at the right, seven cells for a time and four for a rate, so units stand under each other in a column and nothing beside a number moves. The cost is a few blanks before a short one. The first job here goes from `9.9s` to `10.0s`:

```wireframe 40x6 id=look-seven-40
build      9.9s  acme-api

build     10.0s  acme-api
tests     18.5s  acme-api
deploy   4m 05s  acme-api
image    1h 02m  acme-api
```

```text
── chars ──
build      9.9s  acme-api

build     10.0s  acme-api
tests     18.5s  acme-api
deploy   4m 05s  acme-api
image    1h 02m  acme-api
── style ──
aaaaa......bbbb..aaaaaaaa

aaaaa.....bbbbb..aaaaaaaa
aaaaa.....bbbbb..aaaaaaaa
aaaaaa...bb.bbb..aaaaaaaa
aaaaa....bb.bbb..aaaaaaaa
── legend ──
.  default
a  fg=primary -- the label beside it
b  fg=secondary -- the time
```

The same with a rate at 8.4, 42.3, 104 and 1234:

```wireframe 40x4 id=look-rate-four-40
in  8.4 tok/s  gpt-5
in 42.3 tok/s  gpt-5
in  104 tok/s  gpt-5
in 1234 tok/s  gpt-5
```

```text
── chars ──
in  8.4 tok/s  gpt-5
in 42.3 tok/s  gpt-5
in  104 tok/s  gpt-5
in 1234 tok/s  gpt-5
── style ──
aa..bbb.aaaaa..aaaaa
aa.bbbb.aaaaa..aaaaa
aa..bbb.aaaaa..aaaaa
aa.bbbb.aaaaa..aaaaa
── legend ──
.  default
a  fg=secondary -- the unit, and the text around the rate
b  fg=primary -- the number
```

The alternative is each number's own width. A single timer sits close to its label, and what follows it moves by a cell a few times in its life:

```wireframe 40x6 id=look-natural-40
build   9.9s  acme-api

build   10.0s  acme-api
tests   18.5s  acme-api
deploy  4m 05s  acme-api
image   1h 02m  acme-api
```

```text
── chars ──
build   9.9s  acme-api

build   10.0s  acme-api
tests   18.5s  acme-api
deploy  4m 05s  acme-api
image   1h 02m  acme-api
── style ──
aaaaa...bbbb..aaaaaaaa

aaaaa...bbbbb..aaaaaaaa
aaaaa...bbbbb..aaaaaaaa
aaaaaa..bb.bbb..aaaaaaaa
aaaaa...bb.bbb..aaaaaaaa
── legend ──
.  default
a  fg=primary -- the label beside it
b  fg=secondary -- the time
```

A rate changes its length often, and a glide can do it within half a second, so what follows it moves much more:

```wireframe 40x4 id=look-rate-natural-40
in 8.4 tok/s  gpt-5
in 42.3 tok/s  gpt-5
in 104 tok/s  gpt-5
in 1234 tok/s  gpt-5
```

```text
── chars ──
in 8.4 tok/s  gpt-5
in 42.3 tok/s  gpt-5
in 104 tok/s  gpt-5
in 1234 tok/s  gpt-5
── style ──
aa.bbb.aaaaa..aaaaa
aa.bbbb.aaaaa..aaaaa
aa.bbb.aaaaa..aaaaa
aa.bbbb.aaaaa..aaaaa
── legend ──
.  default
a  fg=secondary -- the unit, and the text around the rate
b  fg=primary -- the number
```
