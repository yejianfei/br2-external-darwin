# br2-external-darwin

Build [Buildroot](https://buildroot.org) natively on Apple Silicon Macs. No VM, no container, no patched Buildroot: this is a regular [br2-external tree](https://buildroot.org/downloads/manual/manual.html#outside-br-custom) that you add next to your own, plus a small `br-make` wrapper that runs make in the right environment.

```sh
tar xf buildroot-2026.08.2.tar.gz
br2-external-darwin/br-make -C buildroot-2026.08.2 orangepi_pc_defconfig
br2-external-darwin/br-make -C buildroot-2026.08.2
```

## Supported versions

| Buildroot | Status |
|---|---|
| 2025.02.3, 2025.02.20, 2026.02.3, 2026.08.2 | Full builds tested on macOS 15, Apple Silicon |
| Anything else | Refused before the build starts |

Each release is tested with a full build of `orangepi_pc_defconfig` (internal glibc toolchain, Linux, U-Boot, ext4, genimage). Supporting a new Buildroot release means testing it the same way, see [CONTRIBUTING.md](CONTRIBUTING.md).

## Setting up the Mac

1. A case-sensitive volume. Buildroot, its output directory and its download directory must all live on one. Add an "APFS (Case-sensitive)" volume to the container of your system disk. It shares the free space with the other volumes and mounts at `/Volumes/Work`, now and after every restart:

   ```sh
   diskutil info / | grep 'APFS Container'   # disk3 on most Macs
   diskutil apfs addVolume disk3 APFSX Work
   ```

   Disk Utility can do the same: Add APFS Volume, format "APFS (Case-sensitive)".
2. The Xcode Command Line Tools:

   ```sh
   xcode-select --install
   ```

3. A few [Homebrew](https://brew.sh) packages:

   ```sh
   brew install coreutils gnu-sed gawk gnu-tar findutils grep make gpatch bash lzip rsync flock wget gnutls
   ```

   No need to change your `PATH`, `br-make` sets it up for the build. It also stops with the `brew install` line to run if something is missing.

## Usage

Run `br-make` wherever you would run `make`, with the same arguments. It adds this tree to `BR2_EXTERNAL` when it isn't there yet, including on later runs that don't name any tree.

With your own br2-external tree:

```sh
br2-external-darwin/br-make -C buildroot BR2_EXTERNAL=/path/to/my-tree my_board_defconfig
br2-external-darwin/br-make -C buildroot
```

Out-of-tree builds work as usual, and so does running `br-make` from the output directory:

```sh
br2-external-darwin/br-make -C buildroot O=/Volumes/Work/out my_board_defconfig
cd /Volumes/Work/out && /path/to/br2-external-darwin/br-make linux-rebuild all
```

### Referring to your own tree's files

With several br2-external trees, `${BR2_EXTERNAL}` holds all of their paths, so a defconfig that uses it to find its own files breaks. Use the variable named after your tree instead, as the Buildroot manual recommends:

```
# Breaks with more than one tree
BR2_GLOBAL_PATCH_DIR="${BR2_EXTERNAL}/board/acme/patches"
# Works
BR2_GLOBAL_PATCH_DIR="$(BR2_EXTERNAL_ACME_PATH)/board/acme/patches"
```

`ACME` is the `name:` in your tree's `external.desc`. Your own `BR2_GLOBAL_PATCH_DIR` is kept: this tree appends its patch directory after it.

## How it works

- `br-make` checks Homebrew, puts the GNU tools first in `PATH` and runs Homebrew's GNU make with Homebrew's bash as `SHELL`. macOS ships make 3.81, whose `$(shell ...)` ignores the exported `PATH`, and a `/bin/sh` that Buildroot would pick as its shell. Both bite before Buildroot loads any br2-external tree.
- [`darwin/darwin.mk`](darwin/darwin.mk), included from `external.mk` after Buildroot has parsed every package, adjusts what runs on the host: configure options, build commands, the compiler flags of the kernel and U-Boot host tools, a few glibc compatibility headers. Everything specific to one Buildroot release is in [`darwin/versions/`](darwin/versions).
- [`patches/`](patches) holds host package patches, picked up through `BR2_GLOBAL_PATCH_DIR` and sorted by package version. They only touch code under `__APPLE__`, since Buildroot applies them to the target package of the same name too.
- System Integrity Protection strips `DYLD_*` variables from anything started from `/bin`, `/usr/bin` and friends, which would silently drop fakeroot's preload. A fakeroot patch runs those programs, and the interpreters of scripts like `#!/bin/sh`, from their `PATH` counterparts outside the protected directories instead. Post-fakeroot scripts, and anything they start, run under fakeroot as on Linux.

## Known limitations

- `BR2_PER_PACKAGE_DIRECTORIES` isn't supported and is refused.
- Host programs Buildroot builds for Linux hosts only are left out: uClibc's host `ldd` and `ldconfig`, and U-Boot's `fw_printenv`/`fw_setenv`. U-Boot 2021.07 (Buildroot 2025.02.x) also has no `mkeficapsule`.
- Packages that need `mount` or `chroot` on the host don't work.
- Under fakeroot, programs called by absolute path from `/bin` or `/usr/bin` run as the GNU version from `PATH`, the way they would on Linux.

## License

GPL-2.0-or-later, like Buildroot, see [COPYING](COPYING). The patches in `patches/` are covered by the license of the software they apply to. `darwin/include/elf.h` comes from the GNU C Library and is LGPL-2.1-or-later.
