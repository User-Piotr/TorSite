#!/bin/sh
# nginx never unlinks a pre-existing unix listening socket: bind() returns
# EADDRINUSE, the master retries five times and exits 1. /run/app is a bind
# mount, so a sock left behind by an unclean stop (SIGKILL past the grace
# period, host reset, OOM) survives and wedges the container into a permanent
# restart loop.
#
# On the Docker Hub image this lived in /docker-entrypoint.d/. The hardened
# image runs nginx directly with no entrypoint hook directory, so the cleanup
# has to be the entrypoint. This container is the only process that ever
# listens on the socket, so a file present here is always stale.

set -eu

SOCK="${NGINX_SOCKET:-/run/app/sock}"

if [ -S "$SOCK" ]; then
    echo "nginx-entrypoint: removing stale socket $SOCK"
    rm -f "$SOCK"
fi

exec nginx -g 'daemon off;'
