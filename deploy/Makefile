.DEFAULT_GOAL := help

# Repository root (parent of deploy/)
REPO_ROOT := $(abspath $(CURDIR)/..)
# Independent oriented-det checkout (override: ORIENTED_DET_ROOT=/path/to/oriented-det)
ORIENTED_DET_ROOT ?= $(abspath $(REPO_ROOT)/../oriented-det)

# Sample image for `make test` / `make test-overlay`
TEST_IMAGE ?= $(CURDIR)/data/tile.jpg
# Container registry and image (single source of truth for docker build/push and describe "name")
# REGISTRY empty → local tag is IMAGE_REPOSITORY:VERSION (no registry prefix).
# Example: REGISTRY=eu.gcr.io/my-project → image eu.gcr.io/my-project/oriented-det-finetune:0.1.0
REGISTRY ?=
IMAGE_REPOSITORY ?= oriented-det-finetune
IMAGE_VERSION ?= 0.1.0
IMAGE_REF := $(if $(strip $(REGISTRY)),$(REGISTRY)/$(IMAGE_REPOSITORY),$(IMAGE_REPOSITORY))
IMAGE_TAG := $(IMAGE_REF):$(IMAGE_VERSION)

# Publish: optional; if empty, publish.sh picks latest runs/<model>/<id>/ with config.json + checkpoints/best_*.pth
EXPERIMENT ?=
# Optional checkpoint filename under EXPERIMENT/checkpoints/ (default: newest best_*.pth)
CHECKPOINT ?=

.PHONY: help
## help: Show this help message
help:
	@echo "packaging — publish a run and build the Docker image"
	@echo "=================================================="
	@echo ""
	@echo "Publish (copy config + weights into deploy/app):"
	@grep -E '^## publish' Makefile | sed 's/## /  /'
	@echo "  make publish"
	@echo "  make publish EXPERIMENT=runs/<model>/<run_id>"
	@echo "  make publish EXPERIMENT=runs/<model>/<run_id> CHECKPOINT=best_mAP_0.50.pth"
	@grep -E '^## deployment-logs' Makefile | sed 's/## /  /'
	@echo ""
	@echo "Build:"
	@grep -E '^## (build|push|all):' Makefile | sed 's/## /  /'
	@echo ""
	@echo "Run:"
	@grep -E '^## (serve|inter):' Makefile | sed 's/## /  /'
	@echo ""
	@echo "Test:"
	@grep -E '^## test' Makefile | sed 's/## /  /'
	@echo ""
	@echo "Registry: $(if $(strip $(REGISTRY)),$(REGISTRY),(local))"
	@echo "Image ref: $(IMAGE_REF)"
	@echo "Image tag: $(IMAGE_TAG)"
	@echo "ORIENTED_DET_ROOT=$(ORIENTED_DET_ROOT)"
	@echo "REPO_ROOT=$(REPO_ROOT)"
	@echo "TEST_IMAGE=$(TEST_IMAGE)"

.PHONY: publish
## publish: Copy config + checkpoint to deploy/app (default: latest run under runs/ with best_*.pth)
publish:
	@chmod +x "$(CURDIR)/scripts/publish.sh"
	@export DEPLOY_IMAGE_REF="$(IMAGE_REF)"; \
	export DEPLOY_IMAGE_VERSION="$(IMAGE_VERSION)"; \
	  "$(CURDIR)/scripts/publish.sh" "$(REPO_ROOT)" "$(EXPERIMENT)" "$(CHECKPOINT)"
	@log_rel="$$(cat '$(CURDIR)/logs/latest.log' 2>/dev/null || true)"; \
	log_abs="$(REPO_ROOT)/$$log_rel"; \
	{ echo ""; \
	  echo "Production config advisory:"; \
	  echo "  After publish, review the production section in deploy/app/config.json before building."; \
	  echo "  Deploy applies production.* at load (same as make preds / save_predictions):"; \
	  echo '    "production": {'; \
	  echo '      "score_threshold": 0.2,'; \
	  echo '      "per_class_score_threshold": { "Class Name": 0.5 },'; \
	  echo '      "inference_pre_nms_score_threshold": 0.05,'; \
	  echo '      "final_nms_iou_threshold": 0.3,'; \
	  echo '      "nms_class_agnostic": true,'; \
	  echo '      "roi_inference_top_class_only": true,'; \
	  echo '      "rpn_pre_nms_top_n": 6000,'; \
	  echo '      "rpn_post_nms_top_n": 6000,'; \
	  echo '      "overlap_pixels": 256,'; \
	  echo '      "ignore_margin_pixels": 128,'; \
	  echo '      "stick_to_model_canvas": true,'; \
	  echo '      "use_first_image_canvas": false'; \
	  echo '    }'; \
	  echo "  Tune these in the experiment config before publish; null fields fall back to evaluation/model/dataset."; \
	  echo "  See deploy/README.md."; \
	} | if [ -n "$$log_rel" ] && [ -f "$$log_abs" ]; then tee -a "$$log_abs"; else cat; fi

.PHONY: deployment-logs
## deployment-logs: Print path in logs/latest.log and show that publish log
deployment-logs:
	@if [ ! -f "$(CURDIR)/logs/latest.log" ]; then echo "No deploy/logs/latest.log yet."; exit 0; fi
	@L=$$(cat "$(CURDIR)/logs/latest.log"); echo "latest: $$L"; \
	  if [ -f "$(REPO_ROOT)/$$L" ]; then echo ""; cat "$(REPO_ROOT)/$$L"; else echo "missing file $(REPO_ROOT)/$$L"; fi

DOCKERFILE := $(CURDIR)/Dockerfile

.PHONY: build
## build: Build Docker image (product-repo context + oriented-det BuildKit context)
build:
	@test -f "$(ORIENTED_DET_ROOT)/pyproject.toml" || { \
	  echo "Missing $(ORIENTED_DET_ROOT)/pyproject.toml — set ORIENTED_DET_ROOT=/path/to/oriented-det"; \
	  exit 1; \
	}
	docker build --rm -f $(DOCKERFILE) -t $(IMAGE_TAG) \
	  --build-context oriented-det=$(ORIENTED_DET_ROOT) \
	  $(REPO_ROOT)

.PHONY: build-linux
## build-linux: Build for linux/amd64 (e.g. Apple Silicon → Linux)
build-linux:
	@test -f "$(ORIENTED_DET_ROOT)/pyproject.toml" || { \
	  echo "Missing $(ORIENTED_DET_ROOT)/pyproject.toml — set ORIENTED_DET_ROOT=/path/to/oriented-det"; \
	  exit 1; \
	}
	docker buildx build --platform linux/amd64 --rm -f $(DOCKERFILE) -t $(IMAGE_TAG) --load \
	  --build-context oriented-det=$(ORIENTED_DET_ROOT) \
	  $(REPO_ROOT)

.PHONY: push
## push: Push the Docker image to the registry
push:
	docker push $(IMAGE_TAG)

.PHONY: serve
## serve: Run container with GPU, host port 8888
serve:
	docker run --rm -ti -p 8888:8080 --gpus all $(IMAGE_TAG)

.PHONY: serve-cpu
## serve-cpu: Run container without GPU on port 8888
serve-cpu:
	docker run --rm -ti -p 8888:8080 $(IMAGE_TAG)

.PHONY: inter
## inter: Interactive shell in the container
inter:
	docker run --rm -ti -p 8888:8080 --entrypoint /bin/bash $(IMAGE_TAG)

.PHONY: test-health
## test-health: GET /api/v1/health
test-health:
	curl -sS http://localhost:8888/api/v1/health
	@echo ""

.PHONY: test-describe
## test-describe: GET /api/v1/describe (summary: name, version, author, contact — full JSON is large)
test-describe:
	@curl -sS http://localhost:8888/api/v1/describe | python3 -c '\
import json,sys;\
d=json.load(sys.stdin);\
keys=("name","title","version","author","organization","email","copyright","description");\
print(json.dumps({k:d[k] for k in keys if k in d}, indent=2, ensure_ascii=False))'
	@echo ""

.PHONY: test
## test: POST sample tile to /api/v1/process → data/result.json, then overlay → data/result_overlay.png
test:
	TEST_IMAGE="$(TEST_IMAGE)" bash "$(CURDIR)/scripts/test.sh"
	@$(MAKE) test-overlay

.PHONY: test-error
## test-error: POST invalid payload (empty tile) to exercise error handling
test-error:
	bash "$(CURDIR)/scripts/test_error.sh"

.PHONY: test-overlay
## test-overlay: Draw data/result.json on TEST_IMAGE → data/result_overlay.png (also runs after make test)
test-overlay:
	@python3 "$(CURDIR)/scripts/overlay_geojson.py" \
	  --image "$(TEST_IMAGE)" \
	  --geojson "$(CURDIR)/data/result.json" \
	  --output "$(CURDIR)/data/result_overlay.png"

.PHONY: all
## all: build then serve
all: build serve
