#!/bin/sh
# Container-side half of scripts/test.sh. Works on a copy so the bind mount
# stays read-only and nothing root-owned lands in the checkout.
set -eu

cp -r /src /w && cd /w
find . -name .terraform -prune -exec rm -rf {} +
sh tests/setup-fixtures.sh

echo "==> fmt"
tofu fmt -check -diff -recursive

echo "==> validate"
tofu init -backend=false -input=false >/dev/null
tofu validate

echo "==> test"
cd /w/tests/fixture
tofu init -input=false -lockfile=readonly >/dev/null
tofu test

echo "==> validate examples/complete"
cd /w/examples/complete
tofu init -backend=false -input=false >/dev/null
tofu validate
