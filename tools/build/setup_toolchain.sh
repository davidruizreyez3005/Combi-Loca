#!/usr/bin/env bash
# Install the pinned Linux x86_64 toolchain into .toolchain/.
# Usage: setup_toolchain.sh [godot|jdk|android|gradle-extras|all]...
#   all            godot + jdk + android (enough for a debug APK)
#   gradle-extras  NDK and CMake, needed for the AAB
# Finished parts are skipped, so it is safe to run it again.
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR:?}"' EXIT
mkdir -p "$TOOLCHAIN_DIR"

# fetch URL FILE CHECKSUM_TOOL CHECKSUM; resumes when a connection drops.
fetch() {
  local try
  for try in 1 2 3 4 5 6; do
    curl -fsSL --connect-timeout 30 -C - -o "$2" "$1" && break
    [ "$try" = 6 ] && die "could not download $1"
    echo "Download interrupted, retry $try: $1" >&2
    sleep $((try * 2))
  done
  echo "$4  $2" | "$3" -c --quiet || die "wrong checksum for $1"
}

install_godot() {
  [ -f "$TEMPLATES_DIR/version.txt" ] && [ -x "$GODOT_BIN" ] && return
  local name="Godot_v${GODOT_VERSION}-${GODOT_STATUS}"
  local base="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-${GODOT_STATUS}"
  fetch "$base/${name}_linux.x86_64.zip" "$TMP_DIR/godot.zip" sha512sum "$GODOT_EDITOR_SHA512"
  fetch "$base/${name}_export_templates.tpz" "$TMP_DIR/templates.tpz" sha512sum "$GODOT_TEMPLATES_SHA512"
  mkdir -p "$GODOT_DIR" "$TEMPLATES_DIR"
  unzip -qo "$TMP_DIR/godot.zip" -d "$GODOT_DIR"
  # "_sc_" makes Godot keep its settings and templates next to the binary.
  touch "$GODOT_DIR/_sc_"
  unzip -qoj "$TMP_DIR/templates.tpz" 'templates/android_*' templates/version.txt -d "$TEMPLATES_DIR"
}

install_jdk() {
  [ -x "$JAVA_HOME/bin/keytool" ] && return
  fetch "$JDK_URL" "$TMP_DIR/jdk.tar.gz" sha256sum "$JDK_SHA256"
  mkdir -p "$JAVA_HOME"
  tar xzf "$TMP_DIR/jdk.tar.gz" -C "$JAVA_HOME" --strip-components=1
}

sdk_install() {
  local sdkmanager="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"
  [ -x "$JAVA_HOME/bin/java" ] || die "install the JDK first"
  if [ ! -x "$sdkmanager" ]; then
    fetch "$ANDROID_CLT_URL" "$TMP_DIR/clt.zip" sha256sum "$ANDROID_CLT_SHA256"
    unzip -q "$TMP_DIR/clt.zip" -d "$TMP_DIR/clt"
    mkdir -p "$ANDROID_HOME/cmdline-tools"
    mv "$TMP_DIR/clt/cmdline-tools" "$ANDROID_HOME/cmdline-tools/latest"
  fi
  # "yes" is stopped by a closed pipe, which is expected.
  (set +o pipefail; yes | "$sdkmanager" --licenses >/dev/null)
  "$sdkmanager" "$@" >"$TMP_DIR/sdk.log" 2>&1 || { tail -20 "$TMP_DIR/sdk.log" >&2; die "sdkmanager failed"; }
}

install_android() {
  [ -x "$BUILD_TOOLS_DIR/apksigner" ] && [ -d "$ANDROID_HOME/platforms/$ANDROID_PLATFORM" ] \
    && [ -x "$ANDROID_HOME/platform-tools/adb" ] && return
  sdk_install platform-tools "build-tools;$ANDROID_BUILD_TOOLS" "platforms;$ANDROID_PLATFORM"
}

install_gradle_extras() {
  [ -d "$ANDROID_HOME/ndk/$ANDROID_NDK" ] && [ -d "$ANDROID_HOME/cmake/$ANDROID_CMAKE" ] && return
  sdk_install "ndk;$ANDROID_NDK" "cmake;$ANDROID_CMAKE"
}

[ $# -gt 0 ] || set -- all
for part in "$@"; do
  case "$part" in
    godot) install_godot ;;
    jdk) install_jdk ;;
    android) install_android ;;
    gradle-extras) install_gradle_extras ;;
    all) install_godot; install_jdk; install_android ;;
    *) die "unknown part: $part" ;;
  esac
  echo "Ready: $part"
done
