# GNU findutils 4.8.0 for SCO OpenServer 5

A working build of [GNU findutils 4.8.0](https://www.gnu.org/software/findutils/)
(January 2021) for **SCO OpenServer 5.0.7**. Provides `gfind`, `gxargs`,
`glocate`, `gupdatedb` — `g`-prefixed so they don't shadow SCO's stock
`/bin/find` and `/bin/xargs`.

```
$ gfind --version
find (GNU findutils) 4.8.0

$ gfind /etc -mtime -7 -name '*.conf'           # files modified in last 7 days
$ gfind . -size +1M -printf '%p %s\n'           # files >1MB with size
$ gfind /var/log -name '*.log' -print0 | gxargs -0 wc -l
$ gfind /tmp -newer /etc/passwd -delete         # safe deletion
```

## Why?

SCO's `/bin/find` is the original SVR4 find — no `-printf`, `-print0`,
`-regex`, `-mtime` with units beyond plain days, no `-newermt`. Stock
`xargs` lacks `-0`/`-r`/`-I` proper. Most modern shell idioms break.

GNU findutils gives you the full toolkit:

- `gfind -printf` — format output any way you like (`%p`, `%s`, `%T@`, `%M`)
- `gfind -print0` paired with `gxargs -0` — handle filenames with spaces/newlines safely
- `gfind -regex` / `-iregex` — regex matching (basic, extended, awk, posix)
- `gfind -newer{,m,a,c}{m,a,c,t}` — granular time comparison
- `gfind -delete` — built-in deletion (no spawn-per-file via `-exec rm`)
- `glocate` + `gupdatedb` — fast filesystem index
- `gxargs -r` — don't run with empty input
- `gxargs -I {}` — substitute filename anywhere in command

## Install

> **Fresh SCO box?** Install [curl with TLS](https://github.com/scoexpert/curl-7.88.1-for-SCO-OpenServer-5)
> and [GNU tar](https://github.com/scoexpert/Tar-1.34-for-SCO-OpenServer-5) first.
> OpenServer's own `tar` cannot read a gzipped archive in one step.

### As a native package

`findutils-4.8.0-vols.tar.gz` on the
[releases page](https://github.com/scoexpert/Findutils-4.8.0-for-SCO-OpenServer-5/releases)
is a **VOLs distribution**, the format OpenServer's own `custom`(ADM) and
Software Manager install.

Unpack it and copy the `VOL.000.*` files to the box, into any directory, then:

```sh
/etc/custom -i -z /tmp/findutils-vols -p Scoexpert:GFIND
gfind --version
```

It installs to `/opt/K/Scoexpert/GFIND/4.8.0/` and exports `gfind`, `gxargs`,
`glocate`, `gupdatedb`, the `gfrcode` helper and the manual pages to
`/usr/local`, which is on the stock `PATH`. The info manuals are kept under
the component root and are read with
`info -f /opt/K/Scoexpert/GFIND/4.8.0/share/info/find.info`.

Because it is registered software, you also get:

```sh
/etc/custom -p Scoexpert:GFIND -l          # every file it owns
/etc/custom -p Scoexpert:GFIND -v strict   # verify mode, owner, size, checksum
/etc/custom -p Scoexpert:GFIND -r          # remove it, symlinks included
```

`custom` lives at `/etc/custom` and is not on the default `PATH` in a
non-login shell, so use the full path in scripts.

### By hand

```sh
# On the SCO box:
/usr/local/bin/curl -LO https://github.com/scoexpert/Findutils-4.8.0-for-SCO-OpenServer-5/releases/download/v1.1.0/findutils-4.8.0-sco.tar.gz
gtar xzf findutils-4.8.0-sco.tar.gz
mv install /usr/local/findutils-4.8.0
PATH=/usr/local/findutils-4.8.0/bin:$PATH
export PATH
```

`PATH` is set in two statements because OpenServer's `/bin/sh` is the original
Bourne shell, whose `export` takes names only: `export PATH=...` fails there
with `is not an identifier`. Both statements work in every shell.

To use `find`/`xargs` instead of the g-prefixed names, alias in
`~/.profile`:

```sh
alias find=gfind
alias xargs=gxargs
alias locate=glocate
```

That needs `ksh` or `bash`. The Bourne shell has no `alias` at all, and it is
root's login shell on a stock box.

### Using locate

`gupdatedb` builds the database and `glocate` searches it, but **`glocate`
must be told where the database is**:

```sh
gupdatedb --localpaths=/u1
glocate -d /opt/K/Scoexpert/GFIND/4.8.0/var/locatedb somefile
```

or set it once:

```sh
LOCATE_PATH=/opt/K/Scoexpert/GFIND/4.8.0/var/locatedb
export LOCATE_PATH
glocate somefile
```

For the by-hand install the database is at
`/usr/local/findutils-4.8.0/var/locatedb` instead.

`glocate` carries a default database path compiled in at build time, and it
is the build tree's, so a bare `glocate` searches a file that does not exist
and silently finds nothing. A single binary cannot carry a correct default
for both the package root and the by-hand prefix, so the path is given
explicitly here instead. `gfind` and `gxargs` need no paths and are
unaffected.

## Building from source

```sh
cd findutils-sco
./build.sh
```

Or with a non-default GCC:

```sh
GCC=/path/to/gcc-3.4 ./build.sh
```

### What the patches do

`patches/findutils-4.8.0-sco.patch` is a 53-line diff with four hunks:

1. **`gl/lib/unistd.in.h`** — skip gnulib's `gethostname` redeclaration
   (gnulib uses `size_t`, SCO has `int`). Same fix as our other gnulib-
   based builds.
2. **`gl/lib/getprogname.c`** — `#error` → `return "?"` for unrecognised
   OSes.
3. **`gl/lib/gethostname.c`** — match SCO's `int len` signature.
4. **`lib/buildcmd.c`** — suppress an unconditional `#error` block that
   fires when `NCARGS` is defined but `ARG_MAX` isn't (which happens on
   SCO). The code path it gates is correct and fine; the error message
   just wants you to confirm before running. We confirm by removing it.

Note that gnulib in findutils lives in `gl/lib/`, not `lib/` —
findutils' own library code is in `lib/`. Our patches target both.

## Repository layout

```
patches/
  findutils-4.8.0-sco.patch   53 lines, 4 hunks
build.sh                      Native-build script (run on SCO)
LICENSE                       MIT (covers patch + build script)
README.md                     This file
```

The prebuilt 430 KB tarball ships via the
**[Releases](../../releases)** page.

## License

GNU findutils is © Free Software Foundation, distributed under
[GPLv3+](https://www.gnu.org/licenses/gpl-3.0.html). The prebuilt
binaries are unmodified upstream findutils 4.8.0 with the patches in
this repo applied. The patches and build script are released under MIT.

## See also

- [curl-7.88.1 for SCO](https://github.com/scoexpert/curl-7.88.1-for-SCO-OpenServer-5)
  — the natural first install on a fresh SCO box.
- [GNU coreutils 8.32 for SCO](https://github.com/scoexpert/Coreutils-8.32-for-SCO-OpenServer-5),
  [GNU grep 3.7 for SCO](https://github.com/scoexpert/Grep-3.7-for-SCO-OpenServer-5),
  [GNU gawk 5.1.1 for SCO](https://github.com/scoexpert/Gawk-5.1.1-for-SCO-OpenServer-5)
  — sibling builds.
- [More SCO OpenServer 5 binaries](https://scoexpert.com/guides/sco-openserver-5-binaries/)
  — the hub.
