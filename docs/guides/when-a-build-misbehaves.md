---
type: guide
description: Failures that come from stale builds, parallel builds, SSH, SwiftPM, or git and not from the change, and what ends each.
---

# When a build or a test misbehaves

Failures that come from the tools or the machine and not from the change, with what ends each.

## Stale builds

An incremental build can keep an object compiled against an old layout. It happens after an enum gains a case, a type gains a stored property, a target gains a file, commits are joined or rebased, or a build folder is copied with a checkout. It looks like one of these:

- a crash with signal 11, a bus error, or exit status 139, in code the change did not touch
- a test that names another enum case than its source does
- `cannot find type` for a type that is there

Delete the folders of the changed modules under `.build` (or `Examples/.build`) and build again. When that is not enough, delete the whole `.build`. Two cases have a smaller cure:

- **Examples built with Swift 6.3 do not see a new file or case of the package:** delete `debug.yaml` in their build folder.
- **The catalogue's states are old:** touch `Examples/Sources/KindCatalogue/*.swift`.

The Windows guest keeps a warm `.build` of its own; delete the target's folder there.

## Several builds at once

- **`ModuleCache` errors:** builds side by side can corrupt a package's cache. Delete it and build again.
- **"Too many open files":** many builds at once can reach the system's limit. Run fewer.

## Downloads over SSH

The login keychain is locked in an SSH session, so SwiftPM cannot download the `GhosttyVTLibrary` artifact (status -25308). Fetch it first with `swift package resolve --disable-keychain`.

## `Package.resolved` changes by itself

A plain SwiftPM command under Swift 6.3 rewrites the file, and so does a language server from that toolchain rooted in the checkout. Discard the change, and look at `git status` before `git commit -a`. Declaring swift-issue-reporting as a direct dependency does not cure it: alone it moves the drift to Swift 6.4, and beside xctest-dynamic-overlay it breaks the Swift 6.3.3 build with `conflicting name: 'IssueReporting'`.

## Git and the hooks

- **Do not pipe `git commit` into `head`** or another command that exits early: the hooks die of SIGPIPE. Send the output to a file.
- **A `fixup!` subject is refused** by the commit-msg hook. Check the files with `hk check`, commit with `--no-verify`, and squash before it lands.
- **A rebase stops with "local changes would be overwritten"** on a file you did not change: run `git update-index --really-refresh` and continue.
- **Two branches that each pass can break the build together** without a conflict. Build the joined branch before calling it landed.
- **The spelling fixer edits string literals too,** expected values in tests among them. Read its changes.
- **SwiftLint's fix deletes an import** when a file has both `import X` and `@testable import X`. A test that needs `@testable` imports the module that way alone.
