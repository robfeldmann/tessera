---
type: guide
description: What makes a test hang or pass on one platform only, and when to test with random input.
---

# Writing a test

[Contributing](../../CONTRIBUTING.md#testing) has the conventions. This page has what makes a test here hang, or pass on one platform only, and when random input is worth it.

## Waiting

- **Give every test that waits on a fake terminal a `.timeLimit`.** A reply that never comes otherwise hangs the run for as long as it is left.
- **Start the work it waits for in a task group.** A time limit cannot cancel an unstructured task.
- **A program or test that starts a child process takes its exit status.** On Linux, Swift Testing's exit tests wait for any child, and hang on an ended one that nobody has taken.
- **Read a pty's output as it arrives,** not after the child has ended: macOS throws away what an ended program wrote and nobody read.
- **Call `update()` after each event sent to a `ViewGraph`,** as the run loop does. Otherwise work held back by a pressed button runs in the middle of the next double click.

## The same on every platform

- **Split a file read from the repository at the `\n` scalar.** A checkout on Windows has CRLF, and `"\r\n"` is one `Character`, so a search for `"\n"` finds nothing.
- **Walk folders with `contentsOfDirectory` and join with `/`.** On Windows `FileManager.enumerator(atPath:)` joins names with backslashes.
- **Keep Foundation's own error descriptions out of expected output.** Linux words the same failure differently.
- **Deep view trees need stack.** Windows gives a program's main thread 1 MB, where macOS and Linux give 8 MB. The Examples link with `/STACK:8388608`, and a program with a tree as deep needs the same flag.

## Random input

Code that reads bytes or text from outside, or that has a slower, plainer way to get the same answer, gets a test on random input beside its written cases. `InputParserRandomTests` is the model for a rule that holds for any input, and `TextEditRandomTests` for a comparison with a plain model.

- **Fix the seeds.** `SystemRandomNumberGenerator` gives a failure that nobody can repeat. SplitMix64 gives the same numbers on every platform.
- **Build the input from pieces that mean something,** whole and damaged. Uniform bytes seldom get past the first two of a sequence.
- **Shorten a failing input before reporting it,** by leaving parts out while the rule still fails. Add what is left to the written cases.
- **Break the code on purpose, one line at a time, and see a rule fail.** A rule that no fault breaks tests nothing.
- **Look further before a release or after a change to the parser:** `TESSERA_RANDOM_SEEDS=1000 swift test --filter InputParserRandomTests` takes about five minutes.

The tests are written by hand. A property testing library, such as [swift-property-based](https://github.com/x-sheep/swift-property-based), earns its place once inputs are trees or commands that a few lines cannot shorten.

## Deprecated API

A test that still covers a deprecated API carries `@available(*, deprecated)`, so that deprecation warnings stay errors everywhere else.
