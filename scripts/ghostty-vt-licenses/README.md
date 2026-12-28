# libghostty-vt third-party licenses

The static libghostty-vt archives that `.github/workflows/ghostty-vt.yml` publishes contain code from Ghostty and from the components below. `scripts/package-libghostty-vt-bundle.sh` copies this directory into the artifact bundle as `THIRD_PARTY_LICENSES/`, beside Ghostty's own `LICENSE`, so the notices travel with the binaries. Where a component offers a choice of licenses, Tessera redistributes it under the one listed.

The objects end in `.o`, or in `.obj` in the Windows archives.

| Component | Version in libghostty-vt 1.1.0 | In the archive as | License | File |
| --- | --- | --- | --- | --- |
| [Highway](https://github.com/google/highway) | 1.2.0 | `highway_zcu.o`, `targets.o`, `per_target.o`, `abort.o` | BSD-3-Clause (of Apache-2.0 OR BSD-3-Clause) | `highway-LICENSE-BSD3` |
| [simdutf](https://github.com/simdutf/simdutf) | 9.0.0 | `simdutf.o` | MIT (of Apache-2.0 OR MIT) | `simdutf-LICENSE-MIT` |
| [Wuffs](https://github.com/google/wuffs) | 0.4.0-alpha.10 | `wuffs-v0.4.o` | MIT (of Apache-2.0 OR MIT) | `wuffs-LICENSE-MIT` |
| [uucode](https://github.com/jacobsandlund/uucode) | 0.2.0 | Unicode property code and tables in the Zig object | MIT | `uucode-LICENSE` |
| Unicode Character Database, through uucode | as vendored by uucode 0.2.0 | Unicode property tables | Unicode License V3 | `unicode-LICENSE` |
| Björn Höhrmann's UTF-8 decoder, through uucode | as vendored by uucode 0.2.0 | UTF-8 decoding in the Zig object | MIT | `hoehrmann-utf8-decoder-LICENSE` |
| [rgb](https://gitlab.freedesktop.org/xorg/app/rgb) from X.Org | as vendored by Ghostty | The `rgb.txt` color names in the Zig object | X11 and MIT | `x11-rgb-LICENSE` |
| [translate-c](https://codeberg.org/ziglang/translate-c) | 2.0.0 | Helper code in the Zig object | MIT, with the same text as Zig's | `zig-LICENSE` |
| [Zig](https://ziglang.org) standard library and compiler-rt | 0.17.0 for Linux, 0.17.1 in Ghostty's macOS and Windows builds | `ghostty-vt-static_zcu.o`, `compiler_rt.o` | MIT | `zig-LICENSE` |

Every new version is checked against this table: `ar t` on an archive lists its objects, and `deps/libghostty-vt-third-party.json` in Ghostty's source release lists the third-party code it links. That list leaves out `rgb.txt`, which Ghostty keeps in its own source, and Zig's own code. [Updating Ghostty VT](../../docs/guides/updating-ghostty-vt.md) has the step.
