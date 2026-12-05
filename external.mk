# SPDX-License-Identifier: GPL-2.0-or-later
#
# Native macOS builds.

ifeq ($(shell uname -s),Darwin)
include $(BR2_EXTERNAL_DARWIN_PATH)/darwin/darwin.mk
endif
