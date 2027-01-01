# Log

## 2027-01-01

- Measured what Tessera costs for the first time ([record](research/measuring-performance.md)), with a `Benchmarks` package to repeat it, and proposed [a plan](plans/performance-baseline.md) to hold and lower it. Three findings are in [Known issues](known-issues.md#speed-and-power).
- Closed the plan for [the calendar's languages](plans/calendar-languages.md): a program shows the calendar, its dates and the marks in its numbers in the person's language with `TesseraLocales`, and the demo `night-train` does so in five.

## 2026-12-31

- Closed the plan for [random input tests](plans/random-input-tests.md) of the input parser: rules on seeded input, five faults found and fixed, and a section on [random input](guides/writing-a-test.md#random-input) in the test guide.

## 2026-12-29

- Closed the plan for [the supported versions](plans/supported-versions.md): the newest Swift and systems are the baseline of every check, and the ones before them are tested nightly and before a release ([rules](architecture/toolchain-lanes.md), [guide for the next move](guides/moving-to-a-new-swift.md)).

## 2026-12-27

- Closed the two plans of the view layer, [the kind layer](plans/kind-layer.md) and [its tooling](plans/phase-4-view-layer-and-developer-tooling.md), and wrote a short plan for each outcome still ahead ([plans](plans.md)). Every rule they held is now on the page or in the comment of the code it governs, and every known fault in [Known issues](known-issues.md). New pages: [the quality gate](architecture/quality-gate.md), [When a build misbehaves](guides/when-a-build-misbehaves.md), and [Writing a test](guides/writing-a-test.md).

## 2026-10-25

- Moved the file-level quality checks into hk steps ([plan](plans/hk-quality-steps.md), [architecture](architecture/developer-tooling.md#file-level-quality-checks)): `hk.pkl` declares `swiftlint`, `swift-format`, `prettier`, `rumdl`, `codespell`, and `docc` once, and the pre-commit hook (run in the checkout through `mise x -- hk run pre-commit`, so a commit from a shell without mise activated passes the same checks), `hk check` and `hk check --staged`, and `mise run quality:lint` (`hk check --all` without the `docc` step, in CI too) run them from there. The changed-file task and runner, the staged-snapshot hook script, the markup wrappers, and the per-tool SwiftLint, swift-format, and spelling tasks are gone; `quality:format` is `hk fix --all`.
- Adopted an [API deprecation](architecture/api-deprecation.md) policy modeled on the Composable Architecture ([research](research/tca-deprecation-practice.md)): hard deprecation for one minor release before 1.0 and until the next major release after it, `unavailable` stubs until the next major release, one banner-grouped `Deprecations.swift` per module, DocC deprecation articles and cumulative migration guides, and package traits documented as the option for staging a major release.

## 2026-10-23

- Shipped libghostty-vt as a prebuilt SE-0482 artifact bundle ([plan](plans/libghostty-vt-binary-distribution.md), [architecture](architecture/libghostty-vt-distribution.md)): `.github/workflows/ghostty-vt.yml` publishes the `ghostty-vt-f54340ad7781` prerelease (republished as `-r2` with the linked licenses) with seven variants, `Package.swift` links it by URL and checksum with the Ghostty headers committed and no `unsafeFlags`, CI and the VM tasks stop building Zig, and a `version consumer` job proves a by-version dependency on macOS, Linux, and Windows. [Updating Ghostty VT](guides/updating-ghostty-vt.md) covers pin bumps.
- Followed up on the libghostty-vt reviews: the producer refuses to replace a published zip or publish an incomplete bundle without an explicit dispatch input, no longer runs on pull requests, and ships the linked components' licenses ([`scripts/ghostty-vt-licenses/`](../scripts/ghostty-vt-licenses/README.md)); CI runs the x86_64 macOS slice and a Static Linux SDK build (`TesseraTerminalIO` now imports `Musl`), and `mise run linux:build` works with swiftly linked or unlinked; and the resolved files belong to the Swift 6.4 lane, with every repository entry point passing `--only-use-versions-from-resolved-file` so Swift 6.3 no longer rewrites them ([Toolchain lanes](architecture/toolchain-lanes.md)).

## 2026-10-22

- Moved the project documentation into this IWE workspace (plan 035 Step 5.2): plans and research records took slug names under `plans/` and `research/`, the design catalog moved under `design/`, the contributor guides under `guides/`, and the spec was split into `spec/` pages. `docs/plans.md` is rendered from plan frontmatter by `scripts/plans.py`, and `docs/architecture/` opened with the toolchain-lanes decision from plan 035 Phase 2.
- Added [Tessera VMs](guides/vms.md) (plan 035 Step 5.6): `scripts/vm.py` and the `vm:` tasks build macOS bases from Cirrus Labs vanilla images with a scripted Xcode install, clone `tessera-macos-26` and `tessera-macos-27` from them, deliver the working tree and run the check matrix in the guest, and drive the Lima VM, whose tasks moved from `linux:` to `vm:linux-*` (the old names remain aliases). VM disks live under `~/.local/share/vms/<manager>/`.
- Moved the Windows lane to a UTM guest driven by `scripts/vm.py` (`mise run vm:windows-*`) and retired the Frost workflow: [Windows VM with UTM](guides/windows-vm.md) now covers the path from an ISO or an existing bundle to `vm:windows-test`, with snapshots, the generated SSH config, and troubleshooting; the Frost scripts, tasks, guide, and the QEMU, swtpm, and sshpass Homebrew dependencies are gone.
