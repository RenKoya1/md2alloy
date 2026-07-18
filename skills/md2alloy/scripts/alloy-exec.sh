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

# Lint: a sig/pred/fun/fact named after an Alloy reserved word parse-errors with a
# terse "Syntax error at line L", costing a failed exec round-trip. Flag it up front.
# (Non-fatal — some are legitimate elsewhere; this only checks the declared NAME.)
RW='abstract|all|and|as|assert|but|check|disj|else|exactly|extends|fact|for|fun|iden|iff|implies|in|Int|let|lone|module|no|none|not|one|open|or|pred|run|seq|set|sig|some|sum|this|univ|var|always|eventually|after|before|until|releases|since|once|historically|steps'
RW_HITS="$(grep -nE "^[[:space:]]*(one[[:space:]]+|abstract[[:space:]]+|var[[:space:]]+)*(sig|pred|fun|fact)[[:space:]]+(${RW})([[:space:]]|\[|\{|\(|\$)" "$FILE" 2>/dev/null || true)"
[ -n "$RW_HITS" ] && { echo "⚠ md2alloy lint — a declaration is named after an Alloy reserved word (will parse-error — rename it):" >&2; printf '%s\n' "$RW_HITS" | sed 's/^/    /' >&2; }

cd "$(dirname "$FILE")"
# Alloy refuses to write into a non-empty output dir; clear the prior run so
# re-invocation is idempotent (the dir is <basename-without-.als>/).
OUTDIR="$(basename "${FILE%.als}")"
[ -d "$OUTDIR" ] && rm -rf "$OUTDIR"
# Tee stdout+stderr to a sibling log so the summarizer can surface Alloy's
# `Warnings` block (receipt.json omits it). pipefail keeps java's exit status.
java -jar "$JAR" exec "$(basename "$FILE")" 2>&1 | tee "${OUTDIR}.log"
