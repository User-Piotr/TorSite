#!/bin/bash
# Verify that the images startup.sh is about to run were signed by this repo's
# release workflow. Pulls each image and verifies the digest actually pulled,
# so compose then runs exactly what passed.
#
# Usage: scripts/verify-images.sh <image-ref>...

set -euo pipefail

COSIGN_IMAGE="ghcr.io/sigstore/cosign/cosign:v3.1.5"
SIGNER_IDENTITY='^https://github\.com/User-Piotr/TorSite/\.github/workflows/deploy\.yml@refs/tags/'
OIDC_ISSUER="https://token.actions.githubusercontent.com"

if [ "$#" -eq 0 ]; then
    echo "Usage: $0 <image-ref>..."
    exit 1
fi

for ref in "$@"; do
    docker pull --quiet "$ref" >/dev/null

    digest=$(docker inspect --format '{{range .RepoDigests}}{{println .}}{{end}}' "$ref" |
        grep -m1 "^${ref%:*}@") || {
        echo "No registry digest for ${ref}, refusing to start."
        exit 1
    }

    if ! docker run --rm "$COSIGN_IMAGE" verify "$digest" \
        --certificate-identity-regexp "$SIGNER_IDENTITY" \
        --certificate-oidc-issuer "$OIDC_ISSUER" >/dev/null; then
        echo "Signature verification failed: ${digest}"
        exit 1
    fi

    echo "Signature verified: ${digest}"
done
