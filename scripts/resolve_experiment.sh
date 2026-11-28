#!/usr/bin/env bash
# Print the experiment directory to use when EXPERIMENT is unset.
# The default is the latest runs/rotated_rtmdet/<timestamp> that has
# config.json and checkpoints/best_*.pth, and only when no other model
# folder exists under runs/ or configs/. Otherwise this exits non-zero
# and tells the caller to set EXPERIMENT.
set -euo pipefail

REPO_ROOT="${1:?repo root}"
DEFAULT_MODEL="rotated_rtmdet"

other_count=0
other_list=""

shopt -s nullglob
for d in "$REPO_ROOT/configs"/*/; do
  name="$(basename "$d")"
  [[ "$name" == "_base_" || "$name" == "$DEFAULT_MODEL" ]] && continue
  jsons=("$d"*.json)
  if (( ${#jsons[@]} > 0 )); then
    other_count=$((other_count + 1))
    other_list="${other_list}  configs/${name}"$'\n'
  fi
done

if [[ -d "$REPO_ROOT/runs" ]]; then
  for d in "$REPO_ROOT/runs"/*/; do
    name="$(basename "$d")"
    [[ "$name" == "$DEFAULT_MODEL" ]] && continue
    other_count=$((other_count + 1))
    other_list="${other_list}  runs/${name}"$'\n'
  done
fi

if (( other_count > 0 )); then
  echo "error: another model is present, so this will not assume RTMDet:" >&2
  printf '%s' "$other_list" >&2
  echo "  Set EXPERIMENT=runs/<model>/<timestamp>" >&2
  exit 1
fi

runs_model="$REPO_ROOT/runs/$DEFAULT_MODEL"
best_dir=""
best_id=""
best_t=0
if [[ -d "$runs_model" ]]; then
  while IFS= read -r -d '' d; do
    [[ -f "$d/config.json" ]] || continue
    [[ -d "$d/checkpoints" ]] || continue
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
    if [[ -n "$best_id" ]]; then
      continue
    fi
    t=$(stat -c %Y "$d/config.json" 2>/dev/null || stat -f %m "$d/config.json")
    if (( t > best_t )); then
      best_t=$t
      best_dir=$d
    fi
  done < <(find "$runs_model" -mindepth 1 -maxdepth 1 -type d -print0 2>/dev/null)
fi

if [[ -z "$best_dir" ]]; then
  echo "error: no runs/${DEFAULT_MODEL}/<timestamp> with config.json and checkpoints/best_*.pth" >&2
  echo "  Train the default recipe first (make train), or set EXPERIMENT=runs/<model>/<timestamp>" >&2
  echo "  To export or deploy the Hub RTMDet checkpoint (no fine-tune): make export-pretrained or make publish-pretrained" >&2
  exit 1
fi

printf '%s\n' "$best_dir"
