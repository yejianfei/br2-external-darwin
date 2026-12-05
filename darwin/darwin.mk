# SPDX-License-Identifier: GPL-2.0-or-later
#
# Native builds on macOS. Included from external.mk, after Buildroot has
# parsed every package, so only variables expanded when the build steps run
# can be changed here. Dependencies are already set in stone by then.

BR_DARWIN_DIR = $(BR2_EXTERNAL_DARWIN_PATH)/darwin
BR_DARWIN_VERSIONS = 2025.02.3 2025.02.20 2026.02.3 2026.08.2

################################################################################
# Environment checks
################################################################################

ifneq ($(BR_DARWIN_ENV),y)
$(error On macOS, run make through $(BR2_EXTERNAL_DARWIN_PATH)/br-make)
endif

ifeq ($(filter $(BR2_VERSION),$(BR_DARWIN_VERSIONS)),)
$(error Buildroot $(BR2_VERSION) isn't supported on macOS. Supported: $(BR_DARWIN_VERSIONS))
endif

# host-mkpasswd gets host-libxcrypt as an order-only prerequisite below,
# which per-package directories wouldn't see
ifeq ($(BR2_PER_PACKAGE_DIRECTORIES),y)
$(error BR2_PER_PACKAGE_DIRECTORIES isn't supported on macOS)
endif

BR_DARWIN_CASE_ERRORS := $(shell $(BR_DARWIN_DIR)/check-case-sensitive.sh \
	$(TOPDIR) $(BASE_DIR) $(DL_DIR))
ifneq ($(BR_DARWIN_CASE_ERRORS),)
$(error $(BR_DARWIN_CASE_ERRORS))
endif

################################################################################
# Helpers
################################################################################

# Redefine variable $(1) from the unexpanded value $(2), keeping its flavor
define BR_DARWIN_REDEFINE_RECURSIVE
define $(1)
$(2)
endef
endef
br-darwin-redefine = $(if $(filter simple,$(flavor $(1))),\
	$(eval $(1) := $(subst $$,$$$$,$(2))),\
	$(eval $(call BR_DARWIN_REDEFINE_RECURSIVE,$(1),$(2))))

# Replace $(2) with $(3) in the unexpanded value of variable $(1)
br-darwin-subst-var = $(call br-darwin-redefine,$(1),$(subst $(2),$(3),$(value $(1))))

################################################################################
# Infrastructure
################################################################################

# Buildroot's dependency check only knows gcc's "cc -v" output. private:
# the packages it pulls in still get the real compiler.
dependencies: private export HOSTCC_NOCCACHE = $(BR_DARWIN_DIR)/dependencies/gcc
dependencies: private export HOSTCXX_NOCCACHE = $(BR_DARWIN_DIR)/dependencies/g++

# /usr/bin/cpp is a traditional-mode preprocessor that can't parse the SDK
# headers, so every configure check going through $CPP fails
HOSTCPP := $(BR_DARWIN_DIR)/cpp

# Host package patches, after the user's own
BR2_GLOBAL_PATCH_DIR := "$(strip $(call qstrip,$(BR2_GLOBAL_PATCH_DIR)) $(BR2_EXTERNAL_DARWIN_PATH)/patches)"

# There's no /bin/true on macOS, and SIP doesn't let us add one. Every
# /bin/true in Buildroot runs on the host (STRIP, LDCONFIG, AUTOPOINT...).
BR_DARWIN_TRUE_VARS := $(foreach v,$(.VARIABLES),\
	$(if $(filter file,$(origin $(v))),$(if $(findstring /bin/true,$(value $(v))),$(v))))
# (one line: a continuation would add a leading space to the new values)
$(foreach v,$(BR_DARWIN_TRUE_VARS),$(call br-darwin-redefine,$(v),$(subst /usr/usr/bin/true,/usr/bin/true,$(subst /bin/true,/usr/bin/true,$(value $(v))))))

# Linux headers missing on macOS (elf.h), for the kernel and U-Boot host
# tools. A second HOSTCC= on the sub-make command line wins over the first.
BR_DARWIN_HOST_CFLAGS = -isystem $(BR_DARWIN_DIR)/include
BR_DARWIN_HOSTCC_FLAGS = \
	$(subst -I/,-isystem /,$(subst -I /,-isystem /,$(HOST_CFLAGS))) \
	$(BR_DARWIN_HOST_CFLAGS)

# glibc extensions and Linux headers, for host packages that opt in
BR_DARWIN_GLIBC_COMPAT_CFLAGS = \
	-isystem $(BR_DARWIN_DIR)/glibc-compat \
	$(BR_DARWIN_HOST_CFLAGS) \
	-include glibc-compat.h

# The toolchain wrapper: the macOS linker has no --hash-style, and
# program_invocation_short_name is a glibc extension
define TOOLCHAIN_WRAPPER_BUILD
	$(HOSTCC) $(HOST_CFLAGS) $(TOOLCHAIN_WRAPPER_ARGS) \
		-s toolchain/toolchain-wrapper.c \
		-o $(@D)/toolchain-wrapper
endef
TOOLCHAIN_WRAPPER_ARGS += -D'program_invocation_short_name=getprogname()'

################################################################################
# Packages
################################################################################

# acl and attr are Linux only. host-fakeroot depends on host-acl, which
# can't be dropped from here, so make both do nothing. fakeroot doesn't
# need them on macOS.
$(foreach p,HOST_ACL HOST_ATTR,\
	$(foreach s,CONFIGURE_CMDS BUILD_CMDS INSTALL_CMDS PRE_CONFIGURE_HOOKS POST_INSTALL_HOOKS,\
		$(eval $(p)_$(s) =)))

# The zlib bundled with binutils and gcc defines fdopen() as NULL when
# TARGET_OS_MAC is set, which clashes with the macOS SDK headers
HOST_BINUTILS_CONF_OPTS += --with-system-zlib
HOST_GCC_INITIAL_CONF_OPTS += --with-system-zlib
HOST_GCC_FINAL_CONF_OPTS += --with-system-zlib

# dtc builds with -Werror and gcc-only warnings, which clang rejects. Keep
# the warnings visible, just not fatal.
HOST_DTC_MAKE_OPTS += WARNINGS="-Wall -Wno-error"

# ELF shared libraries need GNU ld (-soname). The host tools (mke2fs,
# debugfs...) link fine against the static libraries.
HOST_E2FSPROGS_CONF_OPTS += --disable-elf-shlibs

# kmod (depmod) is Linux-only code: endian.h, byteswap.h, elf.h,
# linux/module.h, program_invocation_short_name, init_module()...
HOST_KMOD_CONF_ENV += CFLAGS="$(HOST_CFLAGS) $(BR_DARWIN_GLIBC_COMPAT_CFLAGS)"

# mkpasswd links with -lcrypt, and macOS has no libcrypt. Its crypt() only
# does DES anyway, not sha-256/sha-512. Dependencies are fixed at parse
# time, so add an order-only prerequisite instead.
$(HOST_MKPASSWD_TARGET_CONFIGURE): | host-libxcrypt

# --enable-new-dtags is GNU ld only
$(call br-darwin-subst-var,HOST_PYTHON3_CONF_ENV,-Wl$(comma)--enable-new-dtags,)

# Without a .config, U-Boot's ARCH is empty and the tools get their asm/
# and linux/ headers from the Linux UAPI headers, which macOS doesn't have.
# Configure the tools like Homebrew does, so they use the sandbox ones.
# The placeholder config files from the configure step would stop U-Boot
# from syncing the real config, so drop them and sync explicitly.
# tools-only doesn't read the config, so ARCH has to be given as well.
# tools-only_defconfig turns on FIT signatures and kwbimage (which selects
# libcrypto), all of which need openssl. Like Buildroot's own placeholder
# config, only keep them when signatures are asked for: that's also when
# host-openssl is a dependency.
HOST_UBOOT_TOOLS_MAKE_OPTS += ARCH=sandbox
define HOST_UBOOT_TOOLS_DARWIN_DEFCONFIG
	rm -f $(@D)/include/config/auto.conf $(@D)/include/generated/autoconf.h
	$(BR2_MAKE1) -C $(@D) $(HOST_UBOOT_TOOLS_MAKE_OPTS) tools-only_defconfig
	$(if $(BR2_PACKAGE_HOST_UBOOT_TOOLS_FIT_SIGNATURE_SUPPORT),,\
		$(SED) 's/^\(CONFIG_FIT_SIGNATURE\|CONFIG_TOOLS_LIBCRYPTO\|CONFIG_TOOLS_KWBIMAGE\)=y/# \1 is not set/' $(@D)/.config)
	$(BR2_MAKE1) -C $(@D) $(HOST_UBOOT_TOOLS_MAKE_OPTS) syncconfig
endef
HOST_UBOOT_TOOLS_PRE_BUILD_HOOKS += HOST_UBOOT_TOOLS_DARWIN_DEFCONFIG

# libmount needs <mntent.h>, which macOS doesn't have. Host users of
# util-linux on macOS (e2fsprogs) only need libuuid and libblkid.
HOST_UTIL_LINUX_CONF_OPTS += --disable-libmount

# Kernel host tools: elf.h, and modpost's file2alias.c declares its own
# uuid_t, which clashes with the macOS one
LINUX_MAKE_FLAGS += \
	HOSTCC="$(HOSTCC) $(BR_DARWIN_HOSTCC_FLAGS) $(HOST_LDFLAGS)" \
	HOSTCFLAGS_file2alias.o="-include $(BR_DARWIN_DIR)/linux/file2alias.h"

# U-Boot host tools: elf.h. Since 2024.10, U-Boot builds mkeficapsule
# whenever EFI_LOADER is on, and it needs gnutls. Linux hosts find the
# distro's dev package in the default paths, Homebrew's gnutls isn't in
# clang's default paths.
UBOOT_MAKE_OPTS += HOSTCC="$(HOSTCC) $(BR_DARWIN_HOSTCC_FLAGS)"
BR_DARWIN_GNUTLS_DIR = $(BR_DARWIN_BREW_PREFIX)/opt/gnutls
ifneq ($(wildcard $(BR_DARWIN_GNUTLS_DIR)/include/gnutls),)
UBOOT_MAKE_OPTS += \
	HOSTCFLAGS="-isystem $(BR_DARWIN_GNUTLS_DIR)/include" \
	HOSTLDLIBS="-L$(BR_DARWIN_GNUTLS_DIR)/lib"
endif

include $(BR_DARWIN_DIR)/versions/$(BR2_VERSION).mk
