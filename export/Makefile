# Export a trained run through the oriented-det ONNX exporter (`python -m export onnx`).
# The exporter ships with the oriented-det module. A source checkout is optional.
#
#   make export          pre-NMS ONNX (ONNX Runtime + Python NMS)
#
# Run from this directory, or: make -C export <target>

REPO_ROOT := $(abspath $(CURDIR)/..)
ORIENTED_DET_ROOT ?= $(abspath $(REPO_ROOT)/../oriented-det)
LOCAL_VENV_BIN := $(REPO_ROOT)/.venv/bin
ODET_VENV_BIN := $(ORIENTED_DET_ROOT)/.venv/bin
ifneq ($(wildcard $(LOCAL_VENV_BIN)/python),)
PYTHON ?= $(LOCAL_VENV_BIN)/python
else ifneq ($(wildcard $(ODET_VENV_BIN)/python),)
PYTHON ?= $(ODET_VENV_BIN)/python
else
PYTHON ?= python
endif

# Set on the command line: EXPERIMENT=runs/<model>/<timestamp>
EXPERIMENT ?=
CHECKPOINT ?=
HEIGHT ?= 1024
WIDTH ?= 1024
DEVICE ?= cpu
OPSET ?= 17
SKIP_ORT ?= 0
MODE ?=

ONNX_DIR := $(CURDIR)/onnx
ONNX_ZIP := $(CURDIR)/onnx.zip

.PHONY: help export infer-dota zip-onnx

DEMO_DIR := $(REPO_ROOT)/demo

help:
	@echo "export (python: $(PYTHON))"
	@echo "  make export           pre-NMS ONNX → $(ONNX_DIR)/model.onnx"
	@echo "  make infer-dota       run $(ONNX_DIR)/model.onnx on $(DEMO_DIR)/dota.jpg"
	@echo "  make zip-onnx         $(ONNX_ZIP) from $(ONNX_DIR)/"
	@echo ""
	@echo "EXPERIMENT defaults to the latest runs/rotated_rtmdet/<timestamp>"
	@echo "when that is the only model in runs/ and configs/."
	@echo "Otherwise set EXPERIMENT=runs/<model>/<timestamp>"
	@echo "Optional: CHECKPOINT=runs/.../checkpoints/best_mAP_0.65.pth"
	@echo "          HEIGHT=$(HEIGHT) WIDTH=$(WIDTH) DEVICE=$(DEVICE) OPSET=$(OPSET)"
	@echo "          MODE=rotated_rtmdet_pre_nms   (otherwise chosen from the experiment model)"

# Sets EXP_ABS, CFG, CKPT, EXPORT_MODE.
define RESOLVE
	if [ -z "$(EXPERIMENT)" ]; then \
		EXP_ABS=$$(bash "$(REPO_ROOT)/scripts/resolve_experiment.sh" "$(REPO_ROOT)"); \
		echo "export: using default RTMDet experiment: $$EXP_ABS"; \
	else \
		EXP="$(EXPERIMENT)"; EXP="$${EXP%/}"; \
		case "$$EXP" in /*) EXP_ABS="$$EXP" ;; *) EXP_ABS="$(REPO_ROOT)/$$EXP" ;; esac; \
		[ -d "$$EXP_ABS" ] || { echo "Experiment not found: $$EXP_ABS"; exit 1; }; \
	fi; \
	CFG="$$EXP_ABS/config.json"; \
	[ -f "$$CFG" ] || { echo "Missing $$CFG"; exit 1; }; \
	if [ -n "$(CHECKPOINT)" ]; then \
		case "$(CHECKPOINT)" in /*) CKPT="$(CHECKPOINT)" ;; *) CKPT="$(REPO_ROOT)/$(CHECKPOINT)" ;; esac; \
	else \
		CKPT=$$(ls -1t "$$EXP_ABS/checkpoints"/best_*.pth 2>/dev/null | head -1); \
		if [ -z "$$CKPT" ]; then CKPT=$$(ls -1t "$$EXP_ABS/checkpoints"/checkpoint_epoch_*.pth 2>/dev/null | head -1); fi; \
	fi; \
	[ -n "$$CKPT" ] && [ -f "$$CKPT" ] || { echo "No checkpoint under $$EXP_ABS/checkpoints"; exit 1; }; \
	MODEL_TYPE=$$(basename $$(dirname "$$EXP_ABS")); \
	case "$$MODEL_TYPE" in \
		oriented_rcnn) EXPORT_MODE=oriented_rcnn_pre_nms ;; \
		rotated_faster_rcnn) EXPORT_MODE=faster_rcnn_pre_nms ;; \
		rotated_fcos) EXPORT_MODE=rotated_fcos_pre_nms ;; \
		rotated_rtmdet) EXPORT_MODE=rotated_rtmdet_pre_nms ;; \
		*) echo "No standard ONNX mode for $$MODEL_TYPE"; exit 1 ;; \
	esac; \
	if [ -n "$(MODE)" ]; then EXPORT_MODE="$(MODE)"; fi
endef

define RUN_EXPORT
	cd "$(REPO_ROOT)" && \
	ORIENTED_DET_PROJECT_ROOT="$(REPO_ROOT)" \
	$(PYTHON) -m export onnx \
		--config "$$CFG" \
		--checkpoint "$$CKPT" \
		--output "$(1)" \
		--mode "$$EXPORT_MODE" \
		--height $(HEIGHT) --width $(WIDTH) \
		--device "$(DEVICE)" \
		--opset $(2) \
		$(if $(filter 1 true TRUE yes YES,$(SKIP_ORT)),--skip-ort,)
endef

export:
	@set -e; \
	$(call RESOLVE); \
	mkdir -p "$(ONNX_DIR)"; \
	echo "export: $$EXP_ABS"; \
	echo "  config=$$CFG"; \
	echo "  ckpt=$$CKPT"; \
	echo "  mode=$$EXPORT_MODE opset=$(OPSET) → $(ONNX_DIR)/model.onnx"; \
	$(call RUN_EXPORT,$(ONNX_DIR)/model.onnx,$(OPSET))

infer-dota:
	@test -f "$(ONNX_DIR)/model.onnx" || { echo "Missing $(ONNX_DIR)/model.onnx — run: make export-pretrained"; exit 1; }
	@test -f "$(DEMO_DIR)/dota.jpg" || { echo "Missing $(DEMO_DIR)/dota.jpg"; exit 1; }
	cd "$(REPO_ROOT)" && $(PYTHON) -m export infer \
		--onnx "$(ONNX_DIR)/model.onnx" \
		--images "$(DEMO_DIR)" \
		--output "$(DEMO_DIR)/out"

zip-onnx:
	@test -f "$(ONNX_DIR)/model.onnx" || { echo "Missing $(ONNX_DIR)/model.onnx — run: make export"; exit 1; }
	@rm -f "$(ONNX_ZIP)"
	cd "$(CURDIR)" && zip -r "$(ONNX_ZIP)" onnx \
		-x '*/__pycache__/*' '*.pyc' '*.pyo'
	@ls -lh "$(ONNX_ZIP)"
