#!/usr/bin/env bash
# Download the Alloy 6 dist jar into .alloy/alloy.jar (idempotent).
set -euo pipefail

VERSION="${ALLOY_VERSION:-6.2.0}"
DIR="$(cd "$(dirname "$0")/.." && pwd)/.alloy"
JAR="$DIR/alloy.jar"
URL="https://github.com/AlloyTools/org.alloytools.alloy/releases/download/v${VERSION}/org.alloytools.alloy.dist.jar"

if [ -f "$JAR" ]; then
  echo "already present: $JAR"
  exit 0
fi

mkdir -p "$DIR"
if command -v curl >/dev/null 2>&1 && curl -fsSL -o "$JAR" "$URL"; then
  :
elif command -v gh >/dev/null 2>&1; then
  gh release download "v${VERSION}" --repo AlloyTools/org.alloytools.alloy \
    --pattern 'org.alloytools.alloy.dist.jar' --dir "$DIR"
  mv "$DIR/org.alloytools.alloy.dist.jar" "$JAR"
else
  echo "need curl or gh to download $URL" >&2
  exit 1
fi

echo "downloaded: $JAR"
java -jar "$JAR" version
