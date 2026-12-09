#!/bin/bash
# Prepend a KosmOS block to the changelog of a package of indi-3rdparty.
# Usage: set-version.sh <package> <changelog> [--meta]
#   driver: X[+pK]+kosmos-N~deb13   (X, K, N from versions.tsv)
#   --meta: <INDI>+kosmos-N~deb13
# Env: INDI_VERSION  tag of indi-3rdparty (ex. v2.2.5)
#      VERSIONS      path of versions.tsv
#      INDI_SRC      clone of indi-3rdparty checked out at the tag, with history
#      KOSMOS_MAINTAINER  optional, "Name <email>"
# NOT TESTED.
set -euo pipefail
die() { echo "ERROR: $*" >&2; exit 1; }

[ $# -ge 2 ] && [ $# -le 3 ] || die "Usage: $0 <package> <changelog> [--meta]"
pkg=$1; chlog=$2; mode=${3:-driver}
: "${INDI_VERSION:?INDI_VERSION is not set}"
: "${VERSIONS:?VERSIONS is not set}"
: "${INDI_SRC:?INDI_SRC is not set}"
MAINT=${KOSMOS_MAINTAINER:-KosmOS Packaging Team <packages@kosmos-pi.org>}
indi=${INDI_VERSION#v}
[ -f "$chlog" ] || die "$chlog not found"
[ -f "$VERSIONS" ] || die "$VERSIONS not found"

src=$(head -n 1 "$chlog" | sed -nE 's/^([^ ]+) \(.*/\1/p')
[ -n "$src" ] || die "$pkg: cannot read the source name from $chlog"

x=""; k=""; r=""
while IFS=$'\t' read -r n vx vk vr _; do
	case "$n" in ''|'#'*) continue ;; esac
	if [ "$n" = "$pkg" ]; then x=$vx; k=$vk; r=$vr; break; fi
done < "$VERSIONS"

if [ "$mode" = "--meta" ]; then
	N=1
	[ -n "$x" ] && [ "$x" = "$indi" ] && [[ "$r" =~ ^[0-9]+$ ]] && N=$r
	new="$indi+kosmos-$N~deb13"
	body="  * Built from indi-3rdparty $INDI_VERSION."
else
	[ -n "$x" ] || die "$pkg: not in $VERSIONS"
	[[ "$x" =~ ^[0-9][0-9A-Za-z.]*$ && "$k" =~ ^[0-9]+$ && "$r" =~ ^[0-9]+$ ]] \
		|| die "$pkg: invalid line in $VERSIONS (X='$x' K='$k' N='$r')"
	core=$x
	[ "$k" -gt 0 ] && core="$x+p$k"
	new="$core+kosmos-$r~deb13"
	hash=$(git -C "$INDI_SRC" log -1 --format=%h "$INDI_VERSION^{commit}" -- "$pkg" "debian/$pkg")
	[ -n "$hash" ] || die "$pkg: no commit found (shallow clone?)"
	body="  * Built from indi-3rdparty $INDI_VERSION.
  * Last commit touching the driver: $hash."
fi

date=$(git -C "$INDI_SRC" log -1 --format=%cD "$INDI_VERSION^{commit}")
[ -n "$date" ] || die "cannot read the date of $INDI_VERSION"

tmp=$(mktemp)
{
	printf '%s (%s) trixie; urgency=medium\n\n%s\n\n -- %s  %s\n\n' \
		"$src" "$new" "$body" "$MAINT" "$date"
	cat "$chlog"
} > "$tmp"
cat "$tmp" > "$chlog"; rm -f "$tmp"

got=$(dpkg-parsechangelog -l "$chlog" -S Version)
[ "$got" = "$new" ] || die "$pkg: changelog says '$got', expected '$new'"
echo "version: $pkg -> $new"
