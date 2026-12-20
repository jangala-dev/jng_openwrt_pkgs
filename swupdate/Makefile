include $(TOPDIR)/rules.mk

PKG_NAME:=swupdate
PKG_VERSION:=2026.12.1
PKG_RELEASE:=4

PKG_SOURCE:=$(PKG_NAME)-$(PKG_VERSION).tar.gz
PKG_SOURCE_URL:=https://codeload.github.com/sbabic/swupdate/tar.gz/refs/tags/$(PKG_VERSION)?
PKG_HASH:=ee8f67332fcac8a1f2c6f5bf671d85b8da8d988c806b82beb9e217217a751346

PKG_MAINTAINER:=Wambui Karuga <wambui@janga.la>

PKG_BUILD_DEPENDS:=mtd-utils
include $(INCLUDE_DIR)/package.mk

# OpenWrt 25.12 builds mtd-utils but does not export libubi/libmtd as
# staged development libraries. Consume its built static libraries and headers
# directly rather than copying headers into the shared target staging tree.
MTD_UTILS_BUILD_DIR = $(firstword $(wildcard $(BUILD_DIR)/mtd-utils-*))

define Package/swupdate
	SECTION:=core
	CATEGORY:=JNG
	TITLE:=SWUpdate
	DEPENDS:=+ubi-utils +libconfig +liblua +libubootenv +libcurl +libjson-c +libmbedtls +zlib
endef

TARGET_CFLAGS += \
	-I$(MTD_UTILS_BUILD_DIR)/include \
	-I$(MTD_UTILS_BUILD_DIR)/include/mtd
TARGET_LDFLAGS += -L$(MTD_UTILS_BUILD_DIR)

# Upstream Kconfiglib assumes optional libraries are present unless told
# otherwise. Use only the explicitly selected GBV2 dependencies.
MAKE_FLAGS += \
	CROSS_COMPILE="$(TARGET_CROSS)" \
	CC="$(TARGET_CC)" \
	LD="$(TARGET_CC)" \
	AR="$(TARGET_AR)" \
	CONFIG_EXTRA_CFLAGS="$(TARGET_CFLAGS)" \
	LDFLAGS="$(TARGET_LDFLAGS)" \
	HAVE_LUA=y HAVE_LIBCURL=y HAVE_LIBMTD=y HAVE_LIBUBI=y \
	HAVE_LIBUBOOTENV=y HAVE_ZLIB=y HAVE_LIBSSL=n HAVE_LIBCRYPTO=n \
	HAVE_LIBARCHIVE=n HAVE_LIBFDISK=n HAVE_LIBBLKID=n HAVE_LIBGPIOD=n \
	HAVE_LIBEBGENV=n HAVE_LIBTEGRABOOT_TOOLS=n HAVE_LIBZEROMQ=n \
	HAVE_XZ=n HAVE_ZSTD=n HAVE_LZ4=n HAVE_LIBEXT2FS=n HAVE_LIBBTRFS=n \
	HAVE_LIBSYSTEMD=n HAVE_LIBSELINUX=n HAVE_WOLFSSL=n HAVE_MBEDTLS=y \
	HAVE_GPGME=n HAVE_P11KIT=n HAVE_LIBWEBSOCKETS=n HAVE_LIBRSYNC=n \
	HAVE_URIPARSER=n HAVE_ZCK=n

define Package/swupdate/description
SWUpdate is a Linux Update agent with the goal to provide an efficient and safe way to update an embedded system.
SWUpdate supports local and remote updates, and multiple update strategies.
endef

define Build/Configure
	test -d "$(MTD_UTILS_BUILD_DIR)/include"
	$(CP) ./files/swupdate.config $(PKG_BUILD_DIR)/.config
	+$(MAKE) -C $(PKG_BUILD_DIR) $(MAKE_FLAGS) olddefconfig
	$(STAGING_DIR_HOST)/bin/python3 ./files/check-config.py $(PKG_BUILD_DIR)/.config
endef

define Package/swupdate/install
	$(INSTALL_DIR) $(1)/usr/bin/ $(1)/usr/lib/
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/swupdate $(1)/usr/bin/swupdate
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/tools/swupdate-client $(1)/usr/bin/
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/tools/swupdate-ipc $(1)/usr/bin/
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/tools/swupdate-progress $(1)/usr/bin/
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/libswupdate.so.0.1 $(1)/usr/lib/
endef

$(eval $(call BuildPackage,swupdate))
