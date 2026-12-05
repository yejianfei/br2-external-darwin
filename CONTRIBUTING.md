# Contributing

## Ground rules

This tree fixes what breaks on macOS and nothing else. A problem that shows up on a Linux host too, typically two package versions that don't get along, isn't fixed here: pick versions that work, as you would on Linux.

Buildroot itself is never modified. Everything goes through the br2-external mechanisms:

- `darwin/darwin.mk` runs after every package is parsed, so it can change anything expanded when the build steps run: `<PKG>_CONF_OPTS`, `<PKG>_CONF_ENV`, `<PKG>_MAKE_OPTS`, `<PKG>_*_CMDS`, hooks. It can't change dependencies, they're part of the rules by then.
- `darwin/versions/<release>.mk` holds what's specific to one Buildroot release. When a variable is redefined there, start from that release's own text and only drop what can't build on macOS.
- `patches/<package>/[<version>/]` holds host package patches, picked up through `BR2_GLOBAL_PATCH_DIR`. A `<version>` directory, when present, replaces the package directory for that version, so it needs the whole series.

## Patches

- C changes go under `#ifdef __APPLE__`: Buildroot applies a package's patches to its target build too.
- Format them like Buildroot's: `From:`, `Subject:`, a description of the problem and the fix, `Signed-off-by:` and `Upstream:` (the upstream fix when there is one, else `N/A, macOS host support only`).
- `utils/check-package -b` from Buildroot must pass on the patches. The `.mk` files aren't checked: its rules are for package files, and these override other packages' variables on purpose.

## Tests

The tests are plain Bash, in three layers, all run on macOS:

| Layer | What it does |
|---|---|
| `fast` | `br-make` and `darwin.mk` checks, no package built |
| `fakeroot` | Builds host-fakeroot and runs scripts under it |
| `image` | Full build of `$T_DEFCONFIG`, then checks the images |

```sh
br=$(tests/fetch-buildroot.sh 2026.08.2 /Volumes/Work)   # on the case-sensitive volume
export T_BUILDROOT=$br T_WORK=/Volumes/Work/tests BR2_DL_DIR=/Volumes/Work/dl
tests/run.sh fast
tests/run.sh fakeroot
T_DEFCONFIG=orangepi_pc_defconfig T_TARBALL=/Volumes/Work/buildroot-2026.08.2.tar.gz tests/run.sh image
```

Every `test_*` function checks one behavior, runs in its own scratch directory and doesn't depend on the others. No mocks: real Buildroot releases, real builds.

`shellcheck -x` must pass on `br-make`, the scripts under `darwin/` and the tests.

## Supporting a new Buildroot release

1. Fetch it with `tests/fetch-buildroot.sh` and add it to `BR_DARWIN_VERSIONS` in `darwin/darwin.mk`.
2. Copy the closest `darwin/versions/<release>.mk` and check every redefinition against the new release's text.
3. Check the versions of the patched host packages. Add a `patches/<package>/<version>/` directory for each new version that still needs its patches, drop the patches upstream has taken.
4. Run all four test layers. The `image` layer is a full build; fix what breaks in `darwin/` or `patches/`.
5. Add the release to the matrices in `.github/workflows/` and to the README.

## Releases

1. Update `CHANGELOG.md` and push `main`. Wait for the `ci` workflow to pass.
2. Tag and push: `git tag -a vX.Y.Z -m vX.Y.Z && git push origin vX.Y.Z`.
3. The tag starts the `build` workflow: a full build of every supported release on a macOS runner. Once it's green, create the GitHub release from the tag with that version's `CHANGELOG.md` section.
