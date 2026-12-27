# Shared by the other scripts in this folder. Source it, do not run it.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
GAME_DIR="$REPO_DIR/game"
BUILD_DIR="$REPO_DIR/build"
# Everything is installed here, so your own Godot and Android setup is untouched.
TOOLCHAIN_DIR="${TOOLCHAIN_DIR:-$REPO_DIR/.toolchain}"

set -a
# shellcheck source=versions.env
source "$REPO_DIR/tools/build/versions.env"
set +a

GODOT_DIR="$TOOLCHAIN_DIR/godot"
GODOT_BIN="$GODOT_DIR/Godot_v${GODOT_VERSION}-${GODOT_STATUS}_linux.x86_64"
TEMPLATES_DIR="$GODOT_DIR/editor_data/export_templates/${GODOT_VERSION}.${GODOT_STATUS}"
export JAVA_HOME="$TOOLCHAIN_DIR/jdk"
export ANDROID_HOME="$TOOLCHAIN_DIR/android-sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export PATH="$JAVA_HOME/bin:$PATH"
BUILD_TOOLS_DIR="$ANDROID_HOME/build-tools/$ANDROID_BUILD_TOOLS"

die() { echo "ERROR: $*" >&2; exit 1; }

# Run Godot, show its output, and fail on errors even when Godot exits with 0.
run_godot() {
  local log status=0
  log="$(mktemp)"
  "$GODOT_BIN" --headless --path "$GAME_DIR" "$@" 2>&1 | tee "$log" || status=$?
  if grep -qE 'SCRIPT ERROR|Parse Error|Failed to load script' "$log"; then
    echo "Godot printed script errors (see above)." >&2
    status=1
  fi
  rm -f "${log:?}"
  return "$status"
}
