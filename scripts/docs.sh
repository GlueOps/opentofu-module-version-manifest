#!/usr/bin/env bash
# Regenerates README.md from docs/.header.md and the module's inputs/outputs.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

docker run --rm --user "$(id -u):$(id -g)" -v "$PWD":/w -w /w \
  quay.io/terraform-docs/terraform-docs:0.25.1@sha256:7b2a74a2b9a9e6af41200335da47b73a64c39a0edd5afb91bc921f0a77eae681 \
  markdown . --config .terraform-docs.yml --output-file README.md --output-mode inject
