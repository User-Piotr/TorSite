#!/bin/sh
# nginx does not unlink a pre-existing unix socket: bind() returns EADDRINUSE
# and it exits 1, so a sock surviving an unclean stop wedges the container in a
# restart loop. The hardened image has no /docker-entrypoint.d, so the cleanup
# is the entrypoint. Nothing else listens here, so a leftover is always stale.

set -eu

SOCK="${NGINX_SOCKET:-/run/app/sock}"

if [ -S "$SOCK" ]; then
    echo "nginx-entrypoint: removing stale socket $SOCK"
    rm -f "$SOCK"
fi

exec nginx -g 'daemon off;'
