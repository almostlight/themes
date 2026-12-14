#!/usr/bin/env sh
# Install FiraCode Nerd Font from ryanoasis/nerd-fonts.
# Usage: scripts/install-fira-code-nerd-font.sh [options]
#   --variants V1,V2   faces: FiraCodeNerdFont, FiraCodeNerdFontMono,
#                      FiraCodeNerdFontPropo (default: all three)
#   --styles S1,S2     weights: Light, Regular, Retina, Medium, SemiBold,
#                      Bold (default: all six)
#   --dest DIR         install into DIR instead of the platform font directory
#   --ref REF          git ref of ryanoasis/nerd-fonts (default: master)
#   --dry-run          list the files without downloading anything
#
# Default destinations: Linux $XDG_DATA_HOME/fonts (~/.local/share/fonts),
# macOS ~/Library/Fonts, Windows %LOCALAPPDATA%\Microsoft\Windows\Fonts.
# The upstream LICENSE is downloaded next to the fonts.

set -eu

REPO=ryanoasis/nerd-fonts
SUBDIR=patched-fonts/FiraCode
VARIANTS='FiraCodeNerdFont FiraCodeNerdFontMono'
STYLES='Regular Medium SemiBold'

REF=master
DEST=
DRY_RUN=0

die() {
	printf 'error: %s\n' "$*" >&2
	exit 1
}

usage() {
	sed -n '2,/^$/p' "$0" | sed 's/^#\{1,\} \{0,1\}//'
}

while [ $# -gt 0 ]; do
	case $1 in
	--variants) VARIANTS=$(printf '%s' "${2:?--variants needs a value}" | tr ',' ' ') ; shift 2 ;;
	--styles) STYLES=$(printf '%s' "${2:?--styles needs a value}" | tr ',' ' ') ; shift 2 ;;
	--dest) DEST=${2:?--dest needs a value} ; shift 2 ;;
	--ref) REF=${2:?--ref needs a value} ; shift 2 ;;
	--dry-run) DRY_RUN=1 ; shift ;;
	-h | --help) usage ; exit 0 ;;
	*) die "unknown option: $1 (try --help)" ;;
	esac
done

default_dest() {
	case $(uname -s) in
	MINGW* | MSYS* | CYGWIN*)
		winpath=${LOCALAPPDATA:-$HOME/AppData/Local}
		if command -v cygpath >/dev/null 2>&1; then
			winpath=$(cygpath -u "$winpath")
		fi
		printf '%s/Microsoft/Windows/Fonts' "$winpath"
		;;
	Darwin) printf '%s/Library/Fonts' "$HOME" ;;
	*) printf '%s/fonts' "${XDG_DATA_HOME:-$HOME/.local/share}" ;;
	esac
}

fetch() {
	if command -v curl >/dev/null 2>&1; then
		curl -fsSL --retry 3 -o "$2" "$1"
	elif command -v wget >/dev/null 2>&1; then
		wget -q -O "$2" "$1"
	else
		die 'need curl or wget on PATH'
	fi
}

is_truetype() {
	[ "$(od -An -tx1 -N4 "$1" | tr -d ' \n')" = '00010000' ]
}

[ -n "$DEST" ] || DEST=$(default_dest)
BASE="https://raw.githubusercontent.com/$REPO/$REF/$SUBDIR"

printf 'source:  %s\n' "$BASE"
printf 'target:  %s\n' "$DEST"

if [ "$DRY_RUN" = 1 ]; then
	for v in $VARIANTS; do
		for s in $STYLES; do
			printf 'would install: %s-%s.ttf\n' "$v" "$s"
		done
	done
	printf 'would install: LICENSE\n'
	exit 0
fi

mkdir -p "$DEST"

installed=0
for v in $VARIANTS; do
	for s in $STYLES; do
		name="$v-$s.ttf"
		tmp="$DEST/.$name.part"
		if ! fetch "$BASE/$name" "$tmp"; then
			rm -f "$tmp"
			die "download failed: $BASE/$name (bad --variants/--styles/--ref value?)"
		fi
		is_truetype "$tmp" || {
			rm -f "$tmp"
			die "not a TrueType font: $name"
		}
		mv -f "$tmp" "$DEST/$name"
		printf 'installed: %s\n' "$name"
		installed=$((installed + 1))
	done
done

fetch "$BASE/LICENSE" "$DEST/FiraCode-LICENSE"

case $(uname -s) in
Linux)
	if command -v fc-cache >/dev/null 2>&1; then
		fc-cache -f "$DEST" >/dev/null
		printf 'refreshed font cache\n'
	else
		printf 'note: fc-cache not found, run it manually to pick up the fonts\n'
	fi
	;;
MINGW* | MSYS* | CYGWIN*)
	printf 'note: per-user fonts need no admin rights; restart open apps to see them\n'
	;;
esac

printf 'done: %s faces + LICENSE in %s\n' "$installed" "$DEST"
