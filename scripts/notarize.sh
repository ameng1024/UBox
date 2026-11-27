#!/bin/bash
# 用公司 Developer ID 重签 dist/UBox.app 并提交 Apple 公证，然后 staple。
# 需要环境变量：NOTARY_ISSUER（App Store Connect → Users and Access → Integrations → Keys 页顶部的 Issuer ID）
# 可选：NOTARY_KEY（默认 ~/.appstoreconnect/private_keys/AuthKey_5UT9D97H7N.p8）、NOTARY_KEY_ID（默认 5UT9D97H7N）
set -euo pipefail
cd "$(dirname "$0")/.."

APP="dist/UBox.app"
IDENTITY="Developer ID Application: Hangzhou Aurora New Vision Technology Co., Ltd. (49W9K989BJ)"
ENTITLEMENTS="UBox/UBox.entitlements"
KEY="${NOTARY_KEY:-$HOME/.appstoreconnect/private_keys/AuthKey_5UT9D97H7N.p8}"
KEY_ID="${NOTARY_KEY_ID:-5UT9D97H7N}"
ISSUER="${NOTARY_ISSUER:-07b4223e-fb0e-461c-92d1-0e7a7cf06a98}"
ZIP="dist/UBox-0.1.zip"

echo "==> 重签 $APP"
codesign --force --timestamp --options runtime \
  --entitlements "$ENTITLEMENTS" -s "$IDENTITY" "$APP"
codesign -v --deep --strict "$APP"

echo "==> 打包"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"

echo "==> 提交公证（可能需要几分钟）"
xcrun notarytool submit "$ZIP" --key "$KEY" --key-id "$KEY_ID" --issuer "$ISSUER" --wait

echo "==> staple"
xcrun stapler staple "$APP"
xcrun stapler validate "$APP"

echo "==> Gatekeeper 检查"
spctl -a -t exec -vv "$APP"
echo "完成：$APP 已可直接分发给任何 Mac。"
