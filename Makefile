# Product repo for an oriented-det fine-tune. Run every target from this directory.
#
# oriented-det is a Python module you update on its own. Either install it into
# .venv here, or reuse the venv of a checkout (sibling ../oriented-det, or
# ORIENTED_DET_ROOT=/path/to/oriented-det).

REPO_ROOT := $(abspath $(CURDIR))
ORIENTED_DET_ROOT ?= $(abspath $(REPO_ROOT)/../oriented-det)
LOCAL_VENV_BIN := $(REPO_ROOT)/.venv/bin
ODET_VENV_BIN := $(ORIENTED_DET_ROOT)/.venv/bin
ifneq ($(wildcard $(LOCAL_VENV_BIN)/odet),)
export PATH := $(LOCAL_VENV_BIN):$(PATH)
PYTHON_FOR_MAKE := $(LOCAL_VENV_BIN)/python
else ifneq ($(wildcard $(ODET_VENV_BIN)/odet),)
export PATH := $(ODET_VENV_BIN):$(PATH)
PYTHON_FOR_MAKE := $(ODET_VENV_BIN)/python
else
PYTHON_FOR_MAKE := python
endif

CONFIG ?= configs/rotated_rtmdet/finetune.json
TRAIN_MULTI_GPU_LOG ?= runs/last_multi_gpu_train.log
LR_FINDER_BATCH_SIZE ?= 8
EXPERIMENT ?=
METRICS_PRED_DIR ?=
SAVE_TRAIN_PRED_OUT ?=

CUDNN_LIB := $(shell $(PYTHON_FOR_MAKE) -c "import os, site; p=[x for x in site.getsitepackages() if 'site-packages' in x][0]; print(os.path.join(p,'nvidia/cudnn/lib'))" 2>/dev/null)
TRAIN_ENV := ORIENTED_DET_PROJECT_ROOT="$(REPO_ROOT)" \
	LD_LIBRARY_PATH="$(CUDNN_LIB):$$LD_LIBRARY_PATH"

.PHONY: help check-install train train-multi-gpu wizard lr-finder stats \
	tensorboard preds metrics eval-val train-preds free-gpu publish \
	publish-pretrained stage-pretrained export-onnx export-pretrained \
	infer-dota zip-onnx

.DEFAULT_GOAL := help

help:
	@echo "odet-template (product root: $(REPO_ROOT))"
	@echo "  Python: $$(cat .python-version 2>/dev/null || echo '?')"
	@echo "  Module: .venv here, else $(ORIENTED_DET_ROOT)/.venv, else odet already on PATH"
	@echo ""
	@echo "Training (CONFIG=$(CONFIG)):"
	@echo "  make train                  Single GPU"
	@echo "  make train-multi-gpu        Multi-GPU (NPROC=4 to limit GPUs)"
	@echo "  make wizard                 Config/dataset diagnostics"
	@echo "  make lr-finder              LR sweep"
	@echo "  make stats                  Dataset stats / normalization"
	@echo ""
	@echo "Eval:"
	@echo "  make preds                  Val inference → predictions/<ts>/"
	@echo "  make metrics                Offline mAP from predictions/"
	@echo "  make eval-val               preds + metrics"
	@echo "  make train-preds            Train split + tile_metrics.csv"
	@echo ""
	@echo "Other:"
	@echo "  make tensorboard            Logdir: runs/"
	@echo "  make publish                Package a run into deploy/app (default: latest RTMDet run)"
	@echo "  make publish-pretrained     Package the Hub RTMDet SS checkpoint (no fine-tune)"
	@echo "  make export-onnx            Pre-NMS ONNX (default: latest RTMDet run)"
	@echo "  make export-pretrained      ONNX of the Hub RTMDet SS checkpoint"
	@echo "  make infer-dota             Run that ONNX on demo/dota.jpg"
	@echo "  make zip-onnx               export/onnx.zip"
	@echo "  make free-gpu"
	@echo ""
	@echo "Copy this directory to odet-<product> before a real fine-tune."
	@echo "  Default: RTMDet-S SS (configs/rotated_rtmdet/finetune.json)"

check-install:
	@command -v odet >/dev/null 2>&1 || { \
		echo "odet not on PATH."; \
		echo "  Install the module here:  uv venv --python 3.12 && uv pip install -e /path/to/oriented-det"; \
		echo "  Or reuse a checkout venv: source $(ORIENTED_DET_ROOT)/.venv/bin/activate"; \
		echo "  Or: make … ORIENTED_DET_ROOT=/path/to/oriented-det"; \
		exit 1; \
	}
	@python -c "import oriented_det; from oriented_det.pretrained import get_pretrained_dir; print('oriented_det:', oriented_det.__file__); print('pretrained cache:', get_pretrained_dir()); import huggingface_hub; print('huggingface_hub:', huggingface_hub.__version__)"

train: check-install
	@echo "train: $(CONFIG) → runs/ under $(REPO_ROOT)"
	@cd "$(REPO_ROOT)" && $(TRAIN_ENV) odet train --config $(CONFIG) $(if $(DEBUG),--debug,)

train-multi-gpu: check-install
	@echo "train-multi-gpu: $(CONFIG) → runs/ under $(REPO_ROOT)"
	@echo "log: $(TRAIN_MULTI_GPU_LOG)"
	@cd "$(REPO_ROOT)" && mkdir -p "$(dir $(TRAIN_MULTI_GPU_LOG))" && \
	$(TRAIN_ENV) odet train-multi-gpu \
		$(if $(NPROC),--nproc-per-node $(NPROC),) \
		--config $(CONFIG) \
		$(if $(BATCH_SIZE),--batch-size $(BATCH_SIZE),) \
		$(if $(DEBUG),--debug,) \
		2>&1 | tee "$(TRAIN_MULTI_GPU_LOG)"

wizard: check-install
	@cd "$(REPO_ROOT)" && $(TRAIN_ENV) odet train --config $(CONFIG) --wizard

lr-finder: check-install
	@cd "$(REPO_ROOT)" && $(TRAIN_ENV) odet lr-finder --config $(CONFIG) \
		$(if $(OUTPUT),--output $(OUTPUT),) --batch-size $(or $(BATCH_SIZE),$(LR_FINDER_BATCH_SIZE))

stats: check-install
	@RUN="odet stats --config $(CONFIG)"; \
	if [ -n "$(MAX_SAMPLES)" ]; then RUN="$$RUN --max-samples $(MAX_SAMPLES)"; fi; \
	if [ -n "$(SPLIT)" ]; then RUN="$$RUN --split $(SPLIT)"; fi; \
	if [ "$(STATS_ONLY)" = "1" ]; then RUN="$$RUN --stats-only"; fi; \
	if [ "$(NORM_ONLY)" = "1" ]; then RUN="$$RUN --normalization-only"; fi; \
	cd "$(REPO_ROOT)" && $(TRAIN_ENV) $$RUN

tensorboard:
	@if [ ! -d "$(REPO_ROOT)/runs" ]; then echo "No runs/ yet."; exit 1; fi
	@cd "$(REPO_ROOT)" && PYTHONWARNINGS=ignore::DeprecationWarning python -m tensorboard.main --logdir runs --bind_all

preds: check-install
	@cd "$(REPO_ROOT)" && set -e; \
	if [ ! -d runs ]; then echo "No runs/. Train first."; exit 1; fi; \
	if [ -n "$(EXPERIMENT)" ]; then LATEST_EXP="$(EXPERIMENT)"; \
	else LATEST_EXP=$$(find runs -mindepth 2 -maxdepth 2 -type d 2>/dev/null | sort -r | head -1); fi; \
	[ -n "$$LATEST_EXP" ] && [ -d "$$LATEST_EXP" ] || { echo "No experiment dir."; exit 1; }; \
	MODEL_TYPE=$$(basename $$(dirname "$$LATEST_EXP")); \
	echo "Experiment: $$LATEST_EXP"; \
	$(TRAIN_ENV) odet preds --model-type "$$MODEL_TYPE" --experiment-dir "$$LATEST_EXP" --data-split val --no-diagnostics

metrics: check-install
	@cd "$(REPO_ROOT)" && set -e; \
	PRED="$(METRICS_PRED_DIR)"; \
	if [ -z "$$PRED" ]; then \
		[ -d predictions ] || { echo "Run make preds first."; exit 1; }; \
		PRED=$$(find predictions -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort -r | head -1); \
	fi; \
	[ -f "$$PRED/predictions.json" ] || { echo "Missing $$PRED/predictions.json"; exit 1; }; \
	echo "metrics: $$PRED"; \
	$(TRAIN_ENV) odet preds --metrics-from-json "$$PRED"

eval-val: preds metrics

train-preds: check-install
	@cd "$(REPO_ROOT)" && set -e; \
	if [ ! -d runs ]; then echo "No runs/."; exit 1; fi; \
	if [ -n "$(EXPERIMENT)" ]; then LATEST_EXP="$(EXPERIMENT)"; LATEST_EXP="$${LATEST_EXP%/}"; \
	else LATEST_EXP=$$(find runs -mindepth 2 -maxdepth 2 -type d 2>/dev/null | sort -r | head -1); fi; \
	[ -n "$$LATEST_EXP" ] && [ -d "$$LATEST_EXP" ] || { echo "No experiment dir."; exit 1; }; \
	MODEL_TYPE=$$(basename $$(dirname "$$LATEST_EXP")); \
	OUT="$(SAVE_TRAIN_PRED_OUT)"; [ -n "$$OUT" ] || OUT="$$LATEST_EXP/train_tile_eval"; \
	mkdir -p "$$OUT"; \
	echo "Output: $$OUT/tile_metrics.csv"; \
	$(TRAIN_ENV) odet preds --model-type "$$MODEL_TYPE" --experiment-dir "$$LATEST_EXP" \
		--data-split train --tile-metrics-csv tile_metrics.csv --output-dir "$$OUT"

free-gpu:
	@odet free-gpu --force

publish:
	$(MAKE) -C "$(REPO_ROOT)/deploy" publish EXPERIMENT="$(EXPERIMENT)" CHECKPOINT="$(CHECKPOINT)"

stage-pretrained:
	@cd "$(REPO_ROOT)" && ORIENTED_DET_PROJECT_ROOT="$(REPO_ROOT)" \
		$(PYTHON_FOR_MAKE) scripts/stage_pretrained.py

publish-pretrained: stage-pretrained
	$(MAKE) -C "$(REPO_ROOT)/deploy" publish \
		EXPERIMENT=runs/rotated_rtmdet/pretrained CHECKPOINT=best_pretrained.pth

export-onnx:
	$(MAKE) -C "$(REPO_ROOT)/export" export $(if $(EXPERIMENT),EXPERIMENT=$(EXPERIMENT),) $(if $(CHECKPOINT),CHECKPOINT=$(CHECKPOINT),)

export-pretrained: stage-pretrained
	$(MAKE) -C "$(REPO_ROOT)/export" export EXPERIMENT=runs/rotated_rtmdet/pretrained

infer-dota:
	$(MAKE) -C "$(REPO_ROOT)/export" infer-dota

zip-onnx:
	$(MAKE) -C "$(REPO_ROOT)/export" zip-onnx
