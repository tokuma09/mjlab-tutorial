# syntax=docker/dockerfile:1.7
# Base aligned with mjlab official image (CUDA 12.8 runtime works on driver >= 12.8).
# DGX Spark host driver is 580.x / CUDA 13.0 — backward compatible.
FROM nvidia/cuda:12.8.0-runtime-ubuntu24.04

COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /bin/

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
    git \
    curl \
    ca-certificates \
    libegl-dev \
    libgl1 \
    libglu1-mesa \
    libxext6 \
    libx11-6 \
    libxrandr2 \
    libxcursor1 \
    libxinerama1 \
    libxi6 \
    libgomp1 \
    && rm -rf /var/lib/apt/lists/*

ENV UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy \
    UV_PYTHON_PREFERENCE=only-managed \
    NVIDIA_DRIVER_CAPABILITIES=all \
    NVIDIA_VISIBLE_DEVICES=all

RUN uv python install 3.13

WORKDIR /app

# Install dependencies first for layer caching. Lockfile is optional on first build.
COPY pyproject.toml ./
COPY uv.lock* ./
RUN --mount=type=cache,target=/root/.cache/uv \
    if [ -f uv.lock ]; then \
        uv sync --locked --no-install-project --no-dev; \
    else \
        uv sync --no-install-project --no-dev; \
    fi

# Default to headless GPU rendering. Override with `MUJOCO_GL=` (empty) or
# `MUJOCO_GL=glfw` when launching the native MuJoCo viewer.
ENV MUJOCO_GL=egl \
    PATH=/app/.venv/bin:$PATH

# rerun gRPC viewer port (native client)
EXPOSE 9876
# rerun web viewer (`rerun --serve-web`)
EXPOSE 9090

CMD ["bash"]
