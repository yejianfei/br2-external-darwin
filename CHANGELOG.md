# Changelog

## 0.1.0

First release.

- Native Buildroot builds on Apple Silicon macOS, as a br2-external tree with a `br-make` wrapper. Buildroot itself is not modified.
- Supports Buildroot 2025.02.3, 2025.02.20, 2026.02.3 and 2026.08.2. Other releases are refused.
- fakeroot keeps its preload across programs protected by System Integrity Protection, including the interpreters of `#!/bin/sh` scripts, so post-fakeroot scripts and everything they start run under fakeroot.
- Works next to other br2-external trees.
