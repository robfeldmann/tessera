# Third-Party Notices

This source distribution includes Ghostty's C headers (see [Ghostty VT](#ghostty-vt)), and names, short descriptions, and sample text from two other projects (see [Stencil's Tern SDK](#stencils-tern-sdk) and [oh-my-pi](#oh-my-pi)). It includes no other third-party source code. Swift Package Manager resolves the following components when building Tessera or its documentation and test targets. Their versions and revisions are pinned in [`Package.resolved`](Package.resolved) and, for examples, in [`Examples/Package.resolved`](Examples/Package.resolved).

## Apache License 2.0 Components

- [swift-argument-parser](https://github.com/apple/swift-argument-parser)
- [swift-docc-plugin](https://github.com/apple/swift-docc-plugin)
- [swift-docc-symbolkit](https://github.com/swiftlang/swift-docc-symbolkit)
- [swift-syntax](https://github.com/swiftlang/swift-syntax)
- [swift-system](https://github.com/apple/swift-system)

## MIT License Components

- [swift-custom-dump](https://github.com/pointfreeco/swift-custom-dump)
- [swift-displaywidth](https://github.com/ainame/swift-displaywidth)
- [swift-issue-reporting](https://github.com/pointfreeco/swift-issue-reporting)
- [swift-snapshot-testing](https://github.com/pointfreeco/swift-snapshot-testing)
- [swift-tern-sdk](https://github.com/robfeldmann/swift-tern-sdk), which has third-party notices of its own in its `THIRD_PARTY_NOTICES.md`
- [xctest-dynamic-overlay](https://github.com/pointfreeco/xctest-dynamic-overlay)

## Ghostty VT

Tessera includes the C headers of [Ghostty](https://github.com/ghostty-org/ghostty)'s `libghostty-vt` for the revision in [`scripts/ghostty-vt-version.txt`](scripts/ghostty-vt-version.txt), under [`Sources/CGhosttyVT/include/ghostty/`](Sources/CGhosttyVT/include/ghostty/). The `GhosttyVTLibrary` binary target downloads `libghostty-vt`, built from that revision, from this repository's `ghostty-vt-<revision>` release; that artifact bundle carries Ghostty's `LICENSE`. A Tessera distribution that includes any Ghostty-derived artifact must retain this attribution and the MIT license text below.

Copyright (c) 2024 Mitchell Hashimoto, Ghostty contributors

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

### Components linked into libghostty-vt

The `libghostty-vt` static archives also contain code from the components below, compiled in by Ghostty's build. Their license texts are in [`scripts/ghostty-vt-licenses/`](scripts/ghostty-vt-licenses/README.md), which the producer workflow ships in the artifact bundle as `THIRD_PARTY_LICENSES/`; a distribution of an app that links `libghostty-vt` must retain them too.

- [Highway](https://github.com/google/highway) 1.2.0: BSD-3-Clause (offered as Apache-2.0 OR BSD-3-Clause).
- [simdutf](https://github.com/simdutf/simdutf) 9.0.0: MIT (offered as Apache-2.0 OR MIT).
- [Wuffs](https://github.com/google/wuffs) 0.4.0-alpha.10: MIT (offered as Apache-2.0 OR MIT).
- [uucode](https://github.com/jacobsandlund/uucode) 0.2.0: MIT; with Unicode Character Database tables under the Unicode License V3 and Björn Höhrmann's UTF-8 decoder under MIT.
- [Zig](https://ziglang.org) 0.17.0 standard library and compiler-rt: MIT.

Every published bundle from `ghostty-vt-f54340ad7781-r2` on carries `THIRD_PARTY_LICENSES/`. The first one, `ghostty-vt-f54340ad7781`, carried only Ghostty's `LICENSE` and was deleted once `Package.swift` pointed at `-r2`.

## Stencil's Tern SDK

Tessera's list of view kinds began from the elements of [Tern](https://docs.stencil.so/tern/elements/), Stencil's terminal. These places hold material from Stencil's [Tern SDK](https://github.com/stencil-hq/tern-sdk) (commit `ca9fff91fc519af13b47a9cea52846f106f3533d`):

- [`Sources/TesseraWidgets/`](Sources/TesseraWidgets/): names of kinds, properties, and built-in icons, and some short phrases in documentation comments.
- [`docs/design/kinds/`](docs/design/kinds/): the same names, and some short phrases that describe them.
- [`Examples/Sources/KindCatalogue/Data.swift`](Examples/Sources/KindCatalogue/Data.swift): the list of icon names.
- [`docs/design/tokens.md`](docs/design/tokens.md): the icon names in its icon catalog.

The SDK's license covers only what comes from the SDK:

```text
MIT License

Copyright (c) 2026 Stencil Labs, Inc.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

Some descriptions in [`Sources/TesseraWidgets/`](Sources/TesseraWidgets/) and [`docs/design/`](docs/design/), and some sample text in [`Examples/`](Examples/) and [`Tests/`](Tests/), follow the [element reference](https://docs.stencil.so/tern/elements/) on Stencil's documentation site, which is separate from the SDK and not covered by the license above. The ideas in [the design guide](docs/design/guide.md) began with [Designing Views](https://docs.stencil.so/tern/guides/design.html) on the same site.

Tessera is an independent project, neither affiliated with Stencil nor endorsed by them.

## oh-my-pi

These files hold short text from the screens of [oh-my-pi](https://github.com/can1357/oh-my-pi), or the shape of its data, as sample data:

- [`Examples/Sources/KindCatalogue/Data.swift`](Examples/Sources/KindCatalogue/Data.swift): two rows of its table of keys.
- [`Examples/Sources/KindCatalogue/Input.swift`](Examples/Sources/KindCatalogue/Input.swift): its composer's placeholder and hint text.
- [`Examples/Sources/KindCatalogue/Layout.swift`](Examples/Sources/KindCatalogue/Layout.swift): a tip from its welcome screen.
- [`Examples/Sources/KindCatalogue/Lists.swift`](Examples/Sources/KindCatalogue/Lists.swift): its sign-in sheet and the search prompt of its model picker.
- [`Examples/Sources/KindCatalogue/Work.swift`](Examples/Sources/KindCatalogue/Work.swift) and [`docs/design/kinds/shell.md`](docs/design/kinds/shell.md): the presentation it sends for a shell command.
- [`docs/design/widgets/picker.md`](docs/design/widgets/picker.md) and [`docs/design/widgets/multi-picker.md`](docs/design/widgets/multi-picker.md): the label "Other (type your own)".

The kind pages, the tests in [`Tests/TesseraWidgetsTests/`](Tests/TesseraWidgetsTests/), and the recorded drawings in [`Examples/KindGoldens/`](Examples/KindGoldens/) and [`Examples/Scenarios/`](Examples/Scenarios/) repeat some of the catalogue's sample text, from oh-my-pi and from Stencil's site.

oh-my-pi's license covers only what comes from oh-my-pi:

```text
MIT License

Copyright (c) 2025 Mario Zechner
Copyright (c) 2025-2026 Can Bölük
Copyright (c) 2026 Stencil Labs, Inc.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
