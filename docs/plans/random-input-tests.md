---
type: plan
stage: done
created: 2026-12-31
completed: 2026-12-31
order: 55
description: Tests that throw seeded random bytes at the input parser and the quit-key scanner, and shorten any input that breaks a rule.
---

# Find input parser bugs that nobody thought to test for

You will have tests that make up terminal input, thousands of cases a run, and check rules that must hold for any bytes. The parser reads whatever a terminal sends, and its tests so far cover only inputs someone wrote down. A failure names its seed and prints the shortest input found that still fails, ready to paste into an ordinary test.

## Outcome

`InputParserRandomTests` checks eleven rules on 44,000 inputs in one to three seconds. It never crashed the parser. Building it turned up five faults, each fixed in a commit of its own; what is left of the one about pastes is in [Known issues](../known-issues.md#keys-and-the-pointer). Ten of twelve planted faults were caught: one of the others changes nothing, and the written cases catch the other. A coverage-guided run of 1.4 million inputs outside the repository found nothing more. [Writing a test](../guides/writing-a-test.md#random-input) says when to write such a test, and why without a library.

## Steps

- [x] The input parser keeps its rules on random input
- [x] The quit-key scanner finds the key where the parser reports it, on random input
- [x] Each rule is shown to catch a fault put in on purpose
- [x] A coverage-guided run says whether random input misses anything
- [x] What the tests found is fixed or on a page
- [x] The test guide says when to write a random test and how

## Done when

- `swift test --filter InputParserRandomTests` passes, and each planted fault that changes what the parser does fails a rule or a written case.
- The tests add no more than a few seconds to a run.
- Setting one environment variable runs many more seeds.

## Not doing

- Random tests of the renderer and the Markdown and ANSI text readers: each needs rules of its own, so each is its own change.
- A coverage-guided fuzzer in the repository: Xcode's toolchain has none, and SwiftPM needs a package of its own for it.

## Approach

`Tests/TesseraTerminalInputTests/InputParserRandomTests.swift` holds the tests, beside the ones with written cases, whose sequences it reuses.
