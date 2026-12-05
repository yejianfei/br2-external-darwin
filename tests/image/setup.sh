# SPDX-License-Identifier: GPL-2.0-or-later
# shellcheck shell=bash
#
# Builds $T_DEFCONFIG once, in $T_WORK/image-<defconfig>. The tests read the
# images it produces.
#
#   T_DEFCONFIG  defconfig to build, e.g. orangepi_pc_defconfig (required)
#   T_EXTERNAL   extra br2-external trees for that defconfig (optional)

: "${T_DEFCONFIG:?set T_DEFCONFIG, e.g. orangepi_pc_defconfig}"
T_IMAGE_OUT=$T_WORK/image-$T_DEFCONFIG

t_layer_setup() {
	"$T_BR_MAKE" -s -C "$T_BUILDROOT" O="$T_IMAGE_OUT" \
		${T_EXTERNAL:+BR2_EXTERNAL="$T_EXTERNAL"} "$T_DEFCONFIG" &&
		"$T_BR_MAKE" -C "$T_BUILDROOT" O="$T_IMAGE_OUT"
}
