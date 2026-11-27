#!/usr/bin/env bash
# Copy experiment config.json and checkpoint into deploy/app for Docker. Append deploy/logs/publish-*.log.
# If EXPERIMENT is empty, uses the latest run under runs/<model>/<timestamp>/
# (by the YYYYMMDD-HHMMSS directory name) that has config.json, checkpoints/,
# and at least one best_*.pth. Editing an older config.json does not change the order.
set -euo pipefail

REPO_ROOT="${1:?repo root}"
EXPERIMENT="${2:-}"
CHECKPOINT="${3:-}"

find_latest_experiment() {
  local repo="$1"
  local runs="$repo/runs"
  if [[ ! -d "$runs" ]]; then
    echo "error: missing directory $runs" >&2
    return 1
  fi
  local best_dir="" best_id="" best_t=0 d t name
  while IFS= read -r -d '' d; do
    [[ -f "$d/config.json" ]] || continue
    [[ -d "$d/checkpoints" ]] || continue
    # Default checkpoint resolution uses best_*.pth; only consider runs that have one
    if ! ls "$d/checkpoints"/best_*.pth >/dev/null 2>&1; then
      continue
    fi
    name="$(basename "$d")"
    if [[ "$name" =~ ^[0-9]{8}-[0-9]{6}$ ]]; then
      if [[ -z "$best_id" || "$name" > "$best_id" ]]; then
        best_id=$name
        best_dir=$d
      fi
      continue
    fi
    # Untimestamped folder: only wins when no YYYYMMDD-HHMMSS run qualifies.
    if [[ -n "$best_id" ]]; then
      continue
    fi
    t=$(stat -c %Y "$d/config.json" 2>/dev/null || stat -f %m "$d/config.json")
    if (( t > best_t )); then
      best_t=$t
      best_dir=$d
    fi
  done < <(find "$runs" -mindepth 2 -maxdepth 2 -type d -print0 2>/dev/null)
  if [[ -z "$best_dir" ]]; then
    echo "error: no experiment under $runs with config.json, checkpoints/best_*.pth" >&2
    echo "  hint: run training or set EXPERIMENT=runs/<model>/<id> or CHECKPOINT= for a specific .pth" >&2
    return 1
  fi
  printf '%s\n' "$best_dir"
}

if [[ -z "$EXPERIMENT" ]]; then
  EXP_ABS="$(find_latest_experiment "$REPO_ROOT")"
  echo "publish: using latest experiment (by run id): $EXP_ABS" >&2
else
  EXP_ABS="$(cd "$REPO_ROOT" && cd "$EXPERIMENT" && pwd)"
fi
if [[ ! -d "$EXP_ABS" ]]; then
  echo "error: experiment directory not found: ${EXPERIMENT:-<auto>} (resolved: $EXP_ABS)" >&2
  exit 1
fi
if [[ ! -f "$EXP_ABS/config.json" ]]; then
  echo "error: missing $EXP_ABS/config.json" >&2
  exit 1
fi

if [[ -z "$CHECKPOINT" ]]; then
  CKPT="$(ls -t "$EXP_ABS/checkpoints"/best_*.pth 2>/dev/null | head -1 || true)"
  if [[ -z "$CKPT" ]]; then
    echo "error: no checkpoints matching best_*.pth under $EXP_ABS/checkpoints; set CHECKPOINT=name.pth" >&2
    exit 1
  fi
else
  CKPT="$EXP_ABS/checkpoints/$CHECKPOINT"
fi

if [[ ! -f "$CKPT" ]]; then
  echo "error: checkpoint not found: $CKPT" >&2
  exit 1
fi

DEST_CONFIG="$REPO_ROOT/deploy/app/config.json"
DEST_WEIGHTS="$REPO_ROOT/deploy/app/weights/model.pth"
LOGDIR="$REPO_ROOT/deploy/logs"
mkdir -p "$(dirname "$DEST_WEIGHTS")"
mkdir -p "$LOGDIR"

TS="$(date +%Y%m%d-%H%M%S)"
LOGFILE="$LOGDIR/publish-$TS.log"

cp -f "$EXP_ABS/config.json" "$DEST_CONFIG"
cp -f "$CKPT" "$DEST_WEIGHTS"

{
  echo "publish_timestamp: $(date -Iseconds)"
  echo "experiment_dir: $EXP_ABS"
  echo "config_source: $EXP_ABS/config.json"
  echo "checkpoint_source: $CKPT"
  echo "dest_config: $DEST_CONFIG"
  echo "dest_weights: $DEST_WEIGHTS"
  echo ""
  echo "--- ls -la sources ---"
  ls -la "$EXP_ABS/config.json" "$CKPT"
  echo ""
  echo "--- sha256sum ---"
  sha256sum "$DEST_CONFIG" "$DEST_WEIGHTS"
} | tee "$LOGFILE"

echo "" | tee -a "$LOGFILE"
echo "--- generate description.json ---" | tee -a "$LOGFILE"
echo "DEPLOY_IMAGE_REF=${DEPLOY_IMAGE_REF:-}" | tee -a "$LOGFILE"
echo "DEPLOY_IMAGE_VERSION=${DEPLOY_IMAGE_VERSION:-}" | tee -a "$LOGFILE"
if python3 "$REPO_ROOT/deploy/scripts/generate_description.py" --repo-root "$REPO_ROOT" 2>&1 | tee -a "$LOGFILE"; then
  :
else
  echo "error: generate_description.py failed" >&2
  exit 1
fi

echo "" | tee -a "$LOGFILE"
echo "--- deploy config review ---" | tee -a "$LOGFILE"
echo "Review config.production in deploy/app/config.json (deploy inference uses production.*)." | tee -a "$LOGFILE"
echo "Production tuning advisory: appended by deploy/Makefile after this publish step." | tee -a "$LOGFILE"

# latest.log stores path relative to repo root for portability
echo "deploy/logs/publish-$TS.log" > "$LOGDIR/latest.log"

echo "Published to deploy/app; log: $LOGFILE"
