#!/usr/bin/env bash
# Build the game for Android.
# Usage: export_android.sh debug | fast | release-apk | release-aab
#   fast is the best one to play: the quick engine without debugging, signed with the test key.
#
# Optional variables:
#   VERSION_CODE  number that must grow with each build (default 1)
#   VERSION_NAME  text shown to players (default: config/version in project.godot)
#   GODOT_ANDROID_KEYSTORE_DEBUG_PATH / _USER / _PASSWORD
#   GODOT_ANDROID_KEYSTORE_RELEASE_PATH / _USER / _PASSWORD  (required for release)
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

MODE="${1:-debug}"
VERSION_CODE="${VERSION_CODE:-1}"
VERSION_NAME="${VERSION_NAME:-$(sed -n 's/^config\/version="\(.*\)"/\1/p' "$GAME_DIR/project.godot")}"
[[ "$VERSION_CODE" =~ ^[1-9][0-9]*$ ]] || die "VERSION_CODE must be a positive number"
[[ "$VERSION_NAME" =~ ^[0-9A-Za-z.+-]+$ ]] || die "VERSION_NAME has unexpected characters"

case "$MODE" in
  debug) PRESET="Android"; FLAG=--export-debug; OUT="neza-debug.apk" ;;
  fast) PRESET="Android"; FLAG=--export-release; OUT="neza-prueba.apk" ;;
  release-apk) PRESET="Android"; FLAG=--export-release; OUT="neza-release.apk" ;;
  release-aab) PRESET="Android AAB"; FLAG=--export-release; OUT="neza-release.aab" ;;
  *) die "unknown mode: $MODE" ;;
esac
# Test builds let the player try missions that are not open yet.
TEST_BUILD=false
[ "$MODE" = debug ] || [ "$MODE" = fast ] && TEST_BUILD=true

[ -x "$GODOT_BIN" ] && [ -x "$JAVA_HOME/bin/java" ] && [ -d "$BUILD_TOOLS_DIR" ] \
  || die "run tools/build/setup_toolchain.sh first"
mkdir -p "$BUILD_DIR"

if [ "$MODE" = debug ] || [ "$MODE" = fast ]; then
  if [ -z "${GODOT_ANDROID_KEYSTORE_DEBUG_PATH:-}" ]; then
    export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$TOOLCHAIN_DIR/debug.keystore"
    export GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey
    export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android
    [ -f "$GODOT_ANDROID_KEYSTORE_DEBUG_PATH" ] || keytool -genkeypair -noprompt \
      -keystore "$GODOT_ANDROID_KEYSTORE_DEBUG_PATH" -storepass android -keypass android \
      -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
      -dname "CN=Android Debug,O=Android,C=US"
  fi
  if [ "$MODE" = fast ]; then
    export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$GODOT_ANDROID_KEYSTORE_DEBUG_PATH"
    export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$GODOT_ANDROID_KEYSTORE_DEBUG_USER"
    export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD"
  fi
else
  for name in PATH USER PASSWORD; do
    variable="GODOT_ANDROID_KEYSTORE_RELEASE_$name"
    [ -n "${!variable:-}" ] || die "$variable is not set"
  done
fi

# Godot reads the SDK locations from its editor settings.
cat >"$GODOT_DIR/editor_data/editor_settings-${GODOT_VERSION}.tres" <<SETTINGS
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JAVA_HOME"
export/android/android_sdk_path = "$ANDROID_HOME"
SETTINGS

# Stamp the version for this build only; the committed preset is always restored.
PRESETS_FILE="$GAME_DIR/export_presets.cfg"
STAMP_FILE="$GAME_DIR/data/build/build_info.json"
PRESETS_COPY="$(mktemp)"
cp "$PRESETS_FILE" "$PRESETS_COPY"
trap 'cp "$PRESETS_COPY" "$PRESETS_FILE"; rm -f "${PRESETS_COPY:?}" "${STAMP_FILE:?}"' EXIT
sed -i -e "s|^version/code=.*|version/code=$VERSION_CODE|" \
  -e "s|^version/name=.*|version/name=\"$VERSION_NAME\"|" "$PRESETS_FILE"
mkdir -p "$(dirname "$STAMP_FILE")"
COMMIT="$(git -C "$REPO_DIR" rev-parse --short HEAD 2>/dev/null || echo local)"
printf '{"version": "%s", "code": %s, "commit": "%s", "date": "%s", "test": %s}\n' \
  "$VERSION_NAME" "$VERSION_CODE" "$COMMIT" "$(date -u +%F)" "$TEST_BUILD" >"$STAMP_FILE"

rm -f "${BUILD_DIR:?}/${OUT:?}"
run_godot --import
ARGS=()
[ "$MODE" = release-aab ] && ARGS+=(--install-android-build-template)
run_godot "${ARGS[@]}" "$FLAG" "$PRESET" "$BUILD_DIR/$OUT"
[ -s "$BUILD_DIR/$OUT" ] || die "Godot did not write $OUT"

# Check the result, not just the exit code.
if [ "$MODE" = release-aab ]; then
  verified="$("$JAVA_HOME/bin/jarsigner" -verify "$BUILD_DIR/$OUT")"
  grep -q 'jar verified' <<<"$verified" || die "$OUT is not signed"
else
  "$BUILD_TOOLS_DIR/apksigner" verify --print-certs "$BUILD_DIR/$OUT"
  "$BUILD_TOOLS_DIR/zipalign" -c -P 16 4 "$BUILD_DIR/$OUT" || die "$OUT is not aligned for 16 KB pages"
  badging="$("$BUILD_TOOLS_DIR/aapt2" dump badging "$BUILD_DIR/$OUT")"
  grep -E '^(package|minSdkVersion|targetSdkVersion|native-code|application-label:)' <<<"$badging"
  grep -q "versionCode='$VERSION_CODE'" <<<"$badging" || die "wrong version code"
  grep -q "native-code: 'arm64-v8a'" <<<"$badging" || die "arm64 library is missing"
fi
(cd "$BUILD_DIR" && sha256sum "$OUT" | tee "$OUT.sha256" && ls -lh "$OUT")
