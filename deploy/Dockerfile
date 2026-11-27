# syntax=docker/dockerfile:1.4
# Packaging image for one fine-tuned run.
# Build from the product-repo root after `make publish` (config + weights under deploy/app/).
# The image installs PyTorch, copies the oriented-det module from the BuildKit
# context, and starts the Sanic process in deploy/app (see deploy/Makefile).

FROM nvidia/cuda:12.8.0-runtime-ubuntu22.04

LABEL org.opencontainers.image.title="oriented-det inference" \
      org.opencontainers.image.description="Sanic Tile Geo Process API: oriented object detection (RGB tiles)" \
      org.opencontainers.image.licenses="Apache-2.0"

ENV PYTHONUNBUFFERED=1 \
    DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
    python3 \
    python3-pip \
    ca-certificates \
    curl \
    libglib2.0-0 \
    libsm6 \
    libxext6 \
    libgomp1 \
    && rm -rf /var/lib/apt/lists/* \
    && ln -sf /usr/bin/python3 /usr/local/bin/python

RUN python3 -m pip install --no-cache-dir --upgrade pip

WORKDIR /opt/oriented-det

# Install PyTorch first so changes to the library do not invalidate the layer.
RUN pip install --no-cache-dir torch torchvision --index-url https://download.pytorch.org/whl/cu128

# Install dependencies
COPY deploy/requirements-deploy.txt ./deploy/requirements-deploy.txt
RUN pip install --no-cache-dir -r deploy/requirements-deploy.txt

# Install the library from the named BuildKit context (make build --build-context oriented-det=...).
# This product repo does not vendor oriented-det.
COPY --from=oriented-det pyproject.toml README.md ./
COPY --from=oriented-det oriented_det ./oriented_det
RUN pip install --no-cache-dir -e .

# Copy the tools and the app
COPY --from=oriented-det tools ./tools
COPY deploy/app ./deploy/app

# Create a user and set the permissions
RUN useradd --create-home --uid 10001 --shell /usr/sbin/nologin appuser \
    && chown -R appuser:appuser /opt/oriented-det

ENV PYTHONPATH=/opt/oriented-det

WORKDIR /opt/oriented-det/deploy/app

USER appuser

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
    CMD curl -fsS http://127.0.0.1:8080/api/v1/health || exit 1

ENTRYPOINT ["python3", "app.py"]
