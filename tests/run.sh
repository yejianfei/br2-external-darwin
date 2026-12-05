#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Runs one test layer: tests/run.sh <fast|fakeroot|image> [files...]
#
# Environment:
#   T_BUILDROOT  pristine Buildroot source tree (required)
#   T_WORK       scratch directory, default tmp/tests in the repository
#   BR2_DL_DIR   download directory shared by all builds (optional)
#
# A layer may have a setup.sh defining t_layer_setup, run once before its
# tests (e.g. to build host-fakeroot). Every other *.sh file holds test_*
# functions, each run in its own subshell and scratch directory ($T_TMP).
set -uo pipefail

layer=${1:?usage: tests/run.sh <fast|fakeroot|image> [files...]}
shift
# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

layer_dir=$T_ROOT/tests/$layer
[ -d "$layer_dir" ] || { echo "no such layer: $layer" >&2; exit 2; }

files=("$@")
if [ ${#files[@]} -eq 0 ]; then
	for f in "$layer_dir"/*.sh; do
		[ "$(basename "$f")" = setup.sh ] || files+=("$f")
	done
fi

if [ -f "$layer_dir/setup.sh" ]; then
	# shellcheck source=/dev/null
	. "$layer_dir/setup.sh"
	echo "== $layer: setup"
	if ! t_layer_setup; then
		echo "FAIL setup, see above" >&2
		exit 1
	fi
fi

pass=0 fail=0 skip=0
for f in "${files[@]}"; do
	# shellcheck source=/dev/null
	. "$f"
	while read -r fn; do
		T_TMP=$(mktemp -d "$T_WORK/t.XXXXXX")
		export T_TMP
		( set -e; cd "$T_TMP"; "$fn" ) </dev/null >"$T_TMP.log" 2>&1
		rc=$?
		if [ $rc -eq 0 ]; then
			echo "PASS $fn"
			pass=$((pass + 1))
		elif [ $rc -eq "$T_SKIP" ]; then
			echo "SKIP $fn: $(tail -1 "$T_TMP.log")"
			skip=$((skip + 1))
		else
			echo "FAIL $fn"
			sed 's/^/    | /' "$T_TMP.log" | tail -30
			fail=$((fail + 1))
		fi
		rm -rf "$T_TMP" "$T_TMP.log"
	done < <(sed -n 's/^\(test_[a-z0-9_]*\)().*/\1/p' "$f")
done

echo "== $layer: $pass passed, $fail failed, $skip skipped"
[ $fail -eq 0 ]
