#!/bin/sh
# Builds Kadr for Apple silicon and Intel and zips it for a release.
#
# The first run makes a certificate and keeps it in a keychain of its own. Hold on to that keychain:
# macOS ties the screen recording permission to the certificate, and with another one everybody
# would have to give the permission again after an update.
set -eu

cd "$(dirname "$0")"
keychain=$HOME/Library/Keychains/kadr-release.keychain-db
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

make_certificate() {
  cat > "$work/certificate.conf" <<'END'
[req]
prompt = no
distinguished_name = name
x509_extensions = usage
[name]
CN = Kadr
[usage]
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
END
  /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 9131 -config "$work/certificate.conf" \
    -keyout "$work/key.pem" -out "$work/certificate.pem"
  /usr/bin/openssl pkcs12 -export -inkey "$work/key.pem" -in "$work/certificate.pem" \
    -out "$work/certificate.p12" -passout pass:kadr
  security create-keychain -p '' "$keychain"
  security import "$work/certificate.p12" -k "$keychain" -P kadr -T /usr/bin/codesign
  security set-key-partition-list -S apple-tool:,apple: -k '' "$keychain" >/dev/null
}

[ -f "$keychain" ] || make_certificate
security unlock-keychain -p '' "$keychain"

xcodebuild -quiet -project Kadr.xcodeproj -scheme Kadr -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath "$work" build

app=$work/Build/Products/Release/Kadr.app
# The debug symbols name the folders of this Mac.
strip -S "$app/Contents/MacOS/Kadr" 2>/dev/null
codesign --force --options runtime --keychain "$keychain" --sign Kadr "$app"

mkdir -p build
rm -f build/Kadr.zip
# With extended attributes in the zip, unpacking it with anything but Finder breaks the signature.
ditto -c -k --norsrc --keepParent "$app" build/Kadr.zip
echo "$(pwd)/build/Kadr.zip"
