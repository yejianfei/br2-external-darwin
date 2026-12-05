#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Usage: check-case-sensitive.sh <dir>...
#
# Prints one line per directory that sits on a case-insensitive filesystem,
# nothing when they're all fine. Called from darwin.mk while parsing, which
# turns any output into an error.

for dir in "$@"; do
	mkdir -p "$dir" 2>/dev/null || continue
	probe=$(mktemp "$dir/.br-case-check.XXXXXX" 2>/dev/null) || continue
	if [ -e "$dir/.BR-CASE-CHECK.${probe##*.}" ]; then
		echo "'$dir' is on a case-insensitive filesystem. Buildroot needs a case-sensitive one on macOS, e.g. an 'APFS (Case-sensitive)' volume created with Disk Utility."
	fi
	rm -f "$probe"
done
