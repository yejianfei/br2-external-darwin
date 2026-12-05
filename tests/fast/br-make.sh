# SPDX-License-Identifier: GPL-2.0-or-later
# shellcheck shell=bash
# br-make: host checks and BR2_EXTERNAL handling. No package gets built.

T_DEFCONFIG=orangepi_pc_defconfig

# The BR2_EXTERNAL list recorded in an output directory
br2_external_of() {
	sed -n 's/^BR2_EXTERNAL ?= *//p' "$1/.br2-external.mk"
}

# A Homebrew prefix with every formula br-make needs, minus the ones given
fake_brew_prefix() {
	local brew f
	brew=$(brew --prefix)
	mkdir -p "$T_TMP/brew/bin"
	for f in coreutils gnu-sed gawk gnu-tar findutils grep make gpatch; do
		case " $* " in *" $f "*) continue ;; esac
		mkdir -p "$T_TMP/brew/opt/$f/libexec"
		ln -s "$brew/opt/$f/libexec/gnubin" "$T_TMP/brew/opt/$f/libexec/gnubin"
	done
	for f in bash lzip rsync flock; do
		case " $* " in *" $f "*) continue ;; esac
		ln -s "$brew/bin/$f" "$T_TMP/brew/bin/$f"
	done
	echo "$T_TMP/brew"
}

test_missing_formula_is_reported() {
	local prefix
	prefix=$(fake_brew_prefix gnu-sed)
	BR_DARWIN_BREW_PREFIX=$prefix assert_fails \
		"$T_BR_MAKE" -C "$T_BUILDROOT" O="$T_TMP/out" $T_DEFCONFIG
	assert_contains "$(cat "$T_TMP/fails.log")" "brew install gnu-sed" "error message"
	[ ! -e "$T_TMP/out" ] || t_fail "make ran despite the missing formula"
}

test_no_homebrew_is_reported() {
	assert_fails env -u BR_DARWIN_BREW_PREFIX PATH=/usr/bin:/bin \
		"$T_BR_MAKE" -C "$T_BUILDROOT" O="$T_TMP/out" $T_DEFCONFIG
	assert_contains "$(cat "$T_TMP/fails.log")" "Homebrew not found" "error message"
}

test_tree_is_added_when_br2_external_is_absent() {
	"$T_BR_MAKE" -s -C "$T_BUILDROOT" O="$T_TMP/out" $T_DEFCONFIG
	assert_eq "$T_ROOT" "$(br2_external_of "$T_TMP/out")" "BR2_EXTERNAL"
}

test_tree_is_appended_to_user_trees() {
	t_make_external "$T_TMP/user" T_USER
	"$T_BR_MAKE" -s -C "$T_BUILDROOT" O="$T_TMP/out" BR2_EXTERNAL="$T_TMP/user" $T_DEFCONFIG
	assert_eq "$T_TMP/user $T_ROOT" "$(br2_external_of "$T_TMP/out")" "BR2_EXTERNAL"
}

test_stored_trees_are_kept() {
	t_make_external "$T_TMP/user" T_USER
	"$T_BR_MAKE" -s -C "$T_BUILDROOT" O="$T_TMP/out" BR2_EXTERNAL="$T_TMP/user" $T_DEFCONFIG
	assert_eq "T_USER DARWIN" "$(t_printvar "$T_TMP/out" BR2_EXTERNAL_NAMES)" "BR2_EXTERNAL_NAMES"
}

test_tree_is_not_duplicated() {
	t_make_external "$T_TMP/user" T_USER
	ln -s "$T_ROOT" "$T_TMP/darwin-link"
	"$T_BR_MAKE" -s -C "$T_BUILDROOT" O="$T_TMP/out" \
		BR2_EXTERNAL="$T_TMP/user $T_TMP/darwin-link" $T_DEFCONFIG
	assert_eq "T_USER DARWIN" "$(t_printvar "$T_TMP/out" BR2_EXTERNAL_NAMES)" "BR2_EXTERNAL_NAMES"
}

test_output_dir_wrapper_is_followed() {
	t_make_external "$T_TMP/user" T_USER
	"$T_BR_MAKE" -s -C "$T_BUILDROOT" O="$T_TMP/out" BR2_EXTERNAL="$T_TMP/user" $T_DEFCONFIG
	local names
	names=$(cd "$T_TMP/out" && "$T_BR_MAKE" -s printvars VARS=BR2_EXTERNAL_NAMES |
		sed -n 's/^BR2_EXTERNAL_NAMES=//p')
	assert_eq "T_USER DARWIN" "$names" "BR2_EXTERNAL_NAMES"
}
