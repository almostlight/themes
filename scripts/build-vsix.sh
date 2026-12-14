#!/usr/bin/env sh
# Usage: scripts/build-vsix.sh [options passed to vsce package]
#   scripts/build-vsix.sh               # plain package, like CI
#   scripts/build-vsix.sh --pre-release # extra vsce flags are forwarded
#
# Requires Node 18+ with npx on PATH (CI uses Node 20). The packaging step is
# pinned to @vscode/vsce@3.9.2 to match CI. The .vsix is left in
# navy-gold/vscode-navy-gold/. Tagging and publishing releases stay in CI.
#
# The VSIX version is stamped with the build date as YYYY.M.D (e.g. 2026.12.14),
# because a VSIX cannot be published without a version and a fixed one never
# reaches installed users as an update. package.json keeps its own version;
# vsce is told not to rewrite it.

set -eu

EXT_DIR=navy-gold/vscode-navy-gold
VSCE=@vscode/vsce@3.9.2
THEMES='themes/navy-gold-dark-color-theme.json themes/navy-gold-light-color-theme.json'

usage() {
	sed -n '2,/^$/p' "$0" | sed 's/^#\{1,\} \{0,1\}//'
}

while [ $# -gt 0 ]; do
	case $1 in
	-h | --help) usage ; exit 0 ;;
	*) break ;;
	esac
done

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root/$EXT_DIR"

command -v node >/dev/null 2>&1 || {
	printf 'error: node not found on PATH; install Node 18+ or let GitHub Actions build the VSIX\n' >&2
	exit 1
}
command -v npx >/dev/null 2>&1 || {
	printf 'error: npx not found on PATH; install Node 18+ or let GitHub Actions build the VSIX\n' >&2
	exit 1
}

major=$(node -p 'process.versions.node.split(".")[0]')
[ "$major" -ge 18 ] || {
	printf 'error: node %s is too old, need 18+\n' "$(node -p 'process.versions.node')" >&2
	exit 1
}

version=$(node -p 'const d = new Date(); [d.getFullYear(), d.getMonth() + 1, d.getDate()].join(".")')

printf 'extension: %s\n' "$(node -p 'require("./package.json").displayName')"
printf 'version:   %s (build date; package.json still says %s)\n' "$version" \
	"$(node -p 'require("./package.json").version')"

for theme in $THEMES; do
	THEME=$theme node -e '
		const fs = require("fs");
		const file = process.env.THEME;
		const theme = JSON.parse(fs.readFileSync(file, "utf8"));
		if (!theme.colors || !theme.tokenColors) throw new Error(file + ": missing colors or tokenColors");
		console.log(file, "ok,", Object.keys(theme.colors).length, "color keys");
	'
done

if ls ./*.vsix >/dev/null 2>&1; then
	printf 'removing stale .vsix\n'
	rm -f ./*.vsix
fi

printf 'packaging with %s\n' "$VSCE"
npx --yes "$VSCE" package "$version" --no-update-package-json "$@"

printf 'artifacts:\n'
ls -l ./*.vsix
if command -v sha256sum >/dev/null 2>&1; then
	sha256sum ./*.vsix
elif command -v shasum >/dev/null 2>&1; then
	shasum -a 256 ./*.vsix
fi
