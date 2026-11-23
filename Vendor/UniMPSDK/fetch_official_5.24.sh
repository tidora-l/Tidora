#!/bin/zsh
# Re-download official UniMP iOS SDK 5.24 into Vendor/ (Core + XHR + Log).
# Source: https://web-ext-storage.dcloud.net.cn/unimpsdk/ios/UniMPSDK_iOS@5.24.zip
# HBuilderX match: 5.24.2026081301
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ZIP="$ROOT/UniMPSDK_iOS_5.24.zip"
URL="https://web-ext-storage.dcloud.net.cn/unimpsdk/ios/UniMPSDK_iOS@5.24.zip"
cd "$ROOT"
curl -L --fail -A "Mozilla/5.0" -e "https://nativesupport.dcloud.net.cn/" -o "$ZIP" "$URL"
rm -rf UniMPSDK/Core UniMPSDK/XMLHttpRequest UniMPSDK/Log
unzip -q "$ZIP" "UniMPSDK_iOS@5.24/UniMPSDK/Core/*" "UniMPSDK_iOS@5.24/UniMPSDK/license.md" \
  "UniMPSDK_iOS@5.24/UniMPSDK/Features/Libs/liblibXHR.a" \
  "UniMPSDK_iOS@5.24/UniMPSDK/Features/Libs/liblibLog.a"
mkdir -p UniMPSDK/XMLHttpRequest/Libs UniMPSDK/Log/Libs
rm -rf UniMPSDK/Core
mv "UniMPSDK_iOS@5.24/UniMPSDK/Core" UniMPSDK/Core
mv "UniMPSDK_iOS@5.24/UniMPSDK/license.md" UniMPSDK/license.md
mv "UniMPSDK_iOS@5.24/UniMPSDK/Features/Libs/liblibXHR.a" UniMPSDK/XMLHttpRequest/Libs/
mv "UniMPSDK_iOS@5.24/UniMPSDK/Features/Libs/liblibLog.a" UniMPSDK/Log/Libs/
rm -rf "UniMPSDK_iOS@5.24" __MACOSX
# Silence "No platform load command found" linker warnings from older .o files.
zsh "$(cd "$(dirname "$0")" && pwd)/patch_missing_platform.sh"
echo "Updated Vendor/UniMPSDK to official 5.24. Run: pod install --no-repo-update"
