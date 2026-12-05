# SPDX-License-Identifier: GPL-2.0-or-later
# shellcheck shell=bash
# darwin/darwin.mk: environment checks and variable overrides. No package
# gets built.

T_DEFCONFIG=orangepi_pc_defconfig

configure() {
	"$T_BR_MAKE" -s -C "$T_BUILDROOT" O="$T_TMP/out" $T_DEFCONFIG
}

test_plain_make_is_rejected() {
	configure
	local brew
	brew=$(brew --prefix)
	assert_fails env -u BR_DARWIN_ENV PATH="$(t_brew_path):$PATH" \
		"$brew/opt/make/libexec/gnubin/make" -C "$T_BUILDROOT" O="$T_TMP/out" \
		SHELL="$brew/bin/bash" printvars VARS=HOSTCC
	assert_contains "$(cat "$T_TMP/fails.log")" "run make through" "error message"
}

test_unsupported_version_is_rejected() {
	configure
	assert_fails "$T_BR_MAKE" -C "$T_BUILDROOT" O="$T_TMP/out" \
		BR2_VERSION=2024.02.1 printvars VARS=HOSTCC
	assert_contains "$(cat "$T_TMP/fails.log")" \
		"2025.02.3 2025.02.20 2026.02.3 2026.08.2" "error message"
}

test_case_insensitive_output_is_rejected() {
	hdiutil create -quiet -size 64m -fs APFS -volname br-ci "$T_TMP/ci.dmg"
	hdiutil attach -quiet -nobrowse -mountpoint "$T_TMP/ci" "$T_TMP/ci.dmg"
	trap 'hdiutil detach -quiet "$T_TMP/ci"' EXIT
	"$T_BR_MAKE" -s -C "$T_BUILDROOT" O="$T_TMP/ci/out" $T_DEFCONFIG
	assert_fails "$T_BR_MAKE" -C "$T_BUILDROOT" O="$T_TMP/ci/out" printvars VARS=HOSTCC
	assert_contains "$(cat "$T_TMP/fails.log")" "$T_TMP/ci/out" "error message"
	assert_contains "$(cat "$T_TMP/fails.log")" "case-insensitive" "error message"
}

test_per_package_directories_are_rejected() {
	configure
	echo BR2_PER_PACKAGE_DIRECTORIES=y >>"$T_TMP/out/.config"
	assert_fails "$T_BR_MAKE" -C "$T_BUILDROOT" O="$T_TMP/out" printvars VARS=HOSTCC
	assert_contains "$(cat "$T_TMP/fails.log")" "BR2_PER_PACKAGE_DIRECTORIES" "error message"
}

test_no_bin_true_left() {
	configure
	"$T_BR_MAKE" -s -C "$T_BUILDROOT" O="$T_TMP/out" printvars VARS=% RAW_VARS=YES \
		>"$T_TMP/vars"
	# Sanity check: the dump covers the packages that use /bin/true upstream
	assert_contains "$(grep '^CRYPTOPP_INSTALL_STAGING_CMDS=' -A3 "$T_TMP/vars")" \
		"LDCONFIG=/usr/bin/true" "cryptopp"
	if grep -nE '(^|[^r])/bin/true|/usr/usr/bin/true' "$T_TMP/vars"; then
		t_fail "/bin/true left in the variables above"
	fi
}

test_user_patch_dir_is_kept() {
	t_make_external "$T_TMP/user" T_USER
	{
		cat "$T_BUILDROOT/configs/$T_DEFCONFIG"
		# shellcheck disable=SC2016 # a make variable, for Buildroot to expand
		echo 'BR2_GLOBAL_PATCH_DIR="$(BR2_EXTERNAL_T_USER_PATH)/patches"'
	} >"$T_TMP/user/configs/t_user_defconfig"
	"$T_BR_MAKE" -s -C "$T_BUILDROOT" O="$T_TMP/out" BR2_EXTERNAL="$T_TMP/user" t_user_defconfig
	assert_eq "\"$T_TMP/user/patches $T_ROOT/patches\"" \
		"$(t_printvar "$T_TMP/out" BR2_GLOBAL_PATCH_DIR)" "BR2_GLOBAL_PATCH_DIR"
}

test_dependency_check_accepts_apple_clang() {
	configure
	"$T_BR_MAKE" -C "$T_BUILDROOT" O="$T_TMP/out" dependencies
}

test_dependency_shim_stays_private() {
	configure
	local cc
	cc=$(t_printvar "$T_TMP/out" HOSTCC_NOCCACHE)
	assert_not_contains "$cc" "darwin/dependencies" "HOSTCC_NOCCACHE"
}

test_hostcpp_points_to_wrapper() {
	configure
	assert_eq "$T_ROOT/darwin/cpp" "$(t_printvar "$T_TMP/out" HOSTCPP)" "HOSTCPP"
}
