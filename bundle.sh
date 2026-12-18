#!/bin/sh
set -eu
cd "$(dirname "$0")"
cargo build --release --locked
app=target/Mutmic.app
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/"
cp target/release/mutmic "$app/Contents/MacOS/"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
