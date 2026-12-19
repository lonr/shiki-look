#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${ROOT_DIR}/.build/app-packaging"
DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/ShikiLook.app"
EXT_BUNDLE="${APP_BUNDLE}/Contents/PlugIns/ShikiLookExtension.appex"

ARCH="$(uname -m)"
TARGET="${ARCH}-apple-macosx14.0"
SDK_PATH="$(xcrun --show-sdk-path)"
CODESIGN_IDENTITY="${CODESIGN_IDENTITY:--}"

echo "==> [1/6] Ensuring Shiki JS runtime bundle is built..."
if [[ ! -f "${ROOT_DIR}/Resources/shiki/shiki-core.js" ]] || [[ "${REBUILD_SHIKI:-0}" == "1" ]]; then
  (cd "${ROOT_DIR}/shiki-bundle" && pnpm install --frozen-lockfile=false && pnpm run build)
fi

echo "==> [2/6] Generating and linting Info.plist files..."
node "${ROOT_DIR}/scripts/generate-plists.mjs"

echo "==> [3/6] Generating AppIcon.icns..."
rm -rf "${BUILD_DIR}"
mkdir -p "${BUILD_DIR}/Modules" "${DIST_DIR}"
ICONSET_DIR="${BUILD_DIR}/AppIcon.iconset"
swift "${ROOT_DIR}/scripts/generate-icon.swift" "${ICONSET_DIR}"
/usr/bin/iconutil -c icns "${ICONSET_DIR}" -o "${BUILD_DIR}/AppIcon.icns"

echo "==> [4/6] Compiling ShikiLookCore, ShikiLookExtension, and ShikiLook..."
CORE_SOURCES=("${ROOT_DIR}"/Sources/ShikiLookCore/*.swift)
APP_SOURCES=("${ROOT_DIR}"/Sources/ShikiLookApp/*.swift)
EXT_SOURCES=("${ROOT_DIR}"/Sources/ShikiLookExtension/*.swift)

# Compile ShikiLookCore static module + object archive so both .app and .appex link cleanly
xcrun swiftc \
  -O \
  -target "${TARGET}" \
  -sdk "${SDK_PATH}" \
  -parse-as-library \
  -module-name ShikiLookCore \
  -emit-module \
  -emit-module-path "${BUILD_DIR}/Modules/ShikiLookCore.swiftmodule" \
  -emit-library \
  -static \
  -o "${BUILD_DIR}/libShikiLookCore.a" \
  "${CORE_SOURCES[@]}"

# Compile Quick Look .appex binary (linked with -application-extension and _NSExtensionMain entry point)
xcrun swiftc \
  -O \
  -target "${TARGET}" \
  -sdk "${SDK_PATH}" \
  -application-extension \
  -parse-as-library \
  -module-name ShikiLookExtension \
  -I "${BUILD_DIR}/Modules" \
  -L "${BUILD_DIR}" \
  -lShikiLookCore \
  -framework QuickLookUI \
  -framework UniformTypeIdentifiers \
  -framework JavaScriptCore \
  -framework Foundation \
  -Xlinker -e -Xlinker _NSExtensionMain \
  -o "${BUILD_DIR}/ShikiLookExtension" \
  "${EXT_SOURCES[@]}"

# Compile host macOS companion app binary
xcrun swiftc \
  -O \
  -target "${TARGET}" \
  -sdk "${SDK_PATH}" \
  -parse-as-library \
  -module-name ShikiLookApp \
  -I "${BUILD_DIR}/Modules" \
  -L "${BUILD_DIR}" \
  -lShikiLookCore \
  -framework AppKit \
  -framework SwiftUI \
  -framework WebKit \
  -framework UniformTypeIdentifiers \
  -framework JavaScriptCore \
  -o "${BUILD_DIR}/ShikiLook" \
  "${APP_SOURCES[@]}"

echo "==> [5/6] Assembling ShikiLook.app and ShikiLookExtension.appex bundles..."
rm -rf "${APP_BUNDLE}"
mkdir -p \
  "${APP_BUNDLE}/Contents/MacOS" \
  "${APP_BUNDLE}/Contents/Resources" \
  "${EXT_BUNDLE}/Contents/MacOS" \
  "${EXT_BUNDLE}/Contents/Resources"

cp "${ROOT_DIR}/Packaging/AppInfo.plist" "${APP_BUNDLE}/Contents/Info.plist"
printf "APPL????" > "${APP_BUNDLE}/Contents/PkgInfo"
cp "${BUILD_DIR}/ShikiLook" "${APP_BUNDLE}/Contents/MacOS/ShikiLook"
chmod +x "${APP_BUNDLE}/Contents/MacOS/ShikiLook"
cp "${BUILD_DIR}/AppIcon.icns" "${APP_BUNDLE}/Contents/Resources/AppIcon.icns"
cp -R "${ROOT_DIR}/Resources/shiki" "${APP_BUNDLE}/Contents/Resources/shiki"

cp "${ROOT_DIR}/Packaging/ExtensionInfo.plist" "${EXT_BUNDLE}/Contents/Info.plist"
cp "${BUILD_DIR}/ShikiLookExtension" "${EXT_BUNDLE}/Contents/MacOS/ShikiLookExtension"
chmod +x "${EXT_BUNDLE}/Contents/MacOS/ShikiLookExtension"
cp -R "${ROOT_DIR}/Resources/shiki" "${EXT_BUNDLE}/Contents/Resources/shiki"

# Strip any extended quarantine/provenance attributes prior to signing
/usr/bin/xattr -cr "${APP_BUNDLE}" 2>/dev/null || true

echo "==> [6/6] Code signing inner .appex and outer .app..."
/usr/bin/codesign \
  --force \
  --sign "${CODESIGN_IDENTITY}" \
  --entitlements "${ROOT_DIR}/Packaging/Extension.entitlements" \
  "${EXT_BUNDLE}"

/usr/bin/codesign \
  --force \
  --sign "${CODESIGN_IDENTITY}" \
  "${APP_BUNDLE}"

/usr/bin/codesign --verify --deep --strict --verbose=2 "${APP_BUNDLE}"
echo "✓ Built and verified: ${APP_BUNDLE}"
