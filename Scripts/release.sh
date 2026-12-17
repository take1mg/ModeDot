#!/bin/sh
# 配る形を作る：Release で組み立てる → Developer ID で署名し直す → Apple の公証に出してステープル → ModeDot.zip
# 使い方: Scripts/release.sh <版> [--publish]
#   --publish を付けると GitHub のリリース（v<版>）に ModeDot.zip を載せる
# 公証のログイン情報はキーチェーンの「kakeibo-notary」（xcrun notarytool store-credentials で登録済み）。NOTARY_PROFILE で変えられる。
set -eu

VERSION="${1:?版を指定してください（例: Scripts/release.sh 1.0）}"
PUBLISH="${2:-}"
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Volumes/PortableSSD/Applications/Xcode.app/Contents/Developer}"
NOTARY="${NOTARY_PROFILE:-kakeibo-notary}"
DERIVED=.build/xcode
DIST="dist/$VERSION"

# 版番号：表示用は指定どおり、内部の番号は 1 つ上げる
BUILD=$(( $(sed -n 's/^ *CURRENT_PROJECT_VERSION: "\([0-9]*\)"/\1/p' project.yml) + 1 ))
sed -i '' -e "s/^\( *MARKETING_VERSION: \)\".*\"/\1\"${VERSION}\"/" -e "s/^\( *CURRENT_PROJECT_VERSION: \)\".*\"/\1\"${BUILD}\"/" project.yml
echo "版: ${VERSION}（内部番号 ${BUILD}）"

xcodegen generate
xcodebuild -project ModeDot.xcodeproj -scheme ModeDot -configuration Release -derivedDataPath "$DERIVED" -allowProvisioningUpdates build | grep -E "error|BUILD" || true

rm -rf "$DIST"
mkdir -p "$DIST"
APP="$DIST/ModeDot.app"
ditto "$DERIVED/Build/Products/Release/ModeDot.app" "$APP"
BUILT=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")
[ "$BUILT" = "$VERSION" ] || { echo "アプリの版が ${BUILT} になっています（${VERSION} のはず）" >&2; exit 1; }

ID="${SIGN_IDENTITY:-$(security find-identity -v -p codesigning | sed -n 's/.*"\(Developer ID Application: [^"]*\)".*/\1/p' | head -1)}"
[ -n "$ID" ] || { echo "Developer ID の証明書がキーチェーンにありません" >&2; exit 1; }
codesign --force --timestamp --options runtime --sign "$ID" "$APP"
codesign --verify --deep --strict "$APP"

ditto -c -k --sequesterRsrc --keepParent "$APP" "$DIST/notarize.zip"
echo "Apple の公証に出しています（数分かかります）…"
xcrun notarytool submit "$DIST/notarize.zip" --keychain-profile "$NOTARY" --wait
rm -f "$DIST/notarize.zip"
xcrun stapler staple "$APP"
spctl -a -vv -t exec "$APP" 2>&1 | grep -q "source=Notarized Developer ID" \
    || { echo "公証が確認できません（xcrun notarytool log で理由を見てください）" >&2; exit 1; }

ditto -c -k --sequesterRsrc --keepParent "$APP" "$DIST/ModeDot.zip"
echo "作成: $DIST/ModeDot.zip"

if [ "$PUBLISH" = "--publish" ]; then
    gh release create "v${VERSION}" "$DIST/ModeDot.zip" --title "ModeDot ${VERSION}" --notes-file "release-notes/${VERSION}.md"
fi
