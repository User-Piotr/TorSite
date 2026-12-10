#!/bin/bash

set -e # Exit on error

# Define default project name
REMOVE_IMAGE=false

# Load environment variables from .env file
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [ -f "${SCRIPT_DIR}/.env" ]; then
    set -a
    source "${SCRIPT_DIR}/.env"
    set +a
else
    echo ".env file not found at ${SCRIPT_DIR}/.env"
    exit 1
fi


while [ $# -gt 0 ]; do
    case "$1" in
    -remove | --remove-images)
        REMOVE_IMAGE=true
        ;;
    *)
        echo "Usage: $0 [--remove-images]"
        exit 1
        ;;
    esac
    shift
done

# Check if critical variables are set
if [ -z "$PROJECT_NAME" ] || [ -z "$TAG" ]; then
    echo "Critical variables are not set. PROJECT_NAME='$PROJECT_NAME', TAG='$TAG'"
    exit 1
fi

# Check if the script is run as root
if [ "$(id -u)" != "0" ]; then
    echo "This script must be run as root. Please use sudo."
    exit 1
fi

SOCKET_DIRECTORY="${SCRIPT_DIR}/shared"

# Runs on every exit path, not just the happy one. With `set -e` this used to
# be the last block in the script, so any earlier failure skipped it and left
# the socket behind for the next startup.sh to trip over.
#
# Guarded on the containers actually being gone: unlinking a socket that nginx
# is still listening on does not stop nginx, it just detaches the path and
# leaves the container up and serving nobody.
cleanup_socket_dir() {
    if docker compose -p "$PROJECT_NAME" ps -q 2>/dev/null | grep -q .; then
        echo "Containers still running; leaving ${SOCKET_DIRECTORY} untouched."
        return
    fi

    if [ -d "$SOCKET_DIRECTORY" ]; then
        rm -rf "${SOCKET_DIRECTORY:?}"/*
        echo "Socket directory cleaned."
    else
        echo "Socket directory does not exist. No need to clean."
    fi
}
trap cleanup_socket_dir EXIT

# Stop docker-compose services
echo "Shutting down Docker services..."
docker compose -p "$PROJECT_NAME" down

# Optionally remove project images
if [ "$REMOVE_IMAGE" = true ]; then
    echo "Searching for images with tag: $TAG..."
    # Exact match on the :TAG suffix. A substring grep made TAG=v1.0.7 select
    # v1.0.70 through v1.0.79 as well, and --remove-images runs mid-deploy.
    IMAGE_IDS=$(docker images --format "{{.ID}} {{.Repository}}:{{.Tag}}" |
        while read -r id ref; do
            case "$ref" in
            *":${TAG}") printf '%s\n' "$id" ;;
            esac
        done | sort -u)

    if [ -z "$IMAGE_IDS" ]; then
        echo "No images found with tag: $TAG."
    else
        echo "Removing images..."
        echo "$IMAGE_IDS" | xargs -r docker rmi -f
        echo "Images with tag: $TAG removed."
    fi
fi

echo "All services stopped and cleaned up successfully!"
