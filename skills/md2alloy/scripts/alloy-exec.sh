#!/usr/bin/env bash
# Execute every command (check/run) in an .als file headlessly.
# Usage: alloy-exec.sh <file.als>
# Output: prints the per-command result table; artifacts land in
#         <dir-of-file>/<basename-without-.als>/ (receipt.json + solution *.md).
set -euo pipefail

FILE="${1:?usage: alloy-exec.sh <file.als>}"
JAR="${MD2ALLOY_JAR:-$(cd "$(dirname "$0")/.." && pwd)/.alloy/alloy.jar}"

[ -f "$JAR" ] || { echo "missing $JAR — run bin/fetch-alloy.sh" >&2; exit 1; }
[ -f "$FILE" ] || { echo "no such file: $FILE" >&2; exit 1; }

cd "$(dirname "$FILE")"
# Alloy refuses to write into a non-empty output dir; clear the prior run so
# re-invocation is idempotent (the dir is <basename-without-.als>/).
OUTDIR="$(basename "${FILE%.als}")"
[ -d "$OUTDIR" ] && rm -rf "$OUTDIR"
# Tee stdout+stderr to a sibling log so the summarizer can surface Alloy's
# `Warnings` block (receipt.json omits it). pipefail keeps java's exit status.
java -jar "$JAR" exec "$(basename "$FILE")" 2>&1 | tee "${OUTDIR}.log"
