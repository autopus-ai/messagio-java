#!/bin/sh
set -eu
# Emit a standalone library jar; build products never enter the source tree.
root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
: "${1:?Usage: sh build.sh /absolute/output/msgmcp-sdk.jar}"
case "$1" in /*.jar) ;; *) printf '%s\n' 'An absolute .jar output path is required' >&2; exit 1 ;; esac
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT HUP INT TERM
find "$root/src/main" -name '*.java' -print | sed 's/\\/\\\\/g; s/"/\\"/g; s/^/"/; s/$/"/' > "$build/sources"
javac --release 21 -g -Xlint:all -Werror -d "$build/classes" @"$build/sources"
printf 'Manifest-Version: 1.0\nAutomatic-Module-Name: dev.msgmcp.sdk\nImplementation-Version: 0.1.0\n\n' > "$build/MANIFEST.MF"
mkdir -p "$(dirname -- "$1")"
jar --create --file "$1" --date=2000-01-01T00:00:00Z --manifest "$build/MANIFEST.MF" -C "$build/classes" .
