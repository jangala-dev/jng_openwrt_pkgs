# SPDX-License-Identifier: GPL-2.0-only
include $(TOPDIR)/rules.mk
PKG_NAME:=gbv2-update
PKG_RELEASE:=12
PKG_LICENSE:=GPL-2.0-only
include $(INCLUDE_DIR)/package.mk

define Package/gbv2-update
  SECTION:=utils
  CATEGORY:=Utilities
  TITLE:=GBV2 local boot confirmation and guarded update service
  DEPENDS:=@TARGET_mediatek_filogic +swupdate +libubootenv +jq +gbv2-platform +flock
endef

define Build/Compile
endef

define Package/gbv2-update/install
	$(INSTALL_DIR) $(1)/etc/init.d $(1)/usr/libexec/gbv2 $(1)/etc/gbv2 $(1)/usr/sbin
	$(INSTALL_BIN) ./files/gbv2-update $(1)/etc/init.d/gbv2-update
	$(INSTALL_BIN) ./files/boot-state.sh $(1)/usr/libexec/gbv2/boot-state.sh
	$(INSTALL_BIN) ./files/update-service.sh $(1)/usr/libexec/gbv2/update-service.sh
	$(INSTALL_BIN) ./files/pre-update.sh $(1)/usr/libexec/gbv2/pre-update.sh
	$(INSTALL_BIN) ./files/local-update.sh $(1)/usr/sbin/gbv2-local-update
	$(INSTALL_CONF) ./files/fw_env.config $(1)/etc/fw_env.config
	$(INSTALL_CONF) ./files/swupdate.cfg $(1)/etc/gbv2/swupdate.cfg
endef
$(eval $(call BuildPackage,gbv2-update))
