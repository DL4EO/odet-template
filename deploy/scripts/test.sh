#!/usr/bin/env bash

# POST sample tile to /api/v1/process → deploy/data/result.json (expects API on localhost:8888).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEPLOY_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$DEPLOY_ROOT"

HOST="localhost"
PORT="8888"
# Default: deploy/data/tile.jpg; `make test` sets TEST_IMAGE (see deploy/Makefile).
TILE="${TEST_IMAGE:-data/tile.jpg}"

if [ ! -f "$TILE" ]; then
	echo "Missing sample tile: $TILE"
	echo "Copy an image to deploy/data/tile.jpg or run: make test TEST_IMAGE=/path/to/tile.tif"
	exit 1
fi

WORKDIR="tmp"
REQUEST="$WORKDIR/request.json"

mkdir -p "$WORKDIR"

echo "Check health service"

STATUS=$(curl -s "http://$HOST:$PORT/api/v1/health")
echo "$STATUS"

if [ "$STATUS" != "OK" ]; then
	echo "Health service not responding. Aborting test."
	exit 1
fi

echo "Create request"

echo '{' > "$REQUEST"
echo '  "resolution": 0.3,' >> "$REQUEST"
echo -n '  "tiles": ["' >> "$REQUEST"
cat "$TILE" | base64 >> "$REQUEST"
echo '"]' >> "$REQUEST"
echo '}' >> "$REQUEST"

echo "Launch prediction"

time curl -X POST "http://$HOST:$PORT/api/v1/process" -d @"$REQUEST" \
	--header "Content-Type: application/json" \
	--header "X-Correlation-ID: 9876543210" \
	--header "X-ADS-Debug: true" \
	-o "data/result.json"

rm -rf "$WORKDIR"
