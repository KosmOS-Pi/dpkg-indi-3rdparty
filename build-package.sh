#! /bin/bash

# exit on error
set -e

# -------------------------- set maintainer --------------------------------------
# Replace the maintainer in the Source stanza of a debian/control file.
# The original maintainer is kept in XSBC-Original-Maintainer, the original
# Uploaders are dropped. Uploaders is written only if KOSMOS_UPLOADERS is set.
# Idempotent: a control that already has XSBC-Original-Maintainer is left as is.
KOSMOS_MAINTAINER='KosmOS Packaging Team <packages@kosmos-pi.org>'

set_maintainer() {   # <control file>
	local control=$1
	[ -f "$control" ] || { echo "ERROR: $control not found" >&2; return 1; }
	if grep -qi '^XSBC-Original-Maintainer:' "$control"; then
		return 0
	fi
	awk -v maint="$KOSMOS_MAINTAINER" -v upl="${KOSMOS_UPLOADERS:-}" '
		stanza == 0 {
			if ($0 ~ /^[ \t]*$/) { if (seen) stanza = 1; print; next }
			if (skip && $0 ~ /^[ \t]/) next      # continuation of a dropped field
			skip = 0
			if ($0 !~ /^#/) seen = 1
			low = tolower($0)
			if (low ~ /^maintainer:/) {
				orig = $0; sub(/^[^:]*:[ \t]*/, "", orig)
				print "Maintainer: " maint
				print "XSBC-Original-Maintainer: " orig
				if (upl != "") print "Uploaders: " upl
				found = 1; skip = 1; next
			}
			if (low ~ /^uploaders:/) { skip = 1; next }
		}
		{ print }
		END { if (!found) exit 2 }
	' "$control" > "$control.tmp" \
		|| { rm -f "$control.tmp"; echo "ERROR: no Maintainer field in $control" >&2; return 1; }
	mv "$control.tmp" "$control"
}
# ------------------------------------------------------------------------------


PKG=$1
: "${OUT_DIR:?OUT_DIR is not set}"
LOCALREPO="${LOCALREPO:-/tmp/localrepo}"

[ -z "$PKG" ] && {
    echo "ERROR: missing package name"
    exit 1
}

echo "############################ $PKG ##############################"
PKGDIR=build-$PKG
[ -d $PKGDIR ] && rm -rf $PKGDIR

# Prepare folders
mkdir $PKGDIR
cp -r $PKG $PKGDIR
cp -r debian/$PKG $PKGDIR/debian
cp -r cmake_modules $PKGDIR
cp -r cmake_modules $PKGDIR/$PKG/

bash ../set-version.sh "$PKG" "$PKGDIR/debian/changelog"

set_maintainer "$PKGDIR/debian/control"

# entering package build folder
pushd $PKGDIR

# checking build dependencies
TOINST=''
echo ">>>>> Checking deps for $PKG"
if [ -f debian/control ]; then
    for DEP in $( dpkg-checkbuilddeps debian/control 2>&1 | cut -d: -f4 ); do
        # add only if it's available (Debian, Raspberry Pi OS or local repo)
        [ "$DEP" = "|" ] && continue
        if apt-cache show $DEP > /dev/null 2>&1; then
            TOINST="$TOINST $DEP"
        fi
    done
fi

if [ "$TOINST" ]; then
    apt-get -y install $TOINST
else
    echo ">>>>> Nothing to be installed"
fi

chmod 755 debian/rules
fakeroot debian/rules binary

# exiting package build folder
popd

ls *.deb > /dev/null 2>&1 || { echo "ERROR: $PKG produced no .deb"; exit 1; }

# Make the new packages visible to the next builds through the local repo
# (no dbgsym). Nothing is installed here: apt installs only what a later
# build asks for in its Build-Depends.
for f in *.deb; do
    case "$f" in
        *-dbgsym_*|*-dbg_*) ;;
        *) cp "$f" "$LOCALREPO"/ ;;
    esac
done
( cd "$LOCALREPO" && dpkg-scanpackages . /dev/null > Packages )
# Refresh only the local source: no network
apt-get update -qq \
    -o Dir::Etc::sourcelist=sources.list.d/localrepo.list \
    -o Dir::Etc::sourceparts=- \
    -o APT::Get::List-Cleanup=0

# move just compiled packages to the output folder
mv *.deb "$OUT_DIR"/

# clean up
rm -rf $PKGDIR
