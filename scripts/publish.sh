#!/usr/bin/env bash
# Build and push Email Verifier images to Docker Hub.
#
# Prerequisites:
#   docker login
#
# Usage:
#   ./scripts/publish.sh              # push :latest and :postgres-16
#   ./scripts/publish.sh v1.0.0       # also push version tag
#   VERSION=v1.0.0 ./scripts/publish.sh

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

IMAGE="${DOCKER_IMAGE:-envisiontechai/fusionsyncai-email-verifier}"
VERSION="$(cat VERSION 2>/dev/null || echo "latest")"
TAG="${1:-}"

PLATFORMS="${DOCKER_PLATFORMS:-linux/amd64,linux/arm64}"
BUILDER="${DOCKER_BUILDX_BUILDER:-}"

if command -v docker >/dev/null 2>&1 && docker buildx version >/dev/null 2>&1; then
  if [[ -n "$BUILDER" ]]; then
    docker buildx use "$BUILDER"
  else
    docker buildx inspect --bootstrap >/dev/null 2>&1 || docker buildx create --name email-verifier-builder --use >/dev/null
  fi

  echo "==> Building app image (${PLATFORMS})..."
  docker buildx build --platform "${PLATFORMS}" -t "${IMAGE}:latest" --push .

  echo "==> Building postgres image (${PLATFORMS})..."
  docker buildx build --platform "${PLATFORMS}" -t "${IMAGE}:postgres-16" --push ./postgres

  if [[ -n "$TAG" ]]; then
    echo "==> Tagging and pushing version: ${TAG}"
    docker buildx imagetools create -t "${IMAGE}:${TAG}" "${IMAGE}:latest"
    docker buildx imagetools create -t "${IMAGE}:postgres-${TAG}" "${IMAGE}:postgres-16"
  fi
else
  echo "==> buildx not available; building single-platform images (set DOCKER_PLATFORMS or install buildx for multi-arch)."
  docker build -t "${IMAGE}:latest" .
  docker build -t "${IMAGE}:postgres-16" ./postgres
  docker push "${IMAGE}:latest"
  docker push "${IMAGE}:postgres-16"
  if [[ -n "$TAG" ]]; then
    docker tag "${IMAGE}:latest" "${IMAGE}:${TAG}"
    docker tag "${IMAGE}:postgres-16" "${IMAGE}:postgres-${TAG}"
    docker push "${IMAGE}:${TAG}"
    docker push "${IMAGE}:postgres-${TAG}"
  fi
fi

echo ""
echo "Done. Images published:"
echo "  ${IMAGE}:latest          (app)"
echo "  ${IMAGE}:postgres-16    (postgres + pg_cron)"
[[ -n "$TAG" ]] && echo "  ${IMAGE}:${TAG} / ${IMAGE}:postgres-${TAG}"
