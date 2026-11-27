#!/usr/bin/env bash

# Exercise error path: empty tile payload (expects API on localhost:8888).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEPLOY_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$DEPLOY_ROOT"

HOST="localhost"
PORT="8888"
TILE="data/tile.png"

WORKDIR="tmp"
REQUEST="$WORKDIR/request.json"

mkdir -p "$WORKDIR"

echo "Create request (empty tile)"

echo '{' > "$REQUEST"
echo '  "resolution": 1.2,' >> "$REQUEST"
echo -n '  "tiles": ["' >> "$REQUEST"
# cat "$TILE" | base64 >> "$REQUEST"
echo '"]' >> "$REQUEST"
echo '}' >> "$REQUEST"

echo "Launch prediction"

time curl -X POST "http://$HOST:$PORT/api/v1/process" -d @"$REQUEST" \
	--header "Content-Type: application/json" \
	--header "X-Correlation-ID: 9876543210" \
	--header "X-ADS-Debug: true"

rm -rf "$WORKDIR"
