# SPDX-License-Identifier: GPL-2.0-or-later
# Buildroot 2026.02.3. Redefinitions start from this release's own text.

# uClibc's host ldd and ldconfig need Linux headers (link.h). Nothing in
# the build uses them.
define UCLIBC_BUILD_CMDS
	$(MAKE) -C $(@D) $(UCLIBC_MAKE_FLAGS) headers
	$(MAKE) -C $(@D) $(UCLIBC_MAKE_FLAGS)
endef
UCLIBC_INSTALL_HOST_UTILS =

# U-Boot 2025.10: the env tools (fw_printenv) clash with the macOS libc
# types. mkeficapsule builds against Buildroot's host-gnutls.
define HOST_UBOOT_TOOLS_BUILD_CMDS
	$(BR2_MAKE1) -C $(@D) $(HOST_UBOOT_TOOLS_MAKE_OPTS) tools-only
	$(HOST_UBOOT_TOOLS_GENERATE_ENVIMAGE)
	$(HOST_UBOOT_TOOLS_GENERATE_BOOT_SCRIPT)
endef
define HOST_UBOOT_TOOLS_INSTALL_CMDS
	$(INSTALL) -m 0755 -D $(@D)/tools/mkimage $(HOST_DIR)/bin/mkimage
	$(INSTALL) -m 0755 -D $(@D)/tools/mkeficapsule $(HOST_DIR)/bin/mkeficapsule
	$(INSTALL) -m 0755 -D $(@D)/tools/mkenvimage $(HOST_DIR)/bin/mkenvimage
	$(INSTALL) -m 0755 -D $(@D)/tools/dumpimage $(HOST_DIR)/bin/dumpimage
	$(HOST_UBOOT_TOOLS_INSTALL_FIT_CHECK_SIGN)
	$(HOST_UBOOT_TOOLS_INSTALL_ENVIMAGE)
	$(HOST_UBOOT_TOOLS_INSTALL_BOOT_SCRIPT)
endef

# kmod 33: libkmod links with --version-script, which only GNU ld knows.
# kmod can't be built static, so drop the flag (and the dylib versioning
# with it).
HOST_KMOD_MAKE_OPTS += \
	libkmod_libkmod_la_LDFLAGS= \
	libkmod_libkmod_internal_la_LDFLAGS=
