#!/bin/sh
# Build the VOLs distribution for GNU findutils 4.8.0 on SCO OpenServer 5.
#
# Runs ON THE SCO BOX, where CDMT lives. Needs
# prebuilt/findutils-4.8.0-sco.tar.gz, which is gitignored and comes from the
# releases page.
#
#   MKVOL=/u1/mkvol.sh sh vols/build-vols.sh
#
# Written for the original Bourne shell: backticks, no $(...).

# Root's umask on the build box is 0077, and a non-login shell never reads
# /etc/profile, where SCO sets it to 022. Anything built and tarred here comes
# out unreadable to every user but root unless this is set.
umask 022

VERSION=4.8.0
CODE=GFIND
VENDOR=Scoexpert
ROOT=/opt/K/$VENDOR/$CODE/$VERSION

MKVOL=${MKVOL:-/u1/mkvol.sh}
OUT=${OUT:-/u1/vols/$CODE}
STAGE=${STAGE:-/u1/stage/findutils}

here=`dirname $0`
REPO=`cd $here/.. && pwd`

[ -f "$MKVOL" ] || { echo "build-vols.sh: no mkvol.sh at $MKVOL (set \$MKVOL)" >&2; exit 1; }
TARBALL=$REPO/prebuilt/findutils-4.8.0-sco.tar.gz
[ -f "$TARBALL" ] || { echo "build-vols.sh: $TARBALL missing" >&2; exit 1; }

rm -rf $STAGE $STAGE.export
mkdir -p `dirname $STAGE`
cd `dirname $STAGE` || exit 1
gzip -dc $TARBALL | tar xf - || { echo "build-vols.sh: unpack failed" >&2; exit 1; }
mv install `basename $STAGE`
cd $STAGE || exit 1

# build.sh configured findutils with --prefix pointing at its own build
# directory, so gupdatedb's LOCATE_DB, LIBEXECDIR and BINDIR defaults are all
# baked as /findutils/install/...,
# a path that exists on no machine. Repoint them at the component root.
# gfind and gxargs need no paths and are unaffected; glocate carries the same
# stale path compiled in and cannot be corrected without a rebuild, which is
# why the README tells you to pass -d or set LOCATE_DB.
if [ -f bin/gupdatedb ]; then
	sed -e "s|/findutils/install|$ROOT|g" \
		bin/gupdatedb > bin/gupdatedb.new && mv bin/gupdatedb.new bin/gupdatedb
	chmod 0755 bin/gupdatedb
	grep "/findutils/install" bin/gupdatedb > /dev/null && {
		echo "build-vols.sh: a build-tree path survives in gupdatedb" >&2; exit 1; }

	# gupdatedb is "#! /bin/sh" and traps by signal name. OpenServer's
	# /bin/sh is the original Bourne shell, whose trap takes signal
	# NUMBERS only: "trap ... HUP TERM" fails outright with
	# "HUP: bad number" and the script stops before it builds anything.
	# Numbers work in every shell, so they are the portable fix; ksh
	# would accept the names but changing the shebang is the larger
	# change for the same result.
	sed -e "s|^trap \(.*\) HUP TERM$|trap \1 1 15|" \
		bin/gupdatedb > bin/gupdatedb.new && mv bin/gupdatedb.new bin/gupdatedb
	chmod 0755 bin/gupdatedb
	grep -E "^trap .* HUP" bin/gupdatedb > /dev/null && {
		echo "build-vols.sh: a trap still uses signal names" >&2; exit 1; }

	# Two more faults in the same script, both from the machine that
	# generated the upstream build files rather than from our build.
	#
	# It calls sort by an absolute path, /asottile/prefix/bin/sort, which
	# exists nowhere, so the script dies with "not found" and leaves a
	# 10-byte database behind. Call it by name and let PATH find
	# OpenServer's /bin/sort.
	#
	# It also uses "sort -z", which OpenServer's sort has not got, with
	# -print0 and frcode -0 to match. findutils already ships the
	# NUL-free path in the else branch of the same if, which is what its
	# configure picks on a platform whose sort lacks -z, so select that
	# branch instead of inventing one. The cost is upstream's documented
	# one: a file name containing a newline is not handled.
	sed -e "s|/asottile/prefix/bin/sort|sort|g" \
	    -e "s|^if true\$|if false|" \
		bin/gupdatedb > bin/gupdatedb.new && mv bin/gupdatedb.new bin/gupdatedb
	chmod 0755 bin/gupdatedb
	grep "asottile" bin/gupdatedb > /dev/null && {
		echo "build-vols.sh: the baked sort path survives" >&2; exit 1; }
	grep "^if false\$" bin/gupdatedb > /dev/null || {
		echo "build-vols.sh: the NUL-free sort branch was not selected" >&2; exit 1; }
fi

# var/ holds the locate database once gupdatedb has been run. It ships empty.
mkdir -p var

# Public: the four commands, the helper under libexec, and the manual pages.
# share/info is kept under the component root, because share/info/dir is a
# shared index that would collide with the next package to ship one.
find ./bin -type f -print | sort >  $STAGE.export
find ./libexec -type f -print | sort >> $STAGE.export
find ./share/man -type f -print | sort >> $STAGE.export

/bin/sh $MKVOL \
	-c $CODE \
	-V $VERSION \
	-v $VENDOR \
	-t $STAGE \
	-e $STAGE.export \
	-o $OUT \
	-D findutils \
	-d "Scoexpert GNU find and xargs"
