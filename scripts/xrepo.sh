#!/usr/bin/env sh

BASEDIR="$(cd "$( dirname "${0}" )" && pwd)"

if [ -f "$BASEDIR/xmake" ]; then
    "$BASEDIR/xmake" lua private.xrepo "$@"
else
    xmake lua private.xrepo "$@"
fi
