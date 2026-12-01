ARG QSV_IMAGE="dartfx/qsv:latest"
FROM ${QSV_IMAGE} AS qsv-source

# --- Stage 1: Build & Sync Environment (Python Packages Only) ---
FROM python:3.14-slim AS builder

ARG TARGETARCH

WORKDIR /app
COPY --from=ghcr.io/astral-sh/uv:latest /uv /bin/uv
COPY pyproject.toml ./

RUN apt-get update && apt-get install -y --no-install-recommends \
    git \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

RUN uv venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"

# Live commit hash of @main git dependencies invalidates this layer whenever any upstream toolkit changes
ARG TOOLKIT_REFS_HASH=""
RUN --mount=type=cache,id=uv-cache-${TARGETARCH:-native},target=/root/.cache/uv \
    echo "Syncing Python packages (toolkit refs: ${TOOLKIT_REFS_HASH:-unpinned})..." && \
    uv pip install --refresh .

# --- Stage 2: Final Published Core Runtime ---
FROM python:3.14-slim

LABEL maintainer="Data Artifex <support@dataartifex.org>"
LABEL org.opencontainers.image.authors="Data Artifex <support@dataartifex.org>"
LABEL description="Base runtime environment for Data Artifex ecosystem"

WORKDIR /app

# Create a non-privileged system user and group
RUN groupadd -g 10001 appgroup && \
    useradd -u 10001 -g appgroup -m -s /sbin/nologin appuser && \
    chown -R appuser:appgroup /app

# 1. Copy the pre-compiled virtual environment from the builder stage
COPY --from=builder /opt/venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"

# 2. Install full-featured QSV binary and runtime utilities
COPY --from=qsv-source /usr/local/bin/qsv /usr/local/bin/qsv

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    jq \
    libstdc++6 \
    && /usr/local/bin/qsv --version \
    && rm -rf /var/lib/apt/lists/*

# Metadata label placed at end so fingerprint updates never invalidate runtime layers
ARG BUILD_FINGERPRINT="local"
LABEL org.dartfx.build.fingerprint="${BUILD_FINGERPRINT}"

# Clean environment baseline ready to be published