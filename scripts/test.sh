#!/usr/bin/env bash
# Runs every check CI runs, in the same images.
#
#   ./scripts/test.sh            # the version floor and the current release
#   ./scripts/test.sh 1.13.11    # one version
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

declare -A digest=(
  [1.6.3]=sha256:bcfdb7fcd385eb62c3389f7b06f5813de55d09d709498fbb5421dcc6dd4c3d06
  [1.13.11]=sha256:5223c0208298aa2af371ed072cb2401b60823c5508e56060d0b89d60c19a691f
)

versions=("$@")
[ ${#versions[@]} -gt 0 ] || versions=(1.6.3 1.13.11)

for v in "${versions[@]}"; do
  echo "### OpenTofu $v"
  # --init so Ctrl+C stops the run: sh as PID 1 ignores SIGINT.
  docker run --rm --init -v "$PWD":/src:ro --entrypoint sh \
    "ghcr.io/opentofu/opentofu:$v${digest[$v]:+@${digest[$v]}}" /src/tests/run.sh
done
