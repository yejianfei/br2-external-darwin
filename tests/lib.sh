# SPDX-License-Identifier: GPL-2.0-or-later
# shellcheck shell=bash
#
# Test helpers, sourced by tests/run.sh. Each test_* function checks one
# behavior and runs in its own subshell with errexit on, so any failing
# command fails the test.

# Repository root, Buildroot tree under test, and scratch space
T_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
: "${T_BUILDROOT:?set T_BUILDROOT to a pristine Buildroot source tree}"
T_BUILDROOT=$(cd "$T_BUILDROOT" && pwd -P)
T_WORK=${T_WORK:-$T_ROOT/tmp/tests}
mkdir -p "$T_WORK"
T_WORK=$(cd "$T_WORK" && pwd -P)
T_BR_MAKE=$T_ROOT/br-make

# Exit status that marks a test as skipped
T_SKIP=77

t_fail() {
	echo "    $*" >&2
	return 1
}

t_skip() {
	echo "    skipped: $*" >&2
	exit "$T_SKIP"
}

assert_eq() {
	[ "$1" = "$2" ] && return 0
	t_fail "$3: expected [$1], got [$2]"
}

assert_contains() {
	case "$1" in
	*"$2"*) return 0 ;;
	esac
	t_fail "$3: [$2] not found in [$1]"
}

assert_not_contains() {
	case "$1" in
	*"$2"*) t_fail "$3: [$2] found in [$1]" ;;
	esac
	return 0
}

# Runs "$@", passes when it fails. Its output goes to $T_TMP/fails.log.
assert_fails() {
	if "$@" >"$T_TMP/fails.log" 2>&1; then
		t_fail "expected a failure: $*"
		return 1
	fi
}

# Prints the value of one Buildroot variable: t_printvar <O dir> <var> [make args...]
t_printvar() {
	local out=$1 var=$2
	shift 2
	"$T_BR_MAKE" -s -C "$T_BUILDROOT" O="$out" "$@" printvars VARS="$var" |
		sed -n "s|^$var=||p"
}

# The PATH br-make sets up, for running host tools by hand
t_brew_path() {
	local brew f path=""
	brew=${BR_DARWIN_BREW_PREFIX:-$(brew --prefix)}
	for f in coreutils gnu-sed gawk gnu-tar findutils grep make gpatch; do
		path="$path${path:+:}$brew/opt/$f/libexec/gnubin"
	done
	echo "$path:$brew/bin"
}

# Creates a minimal br2-external tree named $2 in directory $1
t_make_external() {
	mkdir -p "$1/configs" "$1/patches"
	printf 'name: %s\n' "$2" >"$1/external.desc"
	: >"$1/Config.in"
	: >"$1/external.mk"
}
