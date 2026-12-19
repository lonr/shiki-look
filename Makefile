.PHONY: all build shiki test install uninstall clean

LSREGISTER := /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
INSTALL_DIR ?= $(HOME)/Applications

all: build

shiki:
	cd shiki-bundle && pnpm install && pnpm run build

build:
	bash scripts/build-app.sh

test:
	@if [ ! -f Resources/shiki/shiki-core.js ]; then $(MAKE) shiki; fi
	cd shiki-bundle && pnpm test
	swift test

install: build
	mkdir -p "$(INSTALL_DIR)"
	rm -rf "$(INSTALL_DIR)/ShikiLook.app"
	cp -R dist/ShikiLook.app "$(INSTALL_DIR)/ShikiLook.app"
	$(LSREGISTER) -f -R -trusted "$(INSTALL_DIR)/ShikiLook.app"
	pluginkit -a "$(INSTALL_DIR)/ShikiLook.app/Contents/PlugIns/ShikiLookExtension.appex" || true
	pluginkit -e use -i com.lonr.ShikiLook.QuickLookExtension || true
	qlmanage -r >/dev/null 2>&1 || true
	@echo "✓ Installed $(INSTALL_DIR)/ShikiLook.app and registered ShikiLookExtension.appex"

uninstall:
	pluginkit -r "$(INSTALL_DIR)/ShikiLook.app/Contents/PlugIns/ShikiLookExtension.appex" 2>/dev/null || true
	rm -rf "$(INSTALL_DIR)/ShikiLook.app"
	qlmanage -r >/dev/null 2>&1 || true
	@echo "✓ Uninstalled ShikiLook.app"

clean:
	rm -rf dist .build Resources/shiki
