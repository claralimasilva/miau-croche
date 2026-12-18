#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

# Keep GitHub Actions, local verification, and Vercel on the same SDK.
if ! command -v flutter >/dev/null 2>&1; then
  sdk="$PWD/.vercel-flutter"
  if [[ ! -x "$sdk/bin/flutter" ]]; then
    git clone --depth 1 --branch 3.50.3 https://github.com/flutter/flutter.git "$sdk"
  fi
  export PATH="$sdk/bin:$PATH"
fi

export FLUTTER_SUPPRESS_ANALYTICS=true
flutter pub get
flutter build web --release --no-pub --base-href / --no-web-resources-cdn
