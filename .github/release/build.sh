#!/bin/sh
# Builds io.messag:messagio-java in the Maven repository layout: jar, sources, javadoc and POM.
#   sh .github/release/build.sh <version> <layout dir>
set -eu
version=$1
layout=$2
here=$(pwd)
dir="$layout/io/messag/messagio-java/$version"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
mkdir -p "$dir"
sh build.sh "$work/messagio-java.jar"
mkdir -p "$work/extra/META-INF"
cp LICENSE "$work/extra/META-INF/LICENSE"
cp NOTICE "$work/extra/META-INF/NOTICE"
jar --update --file "$work/messagio-java.jar" -C "$work/extra" META-INF/LICENSE -C "$work/extra" META-INF/NOTICE
cp "$work/messagio-java.jar" "$dir/messagio-java-$version.jar"
jar --create --file "$dir/messagio-java-$version-sources.jar" --date=2000-01-01T00:00:00Z -C src/main/java .
find src/main/java -name '*.java' > "$work/sources"
javadoc -quiet -Xdoclint:none -d "$work/javadoc" @"$work/sources" >/dev/null
jar --create --file "$dir/messagio-java-$version-javadoc.jar" --date=2000-01-01T00:00:00Z -C "$work/javadoc" .
sed "s/@VERSION@/$version/g" "$here/pom.template.xml" > "$dir/messagio-java-$version.pom"
ls -1 "$dir"
