#!/bin/sh
# Rewrite Brewfile.<profile> from what is installed on this Mac.
#
# Brewfile           shared by every Mac; never edited here
# Brewfile.<profile> work or personal; rewritten here with everything
#                    installed that is not in Brewfile or Brewfile.local
# Brewfile.local     this Mac only, ignored by git; never edited here
#
# Afterwards it lists what needs a decision by hand: shared entries not
# installed here, and entries that are in both profile files.
set -eu
export LC_ALL=C # byte-order sorting, same on every Mac

cd "$(dirname "$0")"

profile=${DOTFILES_PROFILE:-}
if [ -z "$profile" ]; then
  case "$(hostname -s)" in
    *-osx) profile=work ;;
    *) profile=personal ;;
  esac
fi
case "$profile" in
  work) other=personal ;;
  personal) other=work ;;
  *) echo "unknown profile: $profile" >&2; exit 1 ;;
esac
local_file=Brewfile.local

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Skip package managers this Mac does not have, so the dump does not fail.
skip="--no-go --no-cargo"
command -v kubectl-krew >/dev/null 2>&1 || skip="$skip --no-krew"
command -v uv >/dev/null 2>&1 || skip="$skip --no-uv"
command -v npm >/dev/null 2>&1 || skip="$skip --no-npm"
command -v mas >/dev/null 2>&1 || skip="$skip --no-mas"
command -v code >/dev/null 2>&1 || skip="$skip --no-vscode"

# shellcheck disable=SC2086 # $skip is a list of flags
HOMEBREW_NO_AUTO_UPDATE=1 brew bundle dump --force $skip --file="$tmp/installed"

# Print each entry as `kind "name"<TAB>line`, without comments or Ruby code.
# App Store apps are keyed by id too: two apps can share a name.
entries() {
  [ -f "$1" ] || return 0
  sed -n -E 's/^((tap|brew|cask|mas|vscode|npm|uv|krew|go|cargo) "[^"]+"(, id: [0-9]+)?).*/\1	&/p' "$1"
}
keys() { entries "$1" | cut -f1 | sort -u; }

entries "$tmp/installed" | grep -v -E '^tap "homebrew/' | sort -t '	' -k1,1 >"$tmp/installed.tsv"

# Homebrew can't install disabled packages, so they don't belong in a Brewfile
# even while an old copy is still installed here.
: >"$tmp/disabled"
if command -v jq >/dev/null 2>&1; then
  HOMEBREW_NO_AUTO_UPDATE=1 brew info --json=v2 --installed |
    jq -r '(.formulae[] | select(.disabled) | "brew \"\(.full_name)\""),
           (.casks[] | select(.disabled) | "cask \"\(.full_token)\"")' |
    sort -u >"$tmp/disabled"
fi
if [ -s "$tmp/disabled" ]; then
  echo "Installed but disabled in Homebrew, left out of every Brewfile:"
  sed 's/^/  /' "$tmp/disabled"
  echo
fi

{ keys Brewfile; keys "$local_file"; cat "$tmp/disabled"; } | sort -u >"$tmp/elsewhere"

# Everything installed that the shared and local files don't already cover:
# taps first, then the rest, each sorted.
{
  printf '# Packages for %s Macs only; loaded by packages/Brewfile.\n' "$profile"
  printf '# Rewritten by packages/generate.sh on a %s Mac.\n' "$profile"
  awk -F '\t' 'NR == FNR { skip[$0] = 1; next } !($1 in skip) { print $2 }' \
    "$tmp/elsewhere" "$tmp/installed.tsv" >"$tmp/body"
  grep '^tap ' "$tmp/body" | sort || true
  grep -v '^tap ' "$tmp/body" | sort || true
} >"$tmp/profile"

if [ -f "Brewfile.$profile" ] && cmp -s "$tmp/profile" "Brewfile.$profile"; then
  echo "Brewfile.$profile: no changes"
else
  [ -f "Brewfile.$profile" ] && diff -u "Brewfile.$profile" "$tmp/profile" || true
  mv "$tmp/profile" "Brewfile.$profile"
  echo "Brewfile.$profile: rewritten"
fi

cut -f1 "$tmp/installed.tsv" | sort -u >"$tmp/installed.keys"
missing=$(keys Brewfile | grep -v '^tap ' | comm -23 - "$tmp/installed.keys")
if [ -n "$missing" ]; then
  echo
  echo "In Brewfile (shared) but not installed here; move to Brewfile.$other or delete:"
  echo "$missing" | sed 's/^/  /'
fi

both=$(comm -12 "$(keys "Brewfile.$profile" >"$tmp/a" && echo "$tmp/a")" \
  "$(keys "Brewfile.$other" >"$tmp/b" && echo "$tmp/b")" | grep -v '^tap ' || true)
if [ -n "$both" ]; then
  echo
  echo "In both Brewfile.$profile and Brewfile.$other; move to Brewfile (shared):"
  echo "$both" | sed 's/^/  /'
fi
