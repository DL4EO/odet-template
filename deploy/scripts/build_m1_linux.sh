#!/bin/bash
# Build the oriented-det deploy image for linux/amd64 (e.g. M1 Mac → Linux).
# Docker context is the repository root; Dockerfile is deploy/Dockerfile.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
ORIENTED_DET_ROOT="${ORIENTED_DET_ROOT:-$(cd "$REPO_ROOT/../oriented-det" 2>/dev/null && pwd)}"

echo "Building Docker image for Linux AMD64 (context: $REPO_ROOT)"
echo ""

if ! docker info > /dev/null 2>&1; then
    echo "Error: Docker is not running."
    exit 1
fi

if ! docker buildx version > /dev/null 2>&1; then
    echo "Error: docker buildx is not available."
    exit 1
fi

if ! docker buildx inspect multiarch > /dev/null 2>&1; then
    echo "Creating multiarch builder (one-time)..."
    docker buildx create --name multiarch --use
    docker buildx inspect --bootstrap
else
    docker buildx use multiarch
fi

IMAGE_TAG="${1:-oriented-det-finetune:0.1.0}"

echo "Image: $IMAGE_TAG"
echo "Platform: linux/amd64"
echo ""

if [[ ! -f "${ORIENTED_DET_ROOT}/pyproject.toml" ]]; then
    echo "Error: missing ${ORIENTED_DET_ROOT}/pyproject.toml (set ORIENTED_DET_ROOT)"
    exit 1
fi

cd "$REPO_ROOT"
docker buildx build \
    --platform linux/amd64 \
    --rm \
    -f deploy/Dockerfile \
    -t "$IMAGE_TAG" \
    --build-context "oriented-det=${ORIENTED_DET_ROOT}" \
    --load \
    .

echo ""
echo "Done. Example: docker run --rm -ti -p 8888:8080 $IMAGE_TAG"
