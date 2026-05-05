.PHONY: help build lock shell demo demo-viewer headless rerun-serve smoke clean nuke

help:
	@echo "mjlab-tutorial — make targets"
	@echo ""
	@echo "  build         Build the Docker image"
	@echo "  lock          Generate/refresh uv.lock inside a temp container"
	@echo "  shell         Drop into a bash shell in the container"
	@echo "  demo          Run mjlab demo (headless, EGL)"
	@echo "  demo-viewer   Run mjlab demo with native MuJoCo viewer (needs X server)"
	@echo "  headless      Sanity check: import mjlab + render headless"
	@echo "  rerun-serve   Start a rerun web viewer on :9090"
	@echo "  smoke         Run mjlab smoke test"
	@echo "  clean         docker compose down (keep volumes)"
	@echo "  nuke          docker compose down -v (drop uv cache too)"

build:
	docker compose build

lock:
	@if command -v uv >/dev/null 2>&1; then \
		uv lock; \
	else \
		docker run --rm -v $$(pwd):/app -w /app \
			python:3.13-slim-bookworm \
			sh -c "pip install --quiet uv && uv lock"; \
	fi

shell:
	docker compose run --rm mjlab bash

demo:
	docker compose run --rm -e MUJOCO_GL=egl mjlab uv run demo

# Native viewer requires X server. On DGX Spark host, allow local Docker:
#   xhost +local:docker
demo-viewer:
	docker compose run --rm -e MUJOCO_GL= mjlab uv run demo

headless:
	docker compose run --rm -e MUJOCO_GL=egl mjlab \
		uv run python -c "import importlib.metadata as m, mjlab, mujoco; print('mjlab', m.version('mjlab')); print('mujoco', mujoco.__version__)"

rerun-serve:
	docker compose run --rm --service-ports mjlab \
		uv run rerun --serve-web --web-viewer-port 9090

smoke:
	docker compose run --rm -e MUJOCO_GL=egl mjlab \
		uv run python -c "from mjlab.tasks import registry; print(sorted(registry.list_tasks())[:5])"

clean:
	docker compose down

nuke:
	docker compose down -v
