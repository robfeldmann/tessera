---
type: guide
description: 'Tessera''s macOS (Tart), Linux (Lima), and Windows (UTM) VMs: storage, names, Xcode in macOS bases, and the vm: tasks'
---

# Tessera VMs

Tessera tests on clean systems from a Mac. `scripts/vm.py` drives the guests through the `vm:` tasks. The tasks live in this repository and depend on nobody's dotfiles, so any contributor with an Apple silicon Mac can run them. The script also has to run under macOS's system Python 3.9, which a login shell can pick ahead of the mise one, so it uses nothing newer, `tomllib` included.

| Guest            | Manager                        | Tasks          | Runs                                                             |
| ---------------- | ------------------------------ | -------------- | ---------------------------------------------------------------- |
| macOS            | [Tart](https://tart.run/)      | `vm:macos-*`   | the whole check matrix with only one toolchain's Xcode installed |
| Linux            | [Lima](https://lima-vm.io/)    | `vm:linux-*`   | the Linux suite                                                  |
| Windows 11 ARM64 | [UTM](https://mac.getutm.app/) | `vm:windows-*` | the Windows suite ([Windows VM with UTM](windows-vm.md))         |

Requirements: an Apple silicon Mac, `mise install` (it provides Tart, with the rest of the tools in `mise.toml`), and `brew bundle install` (it provides Lima and UTM).

## Storage

VM disks live outside the repository and outside the managers' defaults, one directory per manager:

| Manager | Directory                  | Override    |
| ------- | -------------------------- | ----------- |
| Tart    | `~/.local/share/vms/tart/` | `TART_HOME` |
| Lima    | `~/.local/share/vms/lima/` | `LIMA_HOME` |

The tasks set `TART_HOME` and `LIMA_HOME` for their own commands only, so running `tart` or `limactl` by hand still uses your own setting (`~/.tart` and `~/.lima` unless you export these variables). Export the variable in your shell to keep the disks somewhere else, and use the same value when you call the manager directly, for example `TART_HOME=~/.local/share/vms/tart tart list`. The disks are reproducible from these tasks, so the directory is a good candidate for excluding from backups.

A macOS base is the vanilla image (about 25 GB on disk) plus Xcode; work instances are APFS clones of it and only claim what they change. `mise run vm:status` lists the Tart, Lima, and UTM guests. UTM keeps the Windows guest's bundle in its own documents folder; see the [Windows guide](windows-vm.md).

## Names

Bases are named `base-<os>-<version>` and are never started after they are built; work instances are cloned from them and named `<project>-<os>[-<arch>][-<role>]`. Tessera's macOS bases include the Xcode version, so they never collide with plain `base-macos-<version>` bases built for other purposes.

| Set    | Base                                                  | Instance              | Toolchain                      |
| ------ | ----------------------------------------------------- | --------------------- | ------------------------------ |
| Older  | `base-macos-26.7.5-xcode-26.6`                        | `tessera-macos-26`    | Xcode 26.6 (`swiftlang-6.3.3`) |
| Newest | `base-macos-27.3.1-xcode-27.3`                        | `tessera-macos-27`    | Xcode 27.3 (`swiftlang-6.4.4`) |
| Linux  | none (`scripts/config/lima/tessera-linux-24.04.yaml`) | `tessera-linux-24.04` | swiftly, Swift 6.3.3           |
| Linux  | none (`scripts/config/lima/tessera-linux-26.04.yaml`) | `tessera-linux-26.04` | swiftly, Swift 6.4.4           |

A base is named only by its macOS version and Xcode, so any project on the Mac that builds the same base under the same `TART_HOME` shares it, and `vm:macos-clone` uses it when it exists. A base holds only the VM key of whoever built it, so `vm:macos-clone` boots each new clone once and authorizes Tessera's key with the vanilla image's password; if any step fails, it deletes the partial instance.

Environment variables override the names: `TESSERA_MACOS_BASE` (the base that `vm:macos-base` builds and `vm:macos-clone` copies), `TESSERA_MACOS_VM_NAME` (the instance `vm:macos-clone` creates), and `TESSERA_LINUX_VM_NAME` (the Lima instance, for example one per worktree).

## macOS bases

A base starts from a Cirrus Labs vanilla image, which has user `admin` with password `admin`, SSH on, and passwordless sudo, and gets Xcode installed by script:

```sh
mise run vm:macos-base 26 --xcode host     # macOS 26.7.5 with Xcode 26.6
mise run vm:macos-base 27 --xcode host     # macOS 27.3.1 with Xcode 27.3
```

The task clones `ghcr.io/cirruslabs/macos-tahoe-vanilla:26.6.2` (26) or `ghcr.io/cirruslabs/macos-golden-gate-vanilla:27.3` (27); the first pull is tens of GB. It grows the clone's disk to 70 GB (a point update does not fit the image's 50 GB), starts it headless, authorizes the VM key with the default password on first contact, updates macOS to the point release the version file names, installs mise, installs Xcode, selects it, accepts the license, runs `xcodebuild -runFirstLaunch`, and shuts the base down. If any step fails, the partial base is deleted; the pulled image stays in Tart's cache, so a retry starts quickly.

Xcode comes from one of two places:

- `--xcode host` (the default) copies this Mac's Xcode into the guest over a read-only Tart directory share: `/Applications/Xcode-26.6.0.app` or `/Applications/Xcode_26.6.app` for 26, `/Applications/Xcode-27.3.0.app` or `/Applications/Xcode_27.3.app` for 27. No Apple Account is involved. An Xcode that has been used can hold files its own builds left inside the bundle (`*.dependency-scan.dia` next to `SWBBuildService`), which its signature does not cover; the task removes them from the copy, because Gatekeeper would otherwise hold the first launch at a prompt nobody can answer in a headless guest. Any other signature difference stops the task.
- `--xcode xcodes` runs [`xcodes`](https://github.com/XcodesOrg/xcodes) in the guest to download Xcode from Apple. Apple only serves Xcode to a signed-in Apple Account, so the task runs interactively and `xcodes` asks for your Apple Account email, password, and two-factor code (or reads `XCODES_USERNAME` and `XCODES_PASSWORD` from the guest environment). The task signs `xcodes` out afterwards, so the base and its clones keep no credentials.

Either way the guest's Xcode is `/Applications/Xcode-<version>.0.app`, the name `mise.toml` looks for; a guest without the newest Xcode builds with its selected one.

The update is `softwareupdate` in the guest, which installs a point release of the image's macOS and never a new major version; it downloads the release, restarts the guest, and adds tens of minutes to the build. Apple offers only current releases, so when the one the file names is no longer offered, the task stops and prints what is.

A base and its instances keep the system and Xcode they were built with. After a version changes, build the new base, delete the old instance with `mise run vm:macos-delete <instance>`, and clone it again.

## Work instances

```sh
mise run vm:macos-clone 26                 # clone tessera-macos-26 from its base (stopped)
mise run vm:macos-start tessera-macos-26   # headless; waits for SSH
mise run vm:macos-push tessera-macos-26    # deliver the working tree to ~/tessera
mise run vm:macos-check tessera-macos-26   # run the check matrix in the guest
mise run vm:macos-ssh tessera-macos-26     # a shell; or append a command to run it
mise run vm:macos-stop tessera-macos-26
mise run vm:macos-delete tessera-macos-26  # bases are refused
```

`vm:macos-push`, `vm:macos-check`, and `vm:macos-ssh` start the instance when it is stopped and leave it running; stop it with `vm:macos-stop`.

`vm:macos-push` sends what `git ls-files --cached --others --exclude-standard` lists (tracked files plus untracked files that are not ignored) and extracts it into `~/tessera`, the guest's persistent checkout. That checkout is a Git repository whose index records the last delivery: the next push removes paths the host no longer has, and the repository's scripts that call `git rev-parse` work. Ignored paths such as `.build` and `node_modules` stay in the guest between pushes, so builds there are incremental. Edits made in the guest are overwritten by the next push. `vm:windows-push` works the same way for the Windows guest.

`vm:macos-check` runs, in the guest's checkout, `mise install`, `npm ci`, `swift --version`, then `mise run ci:check` (the full suite and the portable quality gate), `mise run docs:lint`, and `mise run core:examples`. Output streams to your terminal, and the task exits with the guest's status.

## One command per VM

Only one command at a time changes a VM or runs in it, whichever checkout it comes from. Each command takes an exclusive lock on the VM it acts on, a file named after the VM in `~/.local/share/vms` (for example `tessera-macos-27.lock`), and holds it until it ends. `vm:macos-base` locks the base it builds, and `vm:macos-clone` takes the base's lock while it copies it, so it never copies a base that is still being built. A command that finds the VM in use says which command holds it, from which checkout, and waits for it to finish. The lock goes away with its process however that ends, so there is nothing to clean up after a crash. `vm:status`, `vm:macos-names`, `vm:windows-ip`, and `vm:linux-ssh` take no lock, and `vm:macos-ssh` and `vm:windows-ssh` hold it only while they start the guest, so an open shell never holds up a check; a command run in such a shell is not protected from one.

The guest test tasks run `swift test` only. `tessera run Examples/Scenarios` runs on Linux and Windows in CI alone, so a golden that differs there shows first on the pull request.

## SSH

The tasks reach guests with a dedicated key, `~/.ssh/tessera-vm`, generated on first use; your own identity keys are never offered to a VM. Each Tessera instance has a host alias in a generated config, `~/.config/tessera/vm-ssh.config`, that resolves the VM's address with `tart ip`. Host keys are recorded per VM name in `~/.config/tessera/vm-known-hosts` and forgotten when an instance is cloned or deleted. Nothing edits `~/.ssh/config`; to use the aliases with plain `ssh` or `scp`, pass the config, or add an `Include` line for it to `~/.ssh/config` yourself:

```sh
ssh -F ~/.config/tessera/vm-ssh.config tessera-macos-26
```

The `admin` password stays `admin`, which is acceptable for a VM on the host's private NAT network and not for anything reachable from elsewhere.

## Extra root certificates

On a network whose proxy or gateway re-signs TLS traffic, guests reject every HTTPS download until they trust its root certificate. Set `TESSERA_VM_CA_CERTS` to a PEM file holding one or more root certificates and the tasks install them in each guest; unset, the tasks add none. Every `vm:` command reads the file first and stops with an error when it cannot be read or holds no `-----BEGIN CERTIFICATE-----` block. To get the PEM, export the root from Keychain Access, or print it with `security find-certificate -c <name> -p`, and export the variable from your shell profile rather than from a file in the repository.

| Guest   | When                                                         | Where the roots go                                                                                                                                                                                                                                |
| ------- | ------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| macOS   | `vm:macos-clone`, and `vm:macos-check` before it installs    | appended to `/etc/ssl/cert.pem` (the original kept as `/etc/ssl/cert.pem.system`), which `~/.zshenv` names in `SSL_CERT_FILE`, and written to `~/.config/tessera/ca-certs.pem`, which it names in `NODE_EXTRA_CA_CERTS` and `MISE_EXTRA_CA_CERTS` |
| Linux   | `vm:linux-start` and `vm:linux-test` when they create the VM | Lima's `caCerts`, which cloud-init adds to the system store before provisioning; `NODE_EXTRA_CA_CERTS` names the system bundle                                                                                                                    |
| Windows | `vm:windows-provision`                                       | the machine's Root store, before anything is downloaded; Git verifies with it (`http.sslBackend schannel`, revocation checked where a CRL is reachable)                                                                                           |

On macOS, curl, Git, Node (npm included), mise, and uv trust the roots. Apps that verify through Security.framework, such as Xcode and SwiftPM's binary downloads, trust a root only once it is marked trusted in the guest's keychain, and macOS only accepts that from a person at the guest's screen. Whether you need that step depends on which hosts the proxy re-signs: `swift build` downloads the GhosttyVTLibrary binary from GitHub's release storage through URLSession, so when `vm:macos-check` fails there with a certificate error, mark the root trusted. Stop the instance, start it with its window (`TART_HOME=~/.local/share/vms/tart tart run <name>`), open `~/.config/tessera/ca-certs.pem` in Keychain Access, and set each imported root to Always Trust. The instance keeps that setting until it is deleted.

While the variable is set, `vm:macos-check` reinstalls the file's roots on every run, so the macOS guest follows changes to the file. The Windows guest adds roots that are new in the file and keeps the ones removed from it. A Linux VM takes its roots when it is created. Unsetting the variable leaves installed roots in place: to remove them, delete the macOS instance and clone it again, recreate the Linux VM with `vm:linux-delete` and `vm:linux-start`, or delete them from the Windows guest's Trusted Root Certification Authorities (`certlm.msc`).

## Linux (Lima)

```sh
mise run vm:linux-start                    # create or start tessera-linux-26.04 for this checkout
mise run vm:linux-test                     # full Linux suite; stops the VM again if it started it
mise run vm:linux-test 24.04               # the same on the older set's Ubuntu and Swift
mise run vm:linux-test -- --filter PlatformHandlesTests
mise run vm:linux-ssh                      # a shell; or append a command to run it
mise run vm:linux-stop
mise run vm:linux-delete
```

There is one guest per supported Ubuntu, each with its set's Swift as the swiftly default. Every `vm:linux-*` task takes the Ubuntu release as its first argument and acts on the newest without one. `scripts/config/lima/tessera-linux.yaml` holds what the guests share, and `tessera-linux-<release>.yaml` beside it pins each one's cloud image by release and digest. `provision.sh` there installs the packages, Swift, and Zig; each start runs it, and it skips what is already there.

swiftly takes a checkout's pinned Swift over the guest's default, and the mounted checkout pins one the 24.04 guest does not have. In a shell there (`mise run vm:linux-ssh 24.04`), run `swiftly run +6.3.3 swift build`.

`linux:start`, `linux:test`, `linux:stop`, `linux:shell`, and `linux:delete` remain as aliases. The Linux VM mounts the host checkout instead of holding a copy: when it is stopped and mounts another checkout, `vm:linux-test` re-points it at the current one with `limactl edit`, which keeps its toolchains and caches; when it is running for another checkout, the task stops. The build itself stays on the guest's own disk, in one directory per checkout under `~/.cache/tessera-build/`, so nothing it writes crosses the mount (where the host's file indexing and security scanners would see every file); the host's `.build` is left alone, and `vm:linux-test` removes the directories of checkouts it has not built for two weeks. `TESSERA_LINUX_SWIFT_VERSION` picks the Swift release for one run ([Toolchains](../../CONTRIBUTING.md#toolchains)).

The tasks use neither an instance named `tessera-linux` nor anything in `~/.lima`; `limactl delete tessera-linux` under either `LIMA_HOME` frees its disk.

## Windows (UTM)

```sh
mise run vm:windows-push                   # deliver the working tree to the guest
mise run vm:windows-test                   # full Windows suite
mise run vm:windows-test -- --filter WindowsInputLoopTests
mise run vm:windows-stop --quit            # shut the guest down and quit UTM
```

The guest is a UTM VM named `tessera-windows-11` (or the one `tessera-*` bundle UTM has), with its bundle in UTM's documents folder and its snapshots under `~/.local/share/vms/utm/`. Creating it from an ISO or an existing bundle, provisioning it, snapshots, SSH, and troubleshooting are in [Windows VM with UTM](windows-vm.md).
