#!/bin/sh
set -eu
cd "$(dirname "$0")"

export CI=true
export APPLE_SIGNING_IDENTITY="Developer ID Application: KIYOHIRO KAWAMURA (5H7KW7PC7C)"
export APPLE_ID="kyorohiro@gmail.com"
export APPLE_TEAM_ID="5H7KW7PC7C"

# Set APPLE_PASSWORD in the environment for Tauri. NOTARY_PROFILE is optional for DMGs.
build=yes
if [ "${1:-}" = --notarize-only ]; then
  build=no
  shift
fi
if [ "$#" -ne 0 ]; then
  echo "Usage: $0 [--notarize-only]" >&2
  exit 2
fi

if [ "$build" = yes ] || [ -z "${NOTARY_PROFILE:-}" ]; then
  : "${APPLE_PASSWORD:?Set APPLE_PASSWORD to your Apple app-specific password}"
fi

name=$(node -p 'const c = require("./src-tauri/tauri.conf.json"); c.productName + "_" + c.version')
target_dir=${CARGO_TARGET_DIR:-src-tauri/target}
intel="$target_dir/x86_64-apple-darwin/release/bundle/dmg/${name}_x64.dmg"
arm="$target_dir/aarch64-apple-darwin/release/bundle/dmg/${name}_aarch64.dmg"

if [ "$build" = yes ]; then
  npx tauri build --target x86_64-apple-darwin --bundles app,dmg
  npx tauri build --target aarch64-apple-darwin --bundles app,dmg
fi
set -- "$intel" "$arm"
for dmg do
  codesign --verify --strict -R="anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate leaf[subject.OU] = \"$APPLE_TEAM_ID\"" "$dmg"
done

for dmg do
  echo "Checking $dmg"
  if ! xcrun stapler validate "$dmg" >/dev/null 2>&1; then
    if [ -n "${NOTARY_PROFILE:-}" ]; then
      result=$(xcrun notarytool submit "$dmg" --keychain-profile "$NOTARY_PROFILE" --wait --output-format json)
    else
      result=$(xcrun notarytool submit "$dmg" --apple-id "$APPLE_ID" --password "$APPLE_PASSWORD" --team-id "$APPLE_TEAM_ID" --wait --output-format json)
    fi
    printf '%s\n' "$result"
    # A completed submission can still be rejected by Apple.
    printf '%s' "$result" | node -e 'if (JSON.parse(require("fs").readFileSync(0,"utf8")).status !== "Accepted") process.exit(1)'
    xcrun stapler staple "$dmg"
    xcrun stapler validate "$dmg"
  fi
  spctl --assess --type open --context context:primary-signature --verbose=2 "$dmg"
done
echo "All selected DMGs passed notarization and Gatekeeper checks."
