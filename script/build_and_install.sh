#!/bin/bash

set -euo pipefail

usage() {
  cat <<'EOF'
Usage: ./script/build_and_install.sh [--debug] [--release] [--open]

Options:
  --debug     Build the Debug configuration
  --release   Build the Release configuration (default)
  --open      Launch the installed app after copying it to /Applications
  -h, --help  Show this help message
EOF
}

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_PATH="$ROOT_DIR/DT2DoMac.xcodeproj"
SCHEME="DT2DoMac"
APP_NAME="DT2Do"
APP_BUNDLE_ID="com.zhizhi.DT2DoMac"
CONFIGURATION="Release"
OPEN_AFTER_INSTALL=0
INSTALL_DIR="${INSTALL_DIR:-/Applications}"
INSTALL_APP="$INSTALL_DIR/$APP_NAME.app"
DERIVED_DATA_PATH="$ROOT_DIR/build/DerivedData-$CONFIGURATION"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --debug)
      CONFIGURATION="Debug"
      ;;
    --release)
      CONFIGURATION="Release"
      ;;
    --open)
      OPEN_AFTER_INSTALL=1
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
  shift
done

DERIVED_DATA_PATH="$ROOT_DIR/build/DerivedData-$CONFIGURATION"
BUILT_APP="$DERIVED_DATA_PATH/Build/Products/$CONFIGURATION/$APP_NAME.app"

echo "Project: $PROJECT_PATH"
echo "Scheme: $SCHEME"
echo "Configuration: $CONFIGURATION"
echo "Install destination: $INSTALL_APP"

is_app_running() {
  pgrep -x "$APP_NAME" >/dev/null 2>&1
}

stop_running_app() {
  if ! is_app_running; then
    return 0
  fi

  echo "Stopping running $APP_NAME before install..."
  osascript -e "tell application id \"$APP_BUNDLE_ID\" to quit" >/dev/null 2>&1 || \
    osascript -e "tell application \"$APP_NAME\" to quit" >/dev/null 2>&1 || true

  for _ in {1..20}; do
    if ! is_app_running; then
      echo "$APP_NAME stopped gracefully."
      return 0
    fi
    sleep 0.5
  done

  echo "$APP_NAME is still running, forcing it to quit..."
  pkill -x "$APP_NAME" >/dev/null 2>&1 || true

  for _ in {1..10}; do
    if ! is_app_running; then
      echo "$APP_NAME stopped after force quit."
      return 0
    fi
    sleep 0.5
  done

  echo "Failed to stop running app: $APP_NAME" >&2
  exit 1
}

echo "Building $APP_NAME..."
/usr/bin/xcodebuild \
  -project "$PROJECT_PATH" \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -destination "platform=macOS" \
  -derivedDataPath "$DERIVED_DATA_PATH" \
  build

if [[ ! -d "$BUILT_APP" ]]; then
  echo "Build succeeded but app bundle was not found at: $BUILT_APP" >&2
  exit 1
fi

stop_running_app

echo "Installing app to $INSTALL_DIR..."
mkdir -p "$INSTALL_DIR"
rm -rf "$INSTALL_APP"
/usr/bin/ditto "$BUILT_APP" "$INSTALL_APP"

echo "Installed: $INSTALL_APP"

if [[ "$OPEN_AFTER_INSTALL" -eq 1 ]]; then
  echo "Launching installed app..."
  /usr/bin/open "$INSTALL_APP"
fi
