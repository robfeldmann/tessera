---
type: hub
stage: living
description: Contributor how-tos for the local environments and recurring maintenance.
---

# Guides

How-tos for contributors. The [contributing guide](../CONTRIBUTING.md) covers the workflow and the gates; these pages cover one environment or recurring task each.

- [Adding a catalogue page](guides/adding-a-catalogue-page.md): How a reference page gets its states in the kind catalogue: the page file, state names, gaps, goldens, the elements app, its scenario, and the checks.
- [Adding a kind](guides/adding-a-kind.md): How a kind of the Tern element reference becomes a Tessera view: its file, names, props, values, slots, fallback box, page index, and test table.
- [Choosing between looks](guides/choosing-between-looks.md): How an undecided look of a kind becomes a page of the looks program, how the owner picks between its two drawings, and how a pick is applied.
- [Highlighting code](guides/highlighting-code.md): How an app colours its code with a real grammar: a SyntaxHighlighter built on Tree-sitter, the versions that work together, and how to add a language.
- [Moving to a new Swift](guides/moving-to-a-new-swift.md): The file that names every supported version, the rule for what it holds, and the check that lists what a change to it leaves stale.
- [Local development state](guides/local-development-state.md): Where the Ghostty VT cache, Lima VM, UTM Windows guest, and other local state live, and how to diagnose them.
- [Tessera VMs](guides/vms.md): The macOS (Tart), Linux (Lima), and Windows (UTM) VMs: storage, names, building a macOS base with Xcode, and the `vm:` tasks.
- [Updating Ghostty VT](guides/updating-ghostty-vt.md): How to move to another libghostty-vt release and pack it for every platform.
- [When a build or a test misbehaves](guides/when-a-build-misbehaves.md): Failures that come from the tools or the machine and not from the change, and what ends each.
- [Windows VM with UTM](guides/windows-vm.md): The Windows 11 ARM64 test guest: create or import it, provision it, snapshot it, push the working tree, and run the tests.
- [Writing a test](guides/writing-a-test.md): What makes a test hang or pass on one platform only.
- [Writing a view's page](guides/writing-a-view-page.md): How a public view gets its DocC page: checking what it does, the compiled samples, the pictures drawn from them, the text, and the checks.
