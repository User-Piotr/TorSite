#!/bin/sh
# nginx never unlinks a pre-existing unix listening socket: bind() returns
# EADDRINUSE, the master retries 5 times and exits 1. ./shared is a bind mount,
# so a sock left behind by an unclean stop (SIGKILL past the grace period, host
# reset, OOM) survives and wedges the container into a permanent restart loop.
#
# This container is the only process that ever listens on the socket, so a file
# present at entrypoint time is always stale by definition.

set -eu

SOCK=/run/app/sock

if [ -S "$SOCK" ]; then
    echo "$0: removing stale socket $SOCK"
    rm -f "$SOCK"
fi
