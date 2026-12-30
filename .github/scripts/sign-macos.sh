#!/usr/bin/env bash
set -euo pipefail
umask 077

: "${APPLE_CERTIFICATE_P12_BASE64:?Certificat Developer ID Application manquant}"
: "${APPLE_CERTIFICATE_PASSWORD:?Mot de passe du PKCS#12 manquant}"
: "${APPLE_NOTARY_KEY_BASE64:?Clé privée App Store Connect manquante}"
: "${APPLE_NOTARY_KEY_ID:?Identifiant de clé App Store Connect manquant}"
: "${APPLE_NOTARY_ISSUER_ID:?Identifiant d’émetteur App Store Connect manquant}"

work=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/busstation4-sign.XXXXXXXX")
keychain="$work/signing.keychain-db"
cleanup() {
  if [[ -e "$keychain" ]]; then
    xargs security list-keychains -d user -s < "$work/search-list" || true
    security delete-keychain "$keychain" || true
  fi
  rm -rf "$work"
}
trap cleanup EXIT

ditto -x -k build/macos/BusStation4.zip "$work/export"
apps=("$work/export/"*.app)
if [[ ${#apps[@]} -ne 1 || ! -d "${apps[0]}" ]]; then
  echo "L’export doit contenir une seule application à la racine du ZIP." >&2
  exit 1
fi
app=${apps[0]}
main=$(plutil -extract CFBundleExecutable raw "$app/Contents/Info.plist")
for arch in arm64 x86_64; do
  lipo "$app/Contents/MacOS/$main" -verify_arch "$arch"
  lipo "$app/Contents/Frameworks/libterrain.dylib" -verify_arch "$arch"
done

printf '%s' "$APPLE_CERTIFICATE_P12_BASE64" | base64 -D > "$work/certificate.p12"
printf '%s' "$APPLE_NOTARY_KEY_BASE64" | base64 -D > "$work/notary.p8"
unset APPLE_CERTIFICATE_P12_BASE64 APPLE_NOTARY_KEY_BASE64
password=$(openssl rand -hex 32)
security list-keychains -d user > "$work/search-list"
security create-keychain -p "$password" "$keychain"
security set-keychain-settings -lut 3600 "$keychain"
security unlock-keychain -p "$password" "$keychain"
security import "$work/certificate.p12" -f pkcs12 -k "$keychain" -P "$APPLE_CERTIFICATE_PASSWORD" -T /usr/bin/codesign
unset APPLE_CERTIFICATE_PASSWORD
security set-key-partition-list -S apple-tool:,apple: -k "$password" "$keychain" > /dev/null
xargs security list-keychains -d user -s "$keychain" < "$work/search-list"
identity=$(security find-identity -v -p codesigning "$keychain" | awk '/"Developer ID Application: / {print $2}')
if [[ ! "$identity" =~ ^[[:xdigit:]]{40}$ ]]; then
  echo "Le PKCS#12 doit contenir une seule identité Developer ID Application valide et sa clé privée." >&2
  exit 1
fi

# Signer les Mach-O et les bundles imbriqués de l’intérieur vers l’extérieur.
sign=(codesign --force --timestamp --options runtime --keychain "$keychain" --sign "$identity")
find "$app/Contents" -depth \( -type f -o \( -type d \( -name '*.framework' -o -name '*.app' -o -name '*.xpc' -o -name '*.appex' -o -name '*.plugin' -o -name '*.bundle' \) \) \) -print0 > "$work/items"
while IFS= read -r -d '' item; do
  if [[ "$item" == "$app/Contents/MacOS/$main" ]]; then continue; fi
  if [[ -d "$item" || "$(file -b "$item")" == *Mach-O* ]]; then "${sign[@]}" "$item"; fi
done < "$work/items"
"${sign[@]}" "$app"
codesign --verify --deep --strict --all-architectures --verbose=2 "$app"

ditto -c -k --sequesterRsrc --keepParent "$app" "$work/submission.zip"
auth=(--key "$work/notary.p8" --key-id "$APPLE_NOTARY_KEY_ID" --issuer "$APPLE_NOTARY_ISSUER_ID")
result="$work/notary.json"
if ! xcrun notarytool submit "$work/submission.zip" "${auth[@]}" --wait --timeout 45m --output-format json > "$result" ||
   ! jq -e '.status == "Accepted"' "$result" > /dev/null; then
  cat "$result" >&2
  if submission=$(jq -er '.id' "$result"); then
    xcrun notarytool log "$submission" "${auth[@]}" >&2 || true
  fi
  exit 1
fi
xcrun stapler staple "$app"

# Vérifier la copie effectivement distribuée, avec son ticket après décompression.
ditto -c -k --sequesterRsrc --keepParent "$app" "$work/final.zip"
ditto -x -k "$work/final.zip" "$work/verify"
shipped="$work/verify/${app##*/}"
codesign --verify --deep --strict --all-architectures --verbose=2 "$shipped"
xcrun stapler validate "$shipped"
spctl --assess --type execute --verbose=2 "$shipped"

mkdir -p build/release
mv "$work/final.zip" build/release/BusStation4-macos-universal.zip
