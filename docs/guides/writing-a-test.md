---
type: guide
description: What makes a test hang or pass on one platform only, and how to write it so that it does neither.
---

# Writing a test

[Contributing](../../CONTRIBUTING.md#testing) has the conventions. This page has what makes a test here hang, or pass on one platform only.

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

## Deprecated API

A test that still covers a deprecated API carries `@available(*, deprecated)`, so that deprecation warnings stay errors everywhere else.
