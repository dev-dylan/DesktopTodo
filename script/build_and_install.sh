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
PROJECT_PATH="$ROOT_DIR/DesktopTodo.xcodeproj"
SCHEME="DesktopTodo"
APP_NAME="DesktopTodo"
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

stop_running_app() {
  if pgrep -x "$APP_NAME" >/dev/null 2>&1; then
    echo "Stopping running $APP_NAME..."
    osascript -e "tell application \"$APP_NAME\" to quit" >/dev/null 2>&1 || true

    for _ in {1..10}; do
      if ! pgrep -x "$APP_NAME" >/dev/null 2>&1; then
        break
      fi
      sleep 0.5
    done

    if pgrep -x "$APP_NAME" >/dev/null 2>&1; then
      pkill -x "$APP_NAME" >/dev/null 2>&1 || true
    fi
  fi
}

stop_running_app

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

echo "Installing app to $INSTALL_DIR..."
mkdir -p "$INSTALL_DIR"
rm -rf "$INSTALL_APP"
/usr/bin/ditto "$BUILT_APP" "$INSTALL_APP"

echo "Installed: $INSTALL_APP"

if [[ "$OPEN_AFTER_INSTALL" -eq 1 ]]; then
  echo "Launching installed app..."
  /usr/bin/open "$INSTALL_APP"
fi
