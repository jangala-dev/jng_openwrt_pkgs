include $(TOPDIR)/rules.mk

PKG_NAME:=libubootenv
PKG_VERSION:=0.3.8
PKG_RELEASE:=1

PKG_SOURCE:=$(PKG_NAME)-$(PKG_VERSION).tar.gz
PKG_SOURCE_URL:=https://codeload.github.com/sbabic/libubootenv/tar.gz/refs/tags/v$(PKG_VERSION)?
PKG_HASH:=3374b5166306d976cfa971a507349101ad4becc7f1fae503abaa7957363a802d

PKG_MAINTAINER:=Wambui Karuga <wambui@janga.la>

CMAKE_INSTALL:=1

include $(INCLUDE_DIR)/package.mk
include $(INCLUDE_DIR)/cmake.mk

CMAKE_OPTIONS += -DBUILD_DOC=OFF -DNO_YML_SUPPORT=OFF

define Package/libubootenv
	SECTION:=libs
	CATEGORY:=Libraries
	TITLE:=U-Boot Environment Access
	DEPENDS:=+zlib +libyaml
endef

define Package/libubootenv/description
	Libubootenv is a library that provides a hardware independent way to access to U-Boot environment.
endef

define Package/libubootenv/install
	$(INSTALL_DIR) $(1)/usr/bin/
	$(INSTALL_DIR) $(1)/usr/lib/

	$(CP) $(PKG_INSTALL_DIR)/usr/lib/libubootenv.so.* $(1)/usr/lib/
	$(INSTALL_BIN) $(PKG_INSTALL_DIR)/usr/bin/fw_printenv $(1)/usr/bin/
	ln -sf fw_printenv $(1)/usr/bin/fw_setenv
endef

$(eval $(call BuildPackage,libubootenv))
