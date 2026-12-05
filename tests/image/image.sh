# SPDX-License-Identifier: GPL-2.0-or-later
# shellcheck shell=bash
#
# Checks the images of a full build (setup.sh). The root filesystem is read
# with the debugfs Buildroot built, no mounting needed.

IMAGES=$T_IMAGE_OUT/images

debugfs_cmd() {
	"$T_IMAGE_OUT/host/sbin/debugfs" -R "$1" "$IMAGES/rootfs.ext2" 2>/dev/null
}

# "uid gid" of a path in the root filesystem
owner_of() {
	debugfs_cmd "stat $1" | sed -n 's/.*User: *\([0-9]*\) *Group: *\([0-9]*\).*/\1 \2/p'
}

test_image_has_linux_partition() {
	local img=$IMAGES/sdcard.img type lba
	# MBR signature, then the type of partition 1 (offset 446 + 4)
	assert_eq "55aa" "$(od -An -tx1 -j510 -N2 "$img" | tr -d ' \n')" "MBR signature"
	type=$(od -An -tx1 -j450 -N1 "$img" | tr -d ' \n')
	if [ "$type" != ee ]; then
		assert_eq "83" "$type" "partition 1 type"
		return
	fi
	# Protective MBR: GPT header in LBA 1. The entries sit wherever the
	# header says (genimage's gpt-location), the LBA is at offset 72.
	assert_eq "EFI PART" "$(dd if="$img" bs=1 skip=512 count=8 2>/dev/null)" "GPT signature"
	lba=$(od -An -tu4 -j584 -N4 "$img" | tr -d ' \n')
	# Linux filesystem type GUID 0FC63DAF-8483-4772-8E79-3D69D8477DE4, as stored
	assert_eq "af3dc60f838472478e793d69d8477de4" \
		"$(od -An -tx1 -j$((lba * 512)) -N16 "$img" | tr -d ' \n')" "partition 1 type GUID"
}

test_spl_is_at_8k() {
	dd if="$IMAGES/sdcard.img" of="$T_TMP/spl" bs=1024 skip=8 count=4 2>/dev/null
	dd if="$IMAGES/u-boot-sunxi-with-spl.bin" of="$T_TMP/spl.ref" bs=1024 count=4 2>/dev/null
	cmp "$T_TMP/spl" "$T_TMP/spl.ref"
}

test_rootfs_is_owned_by_root() {
	local p
	for p in / /bin/busybox /etc; do
		assert_eq "0 0" "$(owner_of "$p")" "owner of $p"
	done
}

test_shadow_is_private() {
	assert_contains "$(debugfs_cmd "stat /etc/shadow")" "Mode:  0600" "mode of /etc/shadow"
}

test_post_fakeroot_sh_script_applies() {
	cat >"$T_TMP/post-fakeroot.sh" <<-'EOF'
		#!/bin/sh
		set -e
		mkdir -p "$1/home/t"
		chown 1000:1000 "$1/home/t"
		mknod "$1/dev/ttest" c 5 1
	EOF
	chmod +x "$T_TMP/post-fakeroot.sh"
	# Put the regular image back whatever happens
	trap '"$T_BR_MAKE" -s -C "$T_BUILDROOT" O="$T_IMAGE_OUT" >/dev/null' EXIT
	"$T_BR_MAKE" -s -C "$T_BUILDROOT" O="$T_IMAGE_OUT" \
		BR2_ROOTFS_POST_FAKEROOT_SCRIPT="$T_TMP/post-fakeroot.sh" rootfs-ext2
	assert_eq "1000 1000" "$(owner_of /home/t)" "owner of /home/t"
	assert_contains "$(debugfs_cmd "stat /dev/ttest")" "Type: character" "type of /dev/ttest"
	assert_contains "$(debugfs_cmd "stat /dev/ttest")" "Device major/minor number: 05:01" "device numbers"
}

test_tree_left_buildroot_untouched() {
	[ -n "${T_TARBALL:-}" ] || t_skip "T_TARBALL (the release tarball) not set"
	mkdir "$T_TMP/pristine"
	tar -xzf "$T_TARBALL" -C "$T_TMP/pristine" --strip-components=1
	# __pycache__ comes from Buildroot running its own Python scripts
	diff -r -x __pycache__ "$T_TMP/pristine" "$T_BUILDROOT"
}

test_voice_root_password_is_sha256() {
	[ "$T_DEFCONFIG" = dofunc_voice_box_t113s_defconfig ] || t_skip "voice-box only"
	# shellcheck disable=SC2016 # literal: the sha-256 crypt prefix
	assert_contains "$(debugfs_cmd "cat /etc/shadow" | grep '^root:')" 'root:$5$' "root hash"
}
