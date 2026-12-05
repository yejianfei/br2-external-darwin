# SPDX-License-Identifier: GPL-2.0-or-later
# shellcheck shell=bash
#
# libfakeroot must survive SIP. Every test runs a script under fakeroot the
# way fs/common.mk does: an outer "#!/bin/sh" script, started with
# "fakeroot -- script", that calls the script under test. The outer script
# then archives the tree with GNU tar, and the test reads the archive from
# outside fakeroot.

# PATH as Buildroot sets it for fakeroot (BR_PATH)
fakeroot_path() {
	echo "$T_FAKEROOT_OUT/host/bin:$T_FAKEROOT_OUT/host/sbin:$(t_brew_path):/usr/bin:/bin:/usr/sbin:/sbin"
}

# Runs the executable $1 under fakeroot with the tree $T_TMP/root as its
# argument, then prints the archive listing (numeric owners)
run_in_fakeroot() {
	mkdir -p "$T_TMP/root"
	: >"$T_TMP/root/f"
	cat >"$T_TMP/outer.sh" <<-EOF
		#!/bin/sh
		set -e
		$1 $T_TMP/root
		tar -C $T_TMP/root -cf $T_TMP/root.tar .
	EOF
	chmod +x "$T_TMP/outer.sh"
	PATH=$(fakeroot_path) FAKEROOTDONTTRYCHOWN=1 \
		"$T_FAKEROOT_OUT/host/bin/fakeroot" -- "$T_TMP/outer.sh"
	PATH=$(t_brew_path):$PATH tar -tvf "$T_TMP/root.tar" --numeric-owner
}

# Writes an executable script $1 with shebang line $2 (empty for none) that
# runs the remaining arguments as its body
write_script() {
	local file=$1 shebang=$2
	shift 2
	{
		[ -z "$shebang" ] || echo "$shebang"
		echo 'set -e'
		# shellcheck disable=SC2016 # expands in the generated script
		echo 'cd "$1"'
		printf '%s\n' "$@"
	} >"$file"
	chmod +x "$file"
}

assert_owner_1000() {
	assert_contains "$(grep ' \./f$' <<<"$1")" "1000/1000" "owner of f"
}

test_sh_script_keeps_preload() {
	write_script "$T_TMP/s" '#!/bin/sh' 'chown 1000:1000 f'
	assert_owner_1000 "$(run_in_fakeroot "$T_TMP/s")"
}

test_env_bash_script_keeps_preload() {
	write_script "$T_TMP/s" '#!/usr/bin/env bash' 'chown 1000:1000 f'
	assert_owner_1000 "$(run_in_fakeroot "$T_TMP/s")"
}

test_script_without_shebang_keeps_preload() {
	write_script "$T_TMP/s" '' 'chown 1000:1000 f'
	assert_owner_1000 "$(run_in_fakeroot "$T_TMP/s")"
}

test_nested_sh_script_keeps_preload() {
	write_script "$T_TMP/inner" '#!/bin/sh' 'chown 1000:1000 f'
	write_script "$T_TMP/s" '#!/bin/sh' "$T_TMP/inner \"\$1\""
	assert_owner_1000 "$(run_in_fakeroot "$T_TMP/s")"
}

test_absolute_sip_program_keeps_preload() {
	write_script "$T_TMP/s" '#!/bin/sh' '/usr/sbin/chown 1000:1000 f'
	assert_owner_1000 "$(run_in_fakeroot "$T_TMP/s")"
}

test_mknod_is_recorded() {
	write_script "$T_TMP/s" '#!/bin/sh' 'mknod d c 5 1'
	local listing
	listing=$(run_in_fakeroot "$T_TMP/s")
	assert_contains "$(grep ' \./d$' <<<"$listing")" "crw" "type of d"
	assert_contains "$(grep ' \./d$' <<<"$listing")" " 5,1 " "device numbers of d"
}

test_posix_spawn_keeps_preload() {
	cat >"$T_TMP/spawn.c" <<-'EOF'
		#include <spawn.h>
		#include <sys/wait.h>
		#include <unistd.h>
		extern char **environ;
		int main(int argc, char **argv)
		{
			char *args[] = { "sh", "-c", "chown 1000:1000 f", NULL };
			pid_t pid;
			int status;
			if (chdir(argv[1]) || posix_spawn(&pid, "/bin/sh", NULL, NULL, args, environ))
				return 1;
			return waitpid(pid, &status, 0) < 0 || !WIFEXITED(status) || WEXITSTATUS(status);
		}
	EOF
	/usr/bin/clang -o "$T_TMP/spawn" "$T_TMP/spawn.c"
	assert_owner_1000 "$(run_in_fakeroot "$T_TMP/spawn")"
}

test_lost_preload_fails_loudly() {
	mkdir -p "$T_TMP/root"
	: >"$T_TMP/root/f"
	printf '#!/bin/sh\nset -e\nchown 0:0 %s/root/f\n' "$T_TMP" >"$T_TMP/outer.sh"
	chmod +x "$T_TMP/outer.sh"
	# How it fails depends on SIP: chown without fakeroot, or dyld refusing
	# the arm64 preload in the arm64e /bin/sh. Failing is what counts.
	PATH=/usr/bin:/bin:/usr/sbin:/sbin FAKEROOTDONTTRYCHOWN=1 assert_fails \
		"$T_FAKEROOT_OUT/host/bin/fakeroot" -- "$T_TMP/outer.sh"
}
