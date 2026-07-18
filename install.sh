#!/usr/bin/env bash
# Install md2alloy as a PERSONAL Claude Code skill (usable in every project).
# Copies skills/md2alloy → ~/.claude/skills/md2alloy and fetches the Alloy jar.
#
#   ./install.sh            # install / update
#   ./install.sh --uninstall
set -euo pipefail

SRC="$(cd "$(dirname "$0")" && pwd)/skills/md2alloy"
DEST="${CLAUDE_SKILLS_DIR:-$HOME/.claude/skills}/md2alloy"

if [ "${1:-}" = "--uninstall" ]; then
  rm -rf "$DEST"
  echo "removed $DEST"
  exit 0
fi

[ -d "$SRC" ] || { echo "missing $SRC — run from the repo root" >&2; exit 1; }
command -v java >/dev/null 2>&1 || echo "warning: no 'java' on PATH — install a JRE 17+ before using the skill" >&2

mkdir -p "$(dirname "$DEST")"
rm -rf "$DEST"
cp -R "$SRC" "$DEST"
# Never ship the (gitignored) jar copy; fetch fresh into the installed skill.
rm -rf "$DEST/.alloy"
"$DEST/scripts/fetch-alloy.sh"

echo
echo "installed md2alloy → $DEST"
echo "restart Claude Code, then:  /md2alloy <name> <path/to/your/docs...>"
echo "outputs land in ./alloy-specs/<name>/ in whatever project you run it from."
