# SPDX-License-Identifier: GPL-2.0-or-later
# shellcheck shell=bash
# Builds host-fakeroot once, in $T_WORK/fakeroot. The tests only run it.

T_FAKEROOT_OUT=$T_WORK/fakeroot

t_layer_setup() {
	"$T_BR_MAKE" -s -C "$T_BUILDROOT" O="$T_FAKEROOT_OUT" orangepi_pc_defconfig &&
		"$T_BR_MAKE" -C "$T_BUILDROOT" O="$T_FAKEROOT_OUT" host-fakeroot
}
